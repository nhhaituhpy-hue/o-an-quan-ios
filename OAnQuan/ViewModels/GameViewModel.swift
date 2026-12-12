import Combine
import Foundation
import SwiftUI

/// Trạng thái nắm sỏi đang di chuyển theo tay người chơi khi bốc và rải quân.
struct FloatingHandState: Equatable {
    var pitIndex: Int
    var stonesRemaining: Int
    var player: Player
    var isPickingUp: Bool
}

/// Một viên sỏi hoặc quân Quan đang bay trên màn hình (thả sỏi, gom ăn về giỏ, hoặc rải lại).
struct FlyingStoneItem: Identifiable, Equatable {
    let id: UUID
    let fromPoint: CGPoint
    let toPoint: CGPoint
    let isQuan: Bool
    let colorSeed: Int
    let delay: Double
    let duration: Double
    let arcHeight: CGFloat
}

/// Thông báo nổi trên bàn cờ (Bốc tiếp, Ăn quân, Ăn Quan, Ăn kép, Rải lại, Vay quân...).
struct FloatingCallout: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let subtitle: String?
    let style: CalloutStyle
    let anchorPitIndex: Int?

    enum CalloutStyle: Equatable {
        case neutral
        case relay
        case capture
        case quanCapture
        case refill
        case warning
    }
}

/// Vòng gợn sóng khi sỏi rơi xuống ô gỗ.
struct PitRipple: Identifiable, Equatable {
    let id = UUID()
    let pitIndex: Int
    let color: Color
}

/// ViewModel trung tâm điều phối toàn bộ luồng chơi, hoạt ảnh từng bước, thao tác bốc/vuốt/gom ăn và AI.
@MainActor
final class GameViewModel: ObservableObject {

    // MARK: - Published Game State

    @Published private(set) var mode: GameMode
    @Published private(set) var rules: GameRules
    @Published private(set) var boardState: BoardState

    @Published var selectedPitIndex: Int? = nil
    @Published var hoveredSwipeDirection: MoveDirection? = nil
    @Published var hintMove: GameMove? = nil

    @Published private(set) var isAnimating: Bool = false
    @Published private(set) var isAIThinking: Bool = false
    @Published private(set) var statusBannerText: String = ""

    // MARK: - Published Animation Overlays

    @Published private(set) var floatingHand: FloatingHandState? = nil
    @Published private(set) var flyingStones: [FlyingStoneItem] = []
    @Published private(set) var activePitIndex: Int? = nil
    @Published private(set) var highlightedEmptyPitIndex: Int? = nil
    @Published private(set) var highlightedCapturePitIndex: Int? = nil
    @Published private(set) var activeRipples: [PitRipple] = []
    @Published private(set) var floatingCallout: FloatingCallout? = nil
    @Published private(set) var showGameOverOverlay: Bool = false

    // MARK: - Board Coordinate Cache (cho hoạt ảnh bay chính xác giữa các ô và giỏ quân)

    var pitCenters: [Int: CGPoint] = [:]
    var bottomBasketCenter: CGPoint = .zero
    var topBasketCenter: CGPoint = .zero

    // MARK: - Undo Stack & Tasks

    @Published private(set) var canUndo: Bool = false
    private var undoStack: [BoardState] = []

    private let settings: SettingsStore
    private var animationTask: Task<Void, Never>?
    private var aiTask: Task<Void, Never>?
    private var calloutTask: Task<Void, Never>?

    init(mode: GameMode, settings: SettingsStore) {
        self.mode = mode
        self.settings = settings
        self.rules = settings.rules
        self.boardState = BoardState.initial(rules: settings.rules, startingPlayer: .bottom)
        self.statusBannerText = Self.turnText(for: .bottom, mode: mode)
    }

    deinit {
        animationTask?.cancel()
        aiTask?.cancel()
        calloutTask?.cancel()
    }

    // MARK: - Computed Helpers

    var isHumanTurn: Bool {
        guard !boardState.isGameOver, !isAnimating, !isAIThinking else { return false }
        if case .vsAI = mode {
            return boardState.currentTurn == .bottom
        }
        return true
    }

