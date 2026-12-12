import Foundation

/// Bộ xử lý luật chơi Ô Ăn Quan truyền thống Việt Nam (thuần hàm, bất biến, tất định).
struct GameEngine: Sendable {

    static func nextIndex(_ index: Int, step: Int) -> Int {
        (index + step + 12) % 12
    }

    /// Danh sách toàn bộ nước đi hợp lệ của người chơi đang tới lượt (bao gồm cả ô ruộng đã mua từ đối phương).
    static func validMoves(for state: BoardState) -> [GameMove] {
        guard !state.isGameOver else { return [] }
        var moves: [GameMove] = []
        moves.reserveCapacity(16)
        for pitIndex in state.ownedDanPitIndices(for: state.currentTurn) {
            if state.pits[pitIndex].danCount > 0 {
                moves.append(GameMove(pitIndex: pitIndex, direction: .clockwise))
                moves.append(GameMove(pitIndex: pitIndex, direction: .counterClockwise))
            }
        }
        return moves
    }

    /// Kiểm tra xem một ô có đủ điều kiện bị ăn hay không (xét thêm luật cấm ăn Quan non).
    static func canCapture(pit: Pit, rules: GameRules) -> Bool {
        guard !pit.isEmpty else { return false }
        if pit.isQuan && pit.hasQuan && rules.forbidEarlyQuanCapture {
            return pit.danCount >= rules.minDanToCaptureQuan
        }
        return true
    }

    /// Thực thi một nước đi hoàn chỉnh, trả về chuỗi sự kiện từng bước cho hoạt ảnh và trạng thái bàn cờ sau lượt.
    static func executeMove(
        _ move: GameMove,
        on state: BoardState,
        rules: GameRules = .standard,
        recordSteps: Bool = true
    ) -> MoveExecutionResult {
        guard !state.isGameOver,
              state.ownsPit(move.pitIndex, by: state.currentTurn),
              state.pits[move.pitIndex].danCount > 0 else {
            return MoveExecutionResult(
                move: move,
                steps: [],
                finalState: state,
                totalPointsCaptured: 0,
                capturedQuanCount: 0
            )
        }

        var nextState = state
        let player = state.currentTurn
        let step = move.direction.step
        var steps: [MoveStep] = []
        if recordSteps {
            steps.reserveCapacity(24)
        }

        var totalPointsCaptured = 0
        var capturedQuanCount = 0

        var currentPit = move.pitIndex
        var isRelay = false
        var safetyLoopGuard = 0

        // Vòng lặp Bốc -> Rải -> Bốc tiếp / Gom ăn / Dừng lượt
        while safetyLoopGuard < 200 {
            safetyLoopGuard += 1
            let stonesInHand = nextState.pits[currentPit].danCount
            guard stonesInHand > 0 else { break }

            nextState.pits[currentPit].danCount = 0
            if recordSteps {
                steps.append(.pickup(
                    player: player,
                    pitIndex: currentPit,
                    stoneCount: stonesInHand,
                    isRelay: isRelay
                ))
            }

            var cursor = currentPit
            for droppedIndex in 0..<stonesInHand {
                let prev = cursor
                cursor = nextIndex(cursor, step: step)
                nextState.pits[cursor].danCount += 1
                if recordSteps {
                    steps.append(.drop(
                        player: player,
                        fromPitIndex: prev,
                        toPitIndex: cursor,
                        remainingInHand: stonesInHand - 1 - droppedIndex
                    ))
                }
            }

            let peekIndex = nextIndex(cursor, step: step)
            let peekPit = nextState.pits[peekIndex]

            if peekPit.isQuan {
                if !peekPit.isEmpty {
                    // Gặp ô Quan có quân -> không được bốc rải tiếp, dừng lượt.
                    if recordSteps {
                        steps.append(.stopTurn(player: player, reason: .hitQuanPit, atPitIndex: peekIndex))
                    }
                    break
                } else {
                    // Ô Quan trống -> xét ăn ô kế tiếp (có thể ăn liên hoàn).
                    performCaptureChain(
                        startingEmptyPit: peekIndex,
                        step: step,
                        player: player,
                        rules: rules,
                        state: &nextState,
                        steps: &steps,
                        recordSteps: recordSteps,
                        totalPointsCaptured: &totalPointsCaptured,
                        capturedQuanCount: &capturedQuanCount
                    )
                    break
                }
            } else {
                if !peekPit.isEmpty {
                    // Gặp ô dân có quân -> Bốc tiếp để rải nối!
                    currentPit = peekIndex
                    isRelay = true
                    continue
                } else {
                    // Gặp ô dân trống -> xét ăn ô kế tiếp (dân hoặc Quan) và ăn liên hoàn!
                    performCaptureChain(
                        startingEmptyPit: peekIndex,
                        step: step,
                        player: player,
                        rules: rules,
                        state: &nextState,
                        steps: &steps,
                        recordSteps: recordSteps,
                        totalPointsCaptured: &totalPointsCaptured,
                        capturedQuanCount: &capturedQuanCount
                    )
                    break
                }
            }
        }

        nextState.turnCount += 1

        // Kiểm tra điều kiện kết thúc ván (Hết quan tàn dân)
        let shouldEndByQuan = rules.endWhenBothQuansEmpty
            ? nextState.areBothQuansEmpty
            : nextState.areBothQuanPiecesCaptured

        if shouldEndByQuan {
            finalizeEndgame(
                state: &nextState,
                rules: rules,
                lastActingPlayer: player,
                steps: &steps,
                recordSteps: recordSteps
            )
        } else {
            let nextPlayer = player.opponent
            nextState.currentTurn = nextPlayer

            // Kiểm tra rải lại / vay quân nếu người chơi kế tiếp hết sạch quân dân trên sân
            if nextState.danOnSide(for: nextPlayer) == 0 {
                let refilled = performRefillIfPossible(
                    for: nextPlayer,
                    state: &nextState,
                    steps: &steps,
                    recordSteps: recordSteps
                )
                if !refilled {
                    // Trường hợp cực hiếm cả hai giỏ đều không còn quân dân để rải lại
                    finalizeEndgame(
                        state: &nextState,
                        rules: rules,
                        lastActingPlayer: player,
                        steps: &steps,
                        recordSteps: recordSteps
                    )
                }
            }
        }

        return MoveExecutionResult(
            move: move,
            steps: steps,
            finalState: nextState,
            totalPointsCaptured: totalPointsCaptured,
            capturedQuanCount: capturedQuanCount
        )
    }

