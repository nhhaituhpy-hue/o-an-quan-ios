import XCTest
@testable import OAnQuan

final class GameEngineTests: XCTestCase {

    func testInitialBoardSetup() {
        let state = BoardState.initial(rules: .standard)
        XCTAssertEqual(state.pits.count, 12)
        XCTAssertEqual(state.currentTurn, .bottom)
        XCTAssertFalse(state.isGameOver)

        for idx in 0..<12 {
            if idx == Pit.rightQuanIndex || idx == Pit.leftQuanIndex {
                XCTAssertTrue(state.pits[idx].isQuan)
                XCTAssertTrue(state.pits[idx].hasQuan)
                XCTAssertEqual(state.pits[idx].danCount, 0)
            } else {
                XCTAssertFalse(state.pits[idx].isQuan)
                XCTAssertFalse(state.pits[idx].hasQuan)
                XCTAssertEqual(state.pits[idx].danCount, 5)
            }
        }
        XCTAssertEqual(GameEngine.validMoves(for: state).count, 10)
    }

    func testRelayPickupAndStopAtQuanPit() {
        // Từ bàn cờ ban đầu, bottom bốc ô 0 đi sang phải (+1):
        // Ô 0 (5 dân) -> rải vào 1, 2, 3, 4, 5 (Quan phải).
        // Ô kế tiếp sau 5 là 6 (có 5 dân) -> bốc tiếp ô 6 -> rải vào 7, 8, 9, 10, 11 (Quan trái).
        // Ô kế tiếp sau 11 là 0 (trống!) -> ô sau 0 là 1 (có 6 dân!) -> ĂN ô 1 (+6 điểm)!
        let state = BoardState.initial(rules: .standard)
        let result = GameEngine.executeMove(
            GameMove(pitIndex: 0, direction: .counterClockwise),
            on: state,
            rules: .standard
        )

        XCTAssertEqual(result.totalPointsCaptured, 6)
        XCTAssertEqual(result.finalState.bottomCapturedDan, 6)
        XCTAssertEqual(result.finalState.pits[1].danCount, 0)
        XCTAssertEqual(result.finalState.currentTurn, .top)

        // Xác nhận có bước pickup nối tiếp (isRelay == true) và bước capture
        let hasRelay = result.steps.contains { step in
            if case .pickup(_, 6, 5, true) = step { return true }
            return false
        }
        let hasCapture = result.steps.contains { step in
            if case .capture(.bottom, 0, 1, 6, false, 6, 1) = step { return true }
            return false
        }
        XCTAssertTrue(hasRelay)
        XCTAssertTrue(hasCapture)
    }

    func testChainCaptureAndQuanCapture() {
        // Dựng thế cờ ăn liên hoàn (ô dân + ô Quan):
        // Bottom bốc ô 2 (1 dân) đi sang phải (+1):
        // Rải vào ô 3 -> ô 4 trống -> ăn ô 5 (Quan phải: 1 Quan + 2 dân = 12đ) -> ô 6 trống -> ăn ô 7 (4 dân = 4đ)
        var state = BoardState.initial(rules: .standard)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = (i == Pit.leftQuanIndex || i == Pit.rightQuanIndex)
        }
        state.pits[2].danCount = 1
        state.pits[5].danCount = 2 // Quan phải có 1 Quan + 2 dân
        state.pits[7].danCount = 4
        state.pits[8].danCount = 3 // Không trống sau ô 7 nên chuỗi ăn dừng sau ô 7

        let result = GameEngine.executeMove(
            GameMove(pitIndex: 2, direction: .counterClockwise),
            on: state,
            rules: .standard
        )

        XCTAssertEqual(result.capturedQuanCount, 1)
        XCTAssertEqual(result.totalPointsCaptured, 16) // 12 + 4
        XCTAssertEqual(result.finalState.bottomCapturedQuan, 1)
        XCTAssertEqual(result.finalState.bottomCapturedDan, 6) // 2 + 4
        XCTAssertTrue(result.finalState.pits[5].isEmpty)
        XCTAssertTrue(result.finalState.pits[7].isEmpty)
        XCTAssertEqual(result.finalState.pits[8].danCount, 3)
    }

    func testForbidEarlyQuanCaptureRule() {
        var state = BoardState.initial(rules: .strictFolk)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = (i == Pit.leftQuanIndex || i == Pit.rightQuanIndex)
        }
        state.pits[2].danCount = 1
        state.pits[5].danCount = 2 // Dưới mức tối thiểu 5 dân khi bật cấm ăn Quan non
        state.pits[7].danCount = 5

        let result = GameEngine.executeMove(
            GameMove(pitIndex: 2, direction: .counterClockwise),
            on: state,
            rules: .strictFolk
        )

        XCTAssertEqual(result.capturedQuanCount, 0)
        XCTAssertEqual(result.totalPointsCaptured, 0)
        XCTAssertTrue(result.finalState.pits[5].hasQuan)
    }

    func testRefillAndBorrowingDebtAccounting() {
        // Sau lượt bottom, top hết sạch quân dân trên sân và chỉ có 2 dân trong giỏ -> phải vay 3 dân của bottom
        var state = BoardState.initial(rules: .standard)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = (i == Pit.leftQuanIndex || i == Pit.rightQuanIndex)
        }
        state.pits[4].danCount = 1 // Bottom rải vào ô 5 (Quan) -> gặp ô 6 trống, ô 7 trống -> dừng lượt
        state.bottomCapturedDan = 10
        state.topCapturedDan = 2

        let result = GameEngine.executeMove(
            GameMove(pitIndex: 4, direction: .counterClockwise),
            on: state,
            rules: .standard
        )

        let next = result.finalState
        XCTAssertEqual(next.currentTurn, .top)
        XCTAssertEqual(next.danOnSide(for: .top), 5)
        XCTAssertEqual(next.topCapturedDan, 0)
        XCTAssertEqual(next.bottomCapturedDan, 7) // Cho top vay 3 dân
        XCTAssertEqual(next.topDebtToBottom, 3)
        // Kiểm tra bảo toàn điểm ròng của bottom: 7 trong giỏ + 3 nợ phải thu = 10
        XCTAssertEqual(next.netScore(for: .bottom, rules: .standard), 10)
        XCTAssertEqual(next.netScore(for: .top, rules: .standard), -3)
    }

    func testFullAIvsAIGameConservesTotalPoints() {
        let rules = GameRules.standard
        var state = BoardState.initial(rules: rules)
        let expectedTotalPoints = rules.initialDanPerPit * 10 + 2 * rules.quanValue // 70 điểm

        var turnGuard = 0
        while !state.isGameOver && turnGuard < 250 {
            turnGuard += 1
            let diff: AIDifficulty = (state.currentTurn == .bottom) ? .medium : .easy
            guard let move = AIEngine.bestMove(for: state, difficulty: diff, rules: rules) else {
                XCTFail("AI phải tìm được nước đi khi ván chưa kết thúc")
                break
            }
            let res = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
            state = res.finalState
        }

        if state.isGameOver {
            let bScore = state.netScore(for: .bottom, rules: rules)
            let tScore = state.netScore(for: .top, rules: rules)
            XCTAssertEqual(bScore + tScore, expectedTotalPoints, "Tổng điểm ròng cuối ván phải bảo toàn đúng 70 điểm")
        }
    }
}