    var previewPitIndices: Set<Int> {
        guard settings.showMovePreview else { return [] }
        if let selected = selectedPitIndex, let dir = hoveredSwipeDirection {
            let path = GameEngine.previewFirstSowPath(
                for: GameMove(pitIndex: selected, direction: dir),
                on: boardState
            )
            return Set(path)
        }
        if let hint = hintMove {
            let path = GameEngine.previewFirstSowPath(for: hint, on: boardState)
            return Set(path)
        }
        return []
    }

    func canSelectPit(_ index: Int) -> Bool {
        guard isHumanTurn else { return false }
        return boardState.currentTurn.ownsPit(index) && boardState.pits[index].danCount > 0
    }

    func playerName(for player: Player) -> String {
        player.defaultName(for: mode)
    }

    func score(for player: Player) -> Int {
        boardState.netScore(for: player, rules: rules)
    }

    // MARK: - User Interactions

    /// Chạm vào ô dân để bốc chuẩn bị chọn chiều rải (hoặc bỏ chọn nếu chạm lại).
    func tapPit(_ index: Int) {
        guard canSelectPit(index) else {
            if selectedPitIndex != nil {
                selectedPitIndex = nil
                hoveredSwipeDirection = nil
            }
            return
        }

        hintMove = nil
        if selectedPitIndex == index {
            selectedPitIndex = nil
            hoveredSwipeDirection = nil
            SoundManager.shared.play(.uiTap, volume: 0.45)
        } else {
            selectedPitIndex = index
            hoveredSwipeDirection = nil
            SoundManager.shared.play(.uiTap, volume: 0.65)
            HapticManager.shared.tap()
        }
    }

    /// Bỏ chọn ô đang chọn khi chạm ra vùng trống.
    func clearSelection() {
        guard !isAnimating else { return }
        selectedPitIndex = nil
        hoveredSwipeDirection = nil
    }

    /// Thực hiện rải quân theo chiều người dùng chọn (bấm mũi tên hoặc vuốt trực tiếp trên ô).
    func commitMove(pitIndex: Int, direction: MoveDirection) {
        guard isHumanTurn,
              boardState.currentTurn.ownsPit(pitIndex),
              boardState.pits[pitIndex].danCount > 0 else { return }

        selectedPitIndex = nil
        hoveredSwipeDirection = nil
        hintMove = nil

        // Lưu lại trạng thái trước lượt để hỗ trợ Đi lại (Undo)
        undoStack.append(boardState)
        if undoStack.count > 25 {
            undoStack.removeFirst()
        }
        canUndo = !undoStack.isEmpty

        let move = GameMove(pitIndex: pitIndex, direction: direction)
        runMoveWithAnimation(move)
    }

    /// Gợi ý nước đi tốt nhất cho người chơi hiện tại.
    func requestHint() {
        guard isHumanTurn else { return }
        SoundManager.shared.play(.uiTap, volume: 0.6)
        HapticManager.shared.tap()

        let currentBoard = boardState
        let currentRules = rules

        Task.detached(priority: .userInitiated) { [weak self] in
            let suggestion = AIEngine.suggestedMove(for: currentBoard, rules: currentRules)
            await MainActor.run {
                guard let self, self.isHumanTurn, let move = suggestion else { return }
                self.hintMove = move
                self.selectedPitIndex = move.pitIndex
                self.hoveredSwipeDirection = move.direction
                self.showCallout(
                    title: "Gợi ý nước đi",
                    subtitle: "Rải \(move.direction.vietnameseLabel(for: currentBoard.currentTurn).lowercased())",
                    style: .neutral,
                    anchorPitIndex: move.pitIndex,
                    duration: 2.2
                )
            }
        }
    }