    /// Dự đoán nhanh ô rơi của lượt rải đầu tiên (phục vụ hiệu ứng gợi ý trực quan).
    static func previewFirstSowPath(for move: GameMove, on state: BoardState) -> [Int] {
        guard state.ownsPit(move.pitIndex, by: state.currentTurn) else { return [] }
        let stones = state.pits[move.pitIndex].danCount
        guard stones > 0 else { return [] }

        var path: [Int] = []
        path.reserveCapacity(min(stones, 12))
        var cursor = move.pitIndex
        for _ in 0..<stones {
            cursor = nextIndex(cursor, step: move.direction.step)
            path.append(cursor)
        }
        return path
    }

    // MARK: - Private Helpers

    private static func performCaptureChain(
        startingEmptyPit: Int,
        step: Int,
        player: Player,
        rules: GameRules,
        state: inout BoardState,
        steps: inout [MoveStep],
        recordSteps: Bool,
        totalPointsCaptured: inout Int,
        capturedQuanCount: inout Int
    ) {
        var emptyPit = startingEmptyPit
        var combo = 0

        while combo < 12 {
            let targetIndex = nextIndex(emptyPit, step: step)
            let targetPit = state.pits[targetIndex]

            if targetPit.isEmpty {
                if recordSteps {
                    steps.append(.stopTurn(
                        player: player,
                        reason: combo == 0 ? .doubleEmpty : .noMoreCaptures,
                        atPitIndex: targetIndex
                    ))
                }
                break
            }

            if !canCapture(pit: targetPit, rules: rules) {
                if recordSteps {
                    steps.append(.stopTurn(
                        player: player,
                        reason: .forbiddenEarlyQuan,
                        atPitIndex: targetIndex
                    ))
                }
                break
            }

            combo += 1
            let capturedDan = targetPit.danCount
            let capturedQuan = targetPit.hasQuan
            let points = capturedDan + (capturedQuan ? rules.quanValue : 0)

            state.pits[targetIndex].danCount = 0
            state.pits[targetIndex].hasQuan = false
            state.addCaptured(dan: capturedDan, quan: capturedQuan, to: player)

            totalPointsCaptured += points
            if capturedQuan {
                capturedQuanCount += 1
            }

            if recordSteps {
                steps.append(.capture(
                    player: player,
                    emptyPitIndex: emptyPit,
                    targetPitIndex: targetIndex,
                    capturedDan: capturedDan,
                    capturedQuan: capturedQuan,
                    pointsEarned: points,
                    comboIndex: combo
                ))
            }

            // Kiểm tra ăn liên hoàn: ô ngay sau ô vừa ăn phải trống
            let nextEmptyCandidate = nextIndex(targetIndex, step: step)
            if state.pits[nextEmptyCandidate].isEmpty {
                emptyPit = nextEmptyCandidate
                continue
            } else {
                if recordSteps {
                    steps.append(.stopTurn(
                        player: player,
                        reason: .noMoreCaptures,
                        atPitIndex: nextEmptyCandidate
                    ))
                }
                break
            }
        }
    }

