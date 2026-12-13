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
        state.pits[6].danCount = 1 // Chặn không cho ăn kép sang ô 7
        state.pits[0].danCount = 4 // Ruộng nhà bottom
        state.pits[8].danCount = 1 // Top bốc ô 8 đi sang trái (+1 -> thả ô 9 -> ô 10 trống -> ăn nốt ô Quan trái 11!)
        state.pits[7].danCount = 4 // Ruộng nhà top
        state.bottomCapturedQuan = 1
        state.bottomCapturedDan = 20
        state.topCapturedDan = 14 // Tổng: 2+3+1+1+4+1+4 + 20+14 = 50 dân, 2 Quan = 70đ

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
        // Ruộng bottom còn ô 0 (4) + ô 3 (1) = 5; ruộng top còn ô 6 (1) + ô 7 (4) + ô 9 (1) = 6
        XCTAssertEqual(final.bottomCapturedQuan, 2)
        XCTAssertEqual(final.bottomCapturedDan, 20 + 3 + 5) // 28 dân -> 48đ
        XCTAssertEqual(final.topCapturedQuan, 0)
        XCTAssertEqual(final.topCapturedDan, 14 + 2 + 6) // 22 dân -> 22đ
        XCTAssertEqual(final.netScore(for: .bottom, rules: rules) + final.netScore(for: .top, rules: rules), 70)
    }

    func testSellLandPitsAndPlayFromBoughtPit() {
        let rules = GameRules.standard
        var finished = BoardState.initial(rules: rules)
        // Ngưỡng hòa vốn 5-5 là 35đ mỗi bên (25 dân + 10đ Quan)
        finished.bottomCapturedQuan = 2
        finished.bottomCapturedDan = 27 // 47 điểm
        finished.topCapturedDan = 23    // 23 điểm (hụt ngưỡng 35 đúng 12 dân -> bán 2 ô ruộng + nợ lẻ 2 dân!)
        finished.isGameOver = true
        finished.winner = .bottom

        let settlement = finished.computeNextRoundSettlement(rules: rules)
        XCTAssertFalse(settlement.isMatchOver)
        XCTAssertEqual(settlement.bottomOwnedCount, 7)
        XCTAssertEqual(settlement.topOwnedCount, 3)
        XCTAssertEqual(settlement.netPitsTransferredToBottom, 2)
        XCTAssertEqual(settlement.carriedTopDebt, 2)
        XCTAssertEqual(settlement.carriedBottomDebt, 0)

        // Sang Ván 2: Bottom sở hữu 7 ô (gồm 2 ô vừa mua bên hàng trên: ô 6 và ô 7)
        let round2 = BoardState.initial(
            rules: rules,
            startingPlayer: .bottom,
            carriedBottomDebt: settlement.carriedBottomDebt,
            carriedTopDebt: settlement.carriedTopDebt,
            pitOwners: settlement.nextPitOwners
        )
        XCTAssertEqual(round2.ownedPitCount(for: .bottom), 7)
        XCTAssertEqual(round2.ownedPitCount(for: .top), 3)
        XCTAssertTrue(round2.pits[6].isSoldToOpponent)
        XCTAssertTrue(round2.ownsPit(6, by: .bottom))

        // Bottom phải có 14 nước đi hợp lệ (7 ô × 2 chiều) và bốc đi được từ ô 6 vừa mua!
        XCTAssertEqual(GameEngine.validMoves(for: round2).count, 14)
        let moveFromBoughtPit = GameEngine.executeMove(
            GameMove(pitIndex: 6, direction: .counterClockwise),
            on: round2,
            rules: rules
        )
        XCTAssertGreaterThan(moveFromBoughtPit.steps.count, 0)
        XCTAssertEqual(moveFromBoughtPit.finalState.currentTurn, .top)
    }

    func testRedeemPawnedLandWhenWinning() {
        let rules = GameRules.standard
        var owners: [Int: Player] = [:]
        for i in 0...4 { owners[i] = .bottom }
        for i in 6...10 { owners[i] = .top }
        owners[6] = .bottom
        owners[7] = .bottom // Top đang bị cầm 2 ô (còn 3 ô); Bottom đang giữ 7 ô

        // 1) Bottom (7 ô) thắng tiếp 40-30 -> Bottom KHÔNG bị mất ruộng mà còn mua thêm 1 ô lên 8-2!
        var bottomWinsAgain = BoardState.initial(rules: rules, pitOwners: owners)
        bottomWinsAgain.bottomCapturedQuan = 1
        bottomWinsAgain.bottomCapturedDan = 30 // 40 điểm (> 35)
        bottomWinsAgain.topCapturedQuan = 1
        bottomWinsAgain.topCapturedDan = 20    // 30 điểm (< 35, hụt 5đ = 1 ô)
        bottomWinsAgain.isGameOver = true
        bottomWinsAgain.winner = .bottom

        let s1 = bottomWinsAgain.computeNextRoundSettlement(rules: rules)
        XCTAssertFalse(s1.isMatchOver)
        XCTAssertEqual(s1.bottomOwnedCount, 8)
        XCTAssertEqual(s1.topOwnedCount, 2)
        XCTAssertEqual(s1.newlySoldPitsCount, 1)

        // 2) Top (3 ô) thắng ngược 45-25 -> Bottom trả lại đúng 2 ô đã mua -> về cân bằng 5-5!
        var topComeback = BoardState.initial(rules: rules, pitOwners: owners)
        topComeback.topCapturedQuan = 1
        topComeback.topCapturedDan = 35    // 45 điểm (> 35)
        topComeback.bottomCapturedQuan = 1
        topComeback.bottomCapturedDan = 15 // 25 điểm (hụt 10đ = 2 ô)
        topComeback.isGameOver = true
        topComeback.winner = .top

        let s2 = topComeback.computeNextRoundSettlement(rules: rules)
        XCTAssertFalse(s2.isMatchOver)
        XCTAssertEqual(s2.topOwnedCount, 5)
        XCTAssertEqual(s2.bottomOwnedCount, 5)
        XCTAssertEqual(s2.returnedPitsCount, 2)
        XCTAssertEqual(s2.newlySoldPitsCount, 0)
    }

    func testMatchBankruptcyWhenLosingAllPitsOrDebtAtLeast25() {
        let rules = GameRules.standard
        var finished = BoardState.initial(rules: rules)
        // Top hụt ngưỡng 35 đúng 25 dân (10 điểm so với 35) -> mất sạch cả 5 ô ruộng -> Thua chung cuộc!
        finished.bottomCapturedQuan = 2
        finished.bottomCapturedDan = 40 // 60 điểm
        finished.topCapturedDan = 10    // 10 điểm
        finished.isGameOver = true
        finished.winner = .bottom

        let settlement = finished.computeNextRoundSettlement(rules: rules)
        XCTAssertTrue(settlement.isMatchOver)
        XCTAssertEqual(settlement.matchWinner, .bottom)
        XCTAssertEqual(settlement.bottomOwnedCount, 10)
        XCTAssertEqual(settlement.topOwnedCount, 0)
        XCTAssertNotNil(settlement.bankruptcyReason)
    }

    func testReturnBoughtPitsBeforeSellingOwnPits_AnVsBaHaiScenario() {
        // Tái hiện chính xác tình huống Ván 3 (An vs Ba Hải) theo mốc cố định công bằng 35đ:
        // - An (.bottom) đang có 7 ô ruộng (5 ô gốc + 2 ô 6, 7 mua của Ba Hải).
        // - Ba Hải (.top) đang còn 3 ô ruộng.
        // - Ván 3: An được 12đ, Ba Hải thắng đậm 58đ (2 Quan + 38 dân).
        // - An hụt mốc 35 là: 35 - 12 = 23 dân = 4 ô (20 dân) + nợ lẻ 3 dân.
        // - An trả lại 2 ô đã mua cho Ba Hải + bán thêm 2 ô gốc của An -> An còn 3 ô, Ba Hải lên 7 ô & An nợ lẻ 3 dân!
        let rules = GameRules.standard
        var owners: [Int: Player] = [:]
        for i in 0...4 { owners[i] = .bottom }
        for i in 6...10 { owners[i] = .top }
        owners[6] = .bottom
        owners[7] = .bottom

        var state = BoardState.initial(rules: rules, pitOwners: owners)
        state.bottomCapturedQuan = 0
        state.bottomCapturedDan = 12 // An: 12 điểm
        state.topCapturedQuan = 2
        state.topCapturedDan = 38    // Ba Hải: 58 điểm
        state.isGameOver = true
        state.winner = .top

        let settlement = state.computeNextRoundSettlement(rules: rules)
        XCTAssertFalse(settlement.isMatchOver, "An vẫn còn 3 ô ruộng nên chưa kết thúc chung cuộc!")
        XCTAssertNil(settlement.matchWinner)
        XCTAssertEqual(settlement.returnedPitsCount, 2, "Ưu tiên trả lại 2 ô đã mua của Ba Hải trước")
        XCTAssertEqual(settlement.newlySoldPitsCount, 2, "Sau đó mới bán thêm 2 ô gốc của An")
        XCTAssertEqual(settlement.bottomOwnedCount, 3)
        XCTAssertEqual(settlement.topOwnedCount, 7)
        XCTAssertEqual(settlement.carriedBottomDebt, 3)
        XCTAssertEqual(settlement.carriedTopDebt, 0)
        XCTAssertEqual(settlement.nextPitOwners[6], .top)
        XCTAssertEqual(settlement.nextPitOwners[7], .top)
    }

    func testStopTurnAtEmptyQuanPitDoesNotCaptureNextDan() {
        // Trường hợp ô Quan phải (ô 5) đã trống sạch, ô Quan trái (ô 11) vẫn còn Quan:
        // Bottom bốc ô 3 (1 dân) đi sang phải (+1) -> thả vào ô 4 -> ô kế tiếp là ô 5 (Quan phải trống).
        // Ô sau ô Quan là ô 6 có 4 dân -> PHẢI dừng lượt tại ô Quan trống, KHÔNG được ăn ô 6!
        var state = BoardState.initial(rules: .standard)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = false
        }
        state.pits[Pit.leftQuanIndex].hasQuan = true
        state.pits[3].danCount = 1
        state.pits[6].danCount = 4

        let result = GameEngine.executeMove(
            GameMove(pitIndex: 3, direction: .counterClockwise),
            on: state,
            rules: .standard
        )

        XCTAssertEqual(result.totalPointsCaptured, 0, "Gặp ô Quan trống phải dừng lượt, không được ăn ô dân kế tiếp")
        XCTAssertEqual(result.finalState.bottomCapturedDan, 0)
        XCTAssertEqual(result.finalState.pits[6].danCount, 4)
        XCTAssertEqual(result.finalState.currentTurn, .top)
        let stoppedAtEmptyQuan = result.steps.contains { step in
            if case .stopTurn(.bottom, .hitQuanPit, Pit.rightQuanIndex) = step { return true }
            return false
        }
        XCTAssertTrue(stoppedAtEmptyQuan)

        // Kiểm tra chiều ngược lại sang ô Quan trái (ô 11) đang trống:
        // Bottom bốc ô 1 (1 dân) đi sang trái (-1) -> thả vào ô 0 -> ô kế tiếp là ô 11 (Quan trái trống) -> KHÔNG ăn ô 10!
        var leftState = BoardState.initial(rules: .standard)
        for i in 0..<12 {
            leftState.pits[i].danCount = 0
            leftState.pits[i].hasQuan = false
        }
        leftState.pits[Pit.rightQuanIndex].hasQuan = true
        leftState.pits[1].danCount = 1
        leftState.pits[10].danCount = 6

        let leftResult = GameEngine.executeMove(
            GameMove(pitIndex: 1, direction: .clockwise),
            on: leftState,
            rules: .standard
        )
        XCTAssertEqual(leftResult.totalPointsCaptured, 0)
        XCTAssertEqual(leftResult.finalState.pits[10].danCount, 6)
    }

    func testChainCaptureStopsAtEmptyQuanPitAndDoesNotJumpOver() {
        // Ăn liên hoàn gặp ô Quan trống:
        // Bottom bốc ô 1 (1 dân) đi sang phải (+1) -> thả vào ô 2 -> ô 3 (dân trống) -> ăn ô 4 (3 dân).
        // Ngay sau ô 4 là ô 5 (Quan phải trống), ô 6 có 5 dân -> chuỗi ăn phải DỪNG lại ở ô 5, không nhảy qua ăn ô 6!
        var state = BoardState.initial(rules: .standard)
        for i in 0..<12 {
            state.pits[i].danCount = 0
            state.pits[i].hasQuan = false
        }
        state.pits[Pit.leftQuanIndex].hasQuan = true
        state.pits[1].danCount = 1
        state.pits[4].danCount = 3
        state.pits[6].danCount = 5

        let result = GameEngine.executeMove(
            GameMove(pitIndex: 1, direction: .counterClockwise),
            on: state,
            rules: .standard
        )

        XCTAssertEqual(result.totalPointsCaptured, 3, "Chỉ được ăn ô 4 (3 dân), không được nhảy qua ô Quan trống 5 để ăn ô 6")
        XCTAssertEqual(result.finalState.pits[4].danCount, 0)
        XCTAssertEqual(result.finalState.pits[6].danCount, 5)
        let stoppedAtEmptyQuan = result.steps.contains { step in
            if case .stopTurn(.bottom, .hitQuanPit, Pit.rightQuanIndex) = step { return true }
            return false
        }
        XCTAssertTrue(stoppedAtEmptyQuan)
    }
}