    /// Quay lại lượt trước đó.
    func undoLastTurn() {
        guard let previous = undoStack.popLast() else { return }
        cancelAllRunningWork()

        boardState = previous
        canUndo = !undoStack.isEmpty
        selectedPitIndex = nil
        hoveredSwipeDirection = nil
        hintMove = nil
        showGameOverOverlay = false
        statusBannerText = Self.turnText(for: boardState.currentTurn, mode: mode)

        SoundManager.shared.play(.uiTap, volume: 0.7)
        HapticManager.shared.tap()
    }

    /// Khởi tạo lại ván mới với luật mới nhất trong Settings.
    func restartGame(newMode: GameMode? = nil) {
        cancelAllRunningWork()
        if let newMode {
            self.mode = newMode
        }
        self.rules = settings.rules
        self.boardState = BoardState.initial(rules: self.rules, startingPlayer: .bottom)
        self.undoStack.removeAll()
        self.canUndo = false
        self.selectedPitIndex = nil
        self.hoveredSwipeDirection = nil
        self.hintMove = nil
        self.showGameOverOverlay = false
        self.statusBannerText = Self.turnText(for: .bottom, mode: self.mode)

        SoundManager.shared.play(.uiTap, volume: 0.7)
        HapticManager.shared.tap()
    }

    /// Đồng bộ luật chơi nếu người dùng đổi cài đặt khi ván chưa bắt đầu (turnCount == 0).
    func syncRulesIfAtStart() {
        if boardState.turnCount == 0 && !isAnimating {
            rules = settings.rules
            boardState = BoardState.initial(rules: rules, startingPlayer: .bottom)
        }
    }

    func cycleAnimationSpeed() {
        settings.animationSpeed = settings.animationSpeed.next
        SoundManager.shared.play(.uiTap, volume: 0.55)
        HapticManager.shared.tap()
    }

    // MARK: - Animation Pipeline

    private func runMoveWithAnimation(_ move: GameMove) {
        let initialBoard = boardState
        let execution = GameEngine.executeMove(move, on: initialBoard, rules: rules, recordSteps: true)

        animationTask?.cancel()
        isAnimating = true

        animationTask = Task { [weak self] in
            guard let self else { return }
            await self.playSteps(execution.steps, finalState: execution.finalState)
        }
    }