    private static func performRefillIfPossible(
        for player: Player,
        state: inout BoardState,
        steps: inout [MoveStep],
        recordSteps: Bool
    ) -> Bool {
        let ownedPits = state.ownedDanPitIndices(for: player)
        let required = ownedPits.count
        guard required > 0 else { return false }

        let ownAvailable = state.capturedDan(for: player)
        let fromOwn = min(required, ownAvailable)
        state.removeDan(fromOwn, from: player)

        let stillNeeded = required - fromOwn
        let oppAvailable = state.capturedDan(for: player.opponent)
        let borrowed = min(stillNeeded, oppAvailable)
        if borrowed > 0 {
            state.removeDan(borrowed, from: player.opponent)
            state.addDebt(borrowed, debtor: player)
        }

        let totalPlaced = fromOwn + borrowed
        guard totalPlaced > 0 else { return false }

        let targetPits = Array(ownedPits.prefix(totalPlaced))
        for pitIndex in targetPits {
            state.pits[pitIndex].danCount += 1
        }

        if recordSteps {
            steps.append(.refill(
                player: player,
                fromOwnDan: fromOwn,
                borrowedDan: borrowed,
                placedPits: targetPits
            ))
        }
        return true
    }

    private static func finalizeEndgame(
        state: inout BoardState,
        rules: GameRules,
        lastActingPlayer: Player,
        steps: inout [MoveStep],
        recordSteps: Bool
    ) {
        // Ruộng của ai người nấy thu về (tính theo quyền sở hữu hiện tại, gồm cả ô ruộng đã mua từ đối phương!)
        var bottomRemaining = 0
        var bottomPitIndices: [Int] = []
        for idx in state.ownedDanPitIndices(for: .bottom) {
            let count = state.pits[idx].danCount
            if count > 0 {
                bottomRemaining += count
                bottomPitIndices.append(idx)
                state.pits[idx].danCount = 0
            }
        }

        var topRemaining = 0
        var topPitIndices: [Int] = []
        for idx in state.ownedDanPitIndices(for: .top) {
            let count = state.pits[idx].danCount
            if count > 0 {
                topRemaining += count
                topPitIndices.append(idx)
                state.pits[idx].danCount = 0
            }
        }

        // Nếu kết thúc ngay khi 2 quân Quan lớn đã ăn hết mà vẫn còn quân dân lẻ rơi trong ô Quan trước đó,
        // gom nốt quân dân lẻ trong ô Quan chia đều (nếu số lẻ, viên dư thuộc người vừa kết thúc ván) để bảo toàn tổng quân.
        var strayQuanDan = 0
        var strayQuanPits: [Int] = []
        for qIdx in [Pit.leftQuanIndex, Pit.rightQuanIndex] {
            let stray = state.pits[qIdx].danCount
            if stray > 0 {
                strayQuanDan += stray
                strayQuanPits.append(qIdx)
                state.pits[qIdx].danCount = 0
            }
        }
        if strayQuanDan > 0 {
            let half = strayQuanDan / 2
            let remainder = strayQuanDan % 2
            bottomRemaining += half + (lastActingPlayer == .bottom ? remainder : 0)
            topRemaining += half + (lastActingPlayer == .top ? remainder : 0)
            for qIdx in strayQuanPits {
                if lastActingPlayer == .bottom {
                    bottomPitIndices.append(qIdx)
                } else {
                    topPitIndices.append(qIdx)
                }
            }
        }

        if bottomRemaining > 0 {
            state.addCaptured(dan: bottomRemaining, quan: false, to: .bottom)
        }
        if topRemaining > 0 {
            state.addCaptured(dan: topRemaining, quan: false, to: .top)
        }

        if recordSteps && (bottomRemaining > 0 || topRemaining > 0) {
            steps.append(.endgameSweep(
                bottomRemainingDan: bottomRemaining,
                topRemainingDan: topRemaining,
                bottomPitIndices: bottomPitIndices,
                topPitIndices: topPitIndices
            ))
        }

        state.isGameOver = true
        let bottomFinal = state.netScore(for: .bottom, rules: rules)
        let topFinal = state.netScore(for: .top, rules: rules)
        if bottomFinal > topFinal {
            state.winner = .bottom
        } else if topFinal > bottomFinal {
            state.winner = .top
        } else {
            state.winner = nil
        }
    }
}
