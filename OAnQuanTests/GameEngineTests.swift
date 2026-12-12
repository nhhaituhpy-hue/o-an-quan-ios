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

    func testGameEndsOnlyWhenBothQuansAreCompletelyEmpty() {
        // Luật chuẩn truyền thống mặc định (endWhenBothQuansEmpty == true):
        // 1) Nếu ăn hết 2 quân Quan lớn nhưng ô Quan trái vẫn còn 2 dân lẻ -> ván CHƯA kết thúc.
        // 2) Khi ăn nốt 2 dân lẻ trong ô Quan trái -> cả 2 ô Quan trống sạch -> kết thúc ván, ruộng nhà ai nhà nấy thu về!
        let rules = GameRules.standard
        XCTAssertTrue(rules.endWhenBothQuansEmpty)

        var state = BoardState.initial(rules: rules)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = false
        }
        state.pits[Pit.leftQuanIndex].danCount = 2 // Dân lẻ còn trong ô Quan trái
        state.pits[Pit.rightQuanIndex].hasQuan = true
        state.pits[Pit.rightQuanIndex].danCount = 3
        state.pits[2].danCount = 1 // Bottom bốc ô 2 đi sang phải (+1) -> thả ô 3 -> ô 4 trống -> ăn Quan phải (ô 5)!
        state.pits[0].danCount = 4 // Ruộng nhà bottom
        state.pits[8].danCount = 1 // Top sẽ bốc ô 8 đi sang trái (+1 -> thả ô 9 -> ô 10 trống -> ăn nốt ô Quan trái 11!)
        state.pits[7].danCount = 5 // Ruộng nhà top
        state.bottomCapturedQuan = 1
        state.bottomCapturedDan = 20
        state.topCapturedDan = 14 // Tổng: 2+3+1+4+1+5 + 20+14 = 50 dân, 2 Quan = 70đ

        let step1 = GameEngine.executeMove(
            GameMove(pitIndex: 2, direction: .counterClockwise),
            on: state,
            rules: rules
        )
        XCTAssertFalse(step1.finalState.isGameOver, "Ô Quan trái vẫn còn 2 dân lẻ nên ván chưa được kết thúc")
        XCTAssertEqual(step1.finalState.currentTurn, .top)

        let step2 = GameEngine.executeMove(
            GameMove(pitIndex: 8, direction: .counterClockwise),
            on: step1.finalState,
            rules: rules
        )
        let final = step2.finalState
        XCTAssertTrue(final.isGameOver, "Cả 2 ô Quan đã trống sạch -> kết thúc ván và thu ruộng mỗi nhà")
        XCTAssertTrue(final.areBothQuansEmpty)
        XCTAssertEqual(final.danOnSide(for: .bottom), 0)
        XCTAssertEqual(final.danOnSide(for: .top), 0)
        // Kiểm tra ruộng nhà bottom (ô 0: 4 dân + ô 3: 1 dân = 5) thu về bottom; ruộng nhà top (ô 7: 5 + ô 9: 1 = 6) thu về top
        XCTAssertEqual(final.bottomCapturedQuan, 2)
        XCTAssertEqual(final.bottomCapturedDan, 20 + 3 + 4 + 1) // 28 dân -> 48đ
        XCTAssertEqual(final.topCapturedQuan, 0)
        XCTAssertEqual(final.topCapturedDan, 14 + 2 + 5 + 1) // 22 dân -> 22đ
        XCTAssertEqual(final.netScore(for: .bottom, rules: rules) + final.netScore(for: .top, rules: rules), 70)
    }

    func testNextRoundCarryOverDebtCalculation() {
        let rules = GameRules.standard
        var finished = BoardState.initial(rules: rules)
        finished.bottomCapturedQuan = 2
        finished.bottomCapturedDan = 32 // 52 điểm
        finished.topCapturedDan = 18    // 18 điểm (< 25 -> thiếu 7 quân xếp ruộng!)
        finished.isGameOver = true
        finished.winner = .bottom

        let carry = finished.nextRoundCarryOverDebt(rules: rules)
        XCTAssertEqual(carry.bottomDebt, 0)
        XCTAssertEqual(carry.topDebt, 7)

        let round2 = BoardState.initial(
            rules: rules,
            startingPlayer: .top,
            carriedBottomDebt: carry.bottomDebt,
            carriedTopDebt: carry.topDebt
        )
        XCTAssertEqual(round2.topDebtToBottom, 7)
        XCTAssertEqual(round2.netScore(for: .bottom, rules: rules), 7)
        XCTAssertEqual(round2.netScore(for: .top, rules: rules), -7)
    }
}