    private func playSteps(_ steps: [MoveStep], finalState: BoardState) async {
        let mult = { self.settings.animationSpeed.durationMultiplier }

        for step in steps {
            if Task.isCancelled { return }

            switch step {
            case let .pickup(player, pitIndex, stoneCount, isRelay):
                activePitIndex = pitIndex
                highlightedEmptyPitIndex = nil
                highlightedCapturePitIndex = nil

                if isRelay {
                    showCallout(
                        title: "Bốc tiếp!",
                        subtitle: "+\(stoneCount) quân trên tay",
                        style: .relay,
                        anchorPitIndex: pitIndex,
                        duration: 0.85 * mult()
                    )
                    try? await sleepSeconds(0.18 * mult())
                    if Task.isCancelled { return }
                }

                // Rút quân khỏi ô lên nắm tay
                withAnimation(.spring(response: 0.24, dampingFraction: 0.76)) {
                    boardState.pits[pitIndex].danCount = 0
                    floatingHand = FloatingHandState(
                        pitIndex: pitIndex,
                        stonesRemaining: stoneCount,
                        player: player,
                        isPickingUp: true
                    )
                }
                SoundManager.shared.play(.pickup, volume: 0.85)
                HapticManager.shared.pickup()
                statusBannerText = isRelay
                    ? "\(playerName(for: player)) bốc nối tiếp (\(stoneCount) quân)..."
                    : "\(playerName(for: player)) đang rải \(stoneCount) quân..."

                try? await sleepSeconds(0.32 * mult())
                if Task.isCancelled { return }

            case let .drop(player, fromPitIndex, toPitIndex, remainingInHand):
                let dropDur = max(0.11, 0.22 * mult())

                // Di chuyển tay đến ô đích
                withAnimation(.easeInOut(duration: dropDur * 0.78)) {
                    floatingHand = FloatingHandState(
                        pitIndex: toPitIndex,
                        stonesRemaining: remainingInHand,
                        player: player,
                        isPickingUp: false
                    )
                }

                // Bay 1 viên sỏi từ ô trước / tay rơi vào ô đích
                if let fromPt = pitCenters[fromPitIndex], let toPt = pitCenters[toPitIndex] {
                    spawnFlyingStone(
                        from: CGPoint(x: fromPt.x, y: fromPt.y - 18),
                        to: toPt,
                        isQuan: false,
                        seed: toPitIndex * 17 + remainingInHand,
                        delay: 0,
                        duration: dropDur * 0.72,
                        arcHeight: 24
                    )
                }

                try? await sleepSeconds(dropDur * 0.68)
                if Task.isCancelled { return }

                // Sỏi chạm xuống ô gỗ
                activePitIndex = toPitIndex
                boardState.pits[toPitIndex].danCount += 1
                triggerRipple(at: toPitIndex, color: FolkTheme.warmGold)
                SoundManager.shared.playStoneDrop()
                HapticManager.shared.stoneDrop()

                try? await sleepSeconds(dropDur * 0.36)
                if Task.isCancelled { return }

            case let .capture(player, emptyPitIndex, targetPitIndex, capturedDan, capturedQuan, pointsEarned, comboIndex):
                // Hạ tay chuẩn bị gom ăn
                withAnimation(.easeOut(duration: 0.16)) {
                    floatingHand = nil
                }

                // Nhấn mạnh ô đệm trống + ô mục tiêu sắp bị gom ăn
                highlightedEmptyPitIndex = emptyPitIndex
                highlightedCapturePitIndex = targetPitIndex
                activePitIndex = targetPitIndex

                let calloutTitle: String
                if capturedQuan {
                    calloutTitle = comboIndex > 1 ? "ĂN QUAN LIÊN HOÀN!" : "ĂN QUAN! +\(pointsEarned)"
                } else if comboIndex >= 3 {
                    calloutTitle = "LIÊN HOÀN x\(comboIndex)! +\(pointsEarned)"
                } else if comboIndex == 2 {
                    calloutTitle = "ĂN KÉP x2! +\(pointsEarned)"
                } else {
                    calloutTitle = "ĂN +\(pointsEarned)!"
                }

                let calloutSubtitle: String?
                if capturedQuan {
                    calloutSubtitle = capturedDan > 0 ? "1 Quan + \(capturedDan) dân" : "Trọn ô Quan!"
                } else {
                    calloutSubtitle = "\(capturedDan) quân dân về giỏ"
                }

                showCallout(
                    title: calloutTitle,
                    subtitle: calloutSubtitle,
                    style: capturedQuan ? .quanCapture : .capture,
                    anchorPitIndex: targetPitIndex,
                    duration: (capturedQuan ? 1.35 : 1.05) * mult()
                )
                statusBannerText = "\(playerName(for: player)) gom ăn +\(pointsEarned) điểm!"

                try? await sleepSeconds(0.22 * mult())
                if Task.isCancelled { return }

                // Tạo chùm sỏi bay gom về giỏ người ăn!
                let basketPoint = (player == .bottom) ? bottomBasketCenter : topBasketCenter
                if let sourcePoint = pitCenters[targetPitIndex], basketPoint != .zero {
                    let visualCount = min(max(capturedDan, 1), 10)
                    for i in 0..<visualCount {
                        let jitterX = CGFloat((i % 3) - 1) * 8
                        let jitterY = CGFloat((i / 3) - 1) * 6
                        spawnFlyingStone(
                            from: CGPoint(x: sourcePoint.x + jitterX, y: sourcePoint.y + jitterY),
                            to: basketPoint,
                            isQuan: false,
                            seed: targetPitIndex * 31 + i,
                            delay: Double(i) * 0.032 * mult(),
                            duration: 0.44 * mult(),
                            arcHeight: 48 + CGFloat(i % 3) * 14
                        )
                    }
                    if capturedQuan {
                        spawnFlyingStone(
                            from: sourcePoint,
                            to: basketPoint,
                            isQuan: true,
                            seed: targetPitIndex * 99,
                            delay: 0.04,
                            duration: 0.56 * mult(),
                            arcHeight: 68
                        )
                    }
                }

                // Rút quân khỏi ô bị ăn + âm thanh + haptic
                withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                    boardState.pits[targetPitIndex].danCount = 0
                    boardState.pits[targetPitIndex].hasQuan = false
                }
                triggerRipple(at: targetPitIndex, color: capturedQuan ? FolkTheme.emberRed : FolkTheme.brightGold)
                SoundManager.shared.play(capturedQuan ? .quanCapture : .capture, volume: capturedQuan ? 0.95 : 0.88)
                HapticManager.shared.capture(isQuan: capturedQuan)

                try? await sleepSeconds(0.38 * mult())
                if Task.isCancelled { return }

                // Cộng điểm vào giỏ ngay khi chùm sỏi bay tới giỏ
                withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) {
                    boardState.addCaptured(dan: capturedDan, quan: capturedQuan, to: player)
                }

                try? await sleepSeconds((capturedQuan ? 0.46 : 0.28) * mult())
                if Task.isCancelled { return }

                highlightedEmptyPitIndex = nil
                highlightedCapturePitIndex = nil

            case let .stopTurn(_, reason, atPitIndex):
                withAnimation(.easeOut(duration: 0.18)) {
                    floatingHand = nil
                }
                activePitIndex = atPitIndex
                if reason == .forbiddenEarlyQuan {
                    showCallout(
                        title: "Chưa đủ ăn Quan",
                        subtitle: "Cần ít nhất \(rules.minDanToCaptureQuan) dân ở ô Quan",
                        style: .warning,
                        anchorPitIndex: atPitIndex,
                        duration: 1.3
                    )
                    try? await sleepSeconds(0.55 * mult())
                } else if reason == .hitQuanPit {
                    triggerRipple(at: atPitIndex, color: FolkTheme.parchment.opacity(0.6))
                    try? await sleepSeconds(0.24 * mult())
                } else {
                    try? await sleepSeconds(0.18 * mult())
                }
                if Task.isCancelled { return }

            case let .refill(player, fromOwnDan, borrowedDan, placedPits):
                let title = borrowedDan > 0 ? "Rải lại • Vay \(borrowedDan) quân!" : "Hết dân • Rải lại 5 quân"
                let subtitle = borrowedDan > 0
                    ? "\(playerName(for: player)) lấy \(fromOwnDan) dân và vay đối thủ \(borrowedDan) dân"
                    : "\(playerName(for: player)) rải lại 5 quân từ giỏ"

                showCallout(
                    title: title,
                    subtitle: subtitle,
                    style: .refill,
                    anchorPitIndex: nil,
                    duration: 1.45 * mult()
                )
                statusBannerText = title
                SoundManager.shared.play(.refill, volume: 0.88)
                HapticManager.shared.refill()

                // Trừ quân trong giỏ tương ứng
                withAnimation(.easeInOut(duration: 0.25)) {
                    boardState.removeDan(fromOwnDan, from: player)
                    if borrowedDan > 0 {
                        boardState.removeDan(borrowedDan, from: player.opponent)
                        boardState.addDebt(borrowedDan, debtor: player)
                    }
                }

                let ownBasket = (player == .bottom) ? bottomBasketCenter : topBasketCenter
                let oppBasket = (player == .bottom) ? topBasketCenter : bottomBasketCenter

                for (offset, pitIndex) in placedPits.enumerated() {
                    let fromBasket = offset < fromOwnDan ? ownBasket : oppBasket
                    if fromBasket != .zero, let dst = pitCenters[pitIndex] {
                        spawnFlyingStone(
                            from: fromBasket,
                            to: dst,
                            isQuan: false,
                            seed: pitIndex * 43 + offset,
                            delay: Double(offset) * 0.08 * mult(),
                            duration: 0.36 * mult(),
                            arcHeight: 40
                        )
                    }
                }

                try? await sleepSeconds(0.32 * mult())
                if Task.isCancelled { return }

                for pitIndex in placedPits {
                    if Task.isCancelled { return }
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                        boardState.pits[pitIndex].danCount += 1
                    }
                    triggerRipple(at: pitIndex, color: FolkTheme.warmGold)
                    try? await sleepSeconds(0.08 * mult())
                }

