import Foundation

/// Trí tuệ nhân tạo cho Ô Ăn Quan sử dụng thuật toán Minimax + Cắt tỉa Alpha-Beta + Sắp xếp nước đi (Move Ordering).
struct AIEngine: Sendable {

    /// Chọn nước đi tốt nhất cho người chơi hiện tại theo mức độ khó.
    static func bestMove(
        for state: BoardState,
        difficulty: AIDifficulty,
        rules: GameRules
    ) -> GameMove? {
        let moves = GameEngine.validMoves(for: state)
        guard !moves.isEmpty else { return nil }
        if moves.count == 1 { return moves[0] }

        let maximizingPlayer = state.currentTurn

        // Mức Dễ (Tập sự): 35% chọn ngẫu nhiên một nước hợp lệ, còn lại chọn theo đánh giá nông
        if difficulty == .easy {
            if Double.random(in: 0...1) < 0.35 {
                return moves.randomElement()
            }
            let scored = moves.map { move -> (GameMove, Int) in
                let res = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
                let score = evaluate(state: res.finalState, for: maximizingPlayer, rules: rules)
                    + Int.random(in: -3...3)
                return (move, score)
            }
            return scored.max(by: { $0.1 < $1.1 })?.0
        }

        // Sắp xếp nước đi theo điểm ăn tức thì để Alpha-Beta cắt tỉa tối đa
        let orderedMoves = orderMoves(moves, state: state, rules: rules)
        let depth = difficulty.searchDepth

        var bestMoves: [GameMove] = []
        var bestScore = Int.min
        var alpha = Int.min + 1
        let beta = Int.max - 1

        for move in orderedMoves {
            let result = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
            let score = minimax(
                state: result.finalState,
                depth: depth - 1,
                alpha: alpha,
                beta: beta,
                maximizingPlayer: maximizingPlayer,
                rules: rules
            )

            if score > bestScore {
                bestScore = score
                bestMoves = [move]
            } else if score == bestScore {
                bestMoves.append(move)
            }

            alpha = max(alpha, bestScore)
        }

        // Mức Trung bình có chút biến thiên nhỏ nếu nhiều nước gần bằng nhau
        if difficulty == .medium && bestMoves.count == 1 && orderedMoves.count > 1 && Double.random(in: 0...1) < 0.12 {
            return orderedMoves.prefix(2).randomElement()
        }

        return bestMoves.randomElement() ?? orderedMoves.first
    }

    /// Tính nước đi gợi ý tốt nhất cho người chơi (dùng cho nút Gợi ý trong trận).
    static func suggestedMove(for state: BoardState, rules: GameRules) -> GameMove? {
        bestMove(for: state, difficulty: .medium, rules: rules)
    }

    // MARK: - Alpha-Beta Minimax

    private static func minimax(
        state: BoardState,
        depth: Int,
        alpha: Int,
        beta: Int,
        maximizingPlayer: Player,
        rules: GameRules
    ) -> Int {
        if depth <= 0 || state.isGameOver {
            return evaluate(state: state, for: maximizingPlayer, rules: rules)
        }

        let moves = GameEngine.validMoves(for: state)
        guard !moves.isEmpty else {
            return evaluate(state: state, for: maximizingPlayer, rules: rules)
        }

        let isMaximizingTurn = (state.currentTurn == maximizingPlayer)
        let ordered = depth >= 2 ? orderMoves(moves, state: state, rules: rules) : moves

        var alpha = alpha
        var beta = beta

        if isMaximizingTurn {
            var value = Int.min + 1
            for move in ordered {
                let res = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
                let childScore = minimax(
                    state: res.finalState,
                    depth: depth - 1,
                    alpha: alpha,
                    beta: beta,
                    maximizingPlayer: maximizingPlayer,
                    rules: rules
                )
                if childScore > value { value = childScore }
                if value > alpha { alpha = value }
                if alpha >= beta { break }
            }
            return value
        } else {
            var value = Int.max - 1
            for move in ordered {
                let res = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
                let childScore = minimax(
                    state: res.finalState,
                    depth: depth - 1,
                    alpha: alpha,
                    beta: beta,
                    maximizingPlayer: maximizingPlayer,
                    rules: rules
                )
                if childScore < value { value = childScore }
                if value < beta { beta = value }
                if alpha >= beta { break }
            }
            return value
        }
    }

    private static func orderMoves(_ moves: [GameMove], state: BoardState, rules: GameRules) -> [GameMove] {
        moves
            .map { move -> (GameMove, Int) in
                let res = GameEngine.executeMove(move, on: state, rules: rules, recordSteps: false)
                let priority = res.totalPointsCaptured * 10 + res.capturedQuanCount * 50
                return (move, priority)
            }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }

    /// Hàm đánh giá thế cờ truyền thống Ô Ăn Quan:
    /// - Chênh lệch điểm ròng (trọng số chính)
    /// - Lợi thế kết thúc ván thắng/thua
    /// - Số quân dân kiểm soát trên phần sân mình (hữu ích khi tàn cuộc & tránh phải vay quân)
    /// - Số ô còn quân (độ linh hoạt / mobility)
    private static func evaluate(state: BoardState, for player: Player, rules: GameRules) -> Int {
        let myScore = state.netScore(for: player, rules: rules)
        let oppScore = state.netScore(for: player.opponent, rules: rules)
        let scoreDiff = myScore - oppScore

        if state.isGameOver {
            if scoreDiff > 0 { return 10_000 + scoreDiff * 20 }
            if scoreDiff < 0 { return -10_000 + scoreDiff * 20 }
            return 0
        }

        let mySideDan = state.danOnSide(for: player)
        let oppSideDan = state.danOnSide(for: player.opponent)

        let myActivePits = state.ownedDanPitIndices(for: player).filter { state.pits[$0].danCount > 0 }.count
        let oppActivePits = state.ownedDanPitIndices(for: player.opponent).filter { state.pits[$0].danCount > 0 }.count

        // Khi chỉ còn 1 ô Quan, quân trên sân của mình giá trị hơn vì sắp tàn cuộc
        let sideWeight = state.remainingQuansOnBoard <= 1 ? 6 : 2

        return scoreDiff * 14
            + (mySideDan - oppSideDan) * sideWeight
            + (myActivePits - oppActivePits) * 3
    }
}