                try? await sleepSeconds(0.35 * mult())
                if Task.isCancelled { return }

            case let .endgameSweep(bottomRemaining, topRemaining, bottomPits, topPits):
                showCallout(
                    title: "Hết Quan • Thu Quân!",
                    subtitle: "Gom toàn bộ dân còn lại trên sân",
                    style: .quanCapture,
                    anchorPitIndex: nil,
                    duration: 1.5
                )
                statusBannerText = "Hết Quan tàn dân — Đang thu quân..."
                SoundManager.shared.play(.capture, volume: 0.9)

                for (i, idx) in bottomPits.enumerated() {
                    if let src = pitCenters[idx], bottomBasketCenter != .zero {
                        spawnFlyingStone(
                            from: src,
                            to: bottomBasketCenter,
                            isQuan: false,
                            seed: idx * 19,
                            delay: Double(i) * 0.06,
                            duration: 0.48,
                            arcHeight: 42
                        )
                    }
                    boardState.pits[idx].danCount = 0
                }
                for (i, idx) in topPits.enumerated() {
                    if let src = pitCenters[idx], topBasketCenter != .zero {
                        spawnFlyingStone(
                            from: src,
                            to: topBasketCenter,
                            isQuan: false,
                            seed: idx * 23,
                            delay: Double(i) * 0.06,
                            duration: 0.48,
                            arcHeight: 42
                        )
                    }
                    boardState.pits[idx].danCount = 0
                }

                try? await sleepSeconds(0.55)
                if Task.isCancelled { return }

                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    boardState.addCaptured(dan: bottomRemaining, quan: false, to: .bottom)
                    boardState.addCaptured(dan: topRemaining, quan: false, to: .top)
                }
                try? await sleepSeconds(0.45)
                if Task.isCancelled { return }
            }
        }

        // Đồng bộ chính xác tuyệt đối với kết quả từ GameEngine
        withAnimation(.easeInOut(duration: 0.2)) {
            boardState = finalState
            floatingHand = nil
            activePitIndex = nil
            highlightedEmptyPitIndex = nil
            highlightedCapturePitIndex = nil
        }

        isAnimating = false

        if finalState.isGameOver {
            handleGameOver(finalState)
        } else {
            SoundManager.shared.play(.turnSwitch, volume: 0.5)
            statusBannerText = Self.turnText(for: finalState.currentTurn, mode: mode)
            triggerAIIfNeeded()
        }
    }

    // MARK: - AI Orchestration

    private func triggerAIIfNeeded() {
        guard case .vsAI(let difficulty) = mode,
              boardState.currentTurn == .top,
              !boardState.isGameOver else {
            return
        }

        isAIThinking = true
        statusBannerText = "Máy (\(difficulty.title)) đang tính nước..."

        let currentState = boardState
        let currentRules = rules

        aiTask?.cancel()
        aiTask = Task { [weak self] in
            guard let self else { return }

            let thinkDelay = difficulty == .easy ? 0.45 : (difficulty == .medium ? 0.60 : 0.72)
            let start = Date()

            let chosenMove = await Task.detached(priority: .userInitiated) {
                AIEngine.bestMove(for: currentState, difficulty: difficulty, rules: currentRules)
            }.value

            let elapsed = Date().timeIntervalSince(start)
            if elapsed < thinkDelay {
                try? await self.sleepSeconds(thinkDelay - elapsed)
            }

            if Task.isCancelled { return }

            self.isAIThinking = false
            guard let move = chosenMove else { return }

            // Nhá sáng ô máy sắp bốc 1 nhịp ngắn để người chơi dễ quan sát nước đi của máy
            self.activePitIndex = move.pitIndex
            try? await self.sleepSeconds(0.24 * self.settings.animationSpeed.durationMultiplier)
            if Task.isCancelled { return }

            self.runMoveWithAnimation(move)
        }
    }

    // MARK: - Game Over & Visual Helpers

    private func handleGameOver(_ finalState: BoardState) {
        let userWon: Bool
        switch mode {
        case .vsAI:
            userWon = (finalState.winner == .bottom || finalState.winner == nil)
        case .twoPlayers:
            userWon = true
        }

        if let winner = finalState.winner {
            statusBannerText = "\(playerName(for: winner)) chiến thắng!"
        } else {
            statusBannerText = "Hòa nhau đầy kịch tính!"
        }

        SoundManager.shared.play(userWon ? .victory : .defeat, volume: 0.9)
        HapticManager.shared.gameOver(won: userWon)

        Task { [weak self] in
            try? await self?.sleepSeconds(0.45)
            await MainActor.run {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                    self?.showGameOverOverlay = true
                }
            }
        }
    }

    private func spawnFlyingStone(
        from: CGPoint,
        to: CGPoint,
        isQuan: Bool,
        seed: Int,
        delay: Double,
        duration: Double,
        arcHeight: CGFloat
    ) {
        let item = FlyingStoneItem(
            id: UUID(),
            fromPoint: from,
            toPoint: to,
            isQuan: isQuan,
            colorSeed: seed,
            delay: delay,
            duration: duration,
            arcHeight: arcHeight
        )
        flyingStones.append(item)

        let cleanupDelay = delay + duration + 0.12
        Task { [weak self] in
            try? await self?.sleepSeconds(cleanupDelay)
            await MainActor.run {
                self?.flyingStones.removeAll { $0.id == item.id }
            }
        }
    }

    private func triggerRipple(at pitIndex: Int, color: Color) {
        let ripple = PitRipple(pitIndex: pitIndex, color: color)
        activeRipples.append(ripple)
        Task { [weak self] in
            try? await self?.sleepSeconds(0.55)
            await MainActor.run {
                self?.activeRipples.removeAll { $0.id == ripple.id }
            }
        }
    }

    private func showCallout(
        title: String,
        subtitle: String?,
        style: FloatingCallout.CalloutStyle,
        anchorPitIndex: Int?,
        duration: Double
    ) {
        calloutTask?.cancel()
        let callout = FloatingCallout(
            title: title,
            subtitle: subtitle,
            style: style,
            anchorPitIndex: anchorPitIndex
        )
        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            floatingCallout = callout
        }

        calloutTask = Task { [weak self] in
            try? await self?.sleepSeconds(duration)
            if Task.isCancelled { return }
            await MainActor.run {
                if self?.floatingCallout?.id == callout.id {
                    withAnimation(.easeOut(duration: 0.25)) {
                        self?.floatingCallout = nil
                    }
                }
            }
        }
    }

    private func cancelAllRunningWork() {
        animationTask?.cancel()
        aiTask?.cancel()
        calloutTask?.cancel()
        isAnimating = false
        isAIThinking = false
        floatingHand = nil
        flyingStones.removeAll()
        activeRipples.removeAll()
        floatingCallout = nil
        activePitIndex = nil
        highlightedEmptyPitIndex = nil
        highlightedCapturePitIndex = nil
    }

    private func sleepSeconds(_ seconds: Double) async throws {
        let clamped = max(0.01, seconds)
        try await Task.sleep(nanoseconds: UInt64(clamped * 1_000_000_000))
    }

    private static func turnText(for player: Player, mode: GameMode) -> String {
        switch (player, mode) {
        case (.bottom, .vsAI):
            return "Lượt của bạn • Chạm hoặc vuốt ô dân để rải"
        case (.top, .vsAI(let difficulty)):
            return "Lượt của Máy (\(difficulty.title))"
        case (.bottom, .twoPlayers):
            return "Lượt Người chơi 1 (Hàng dưới)"
        case (.top, .twoPlayers):
            return "Lượt Người chơi 2 (Hàng trên)"
        }
    }
}
