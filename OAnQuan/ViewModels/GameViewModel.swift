import Combine
import Foundation
import SwiftUI

/// Trạng thái bàn tay bốc & rải sỏi di chuyển theo từng ô trong lượt đi.
struct FloatingHandState: Equatable {
    var pitIndex: Int
    var stonesRemaining: Int
    var player: Player
    var isPickingUp: Bool
    var dropPulse: Int = 0
}

/// Một viên sỏi hoặc quân Quan đang bay trên màn hình (thả rơi xuống ô, gom ăn về giỏ, hoặc rải lại).
struct FlyingStoneItem: Identifiable, Equatable {
    enum MotionStyle: Equatable {
        /// Thả từ nắm tay rơi thẳng xuống hốc gỗ kèm độ nảy nhẹ
        case handDrop
        /// Bay vòng cung gom về giỏ khi ăn sỏi dân
        case captureSweep
        /// Bay hoành tráng kèm hào quang vàng khi ăn quân Quan
        case quanSweep
        /// Rải lại từ giỏ về 5 ô ruộng
        case refillScatter
    }

    let id: UUID
    let fromPoint: CGPoint
    let toPoint: CGPoint
    let isQuan: Bool
    let colorSeed: Int
    let delay: Double
    let duration: Double
    let arcHeight: CGFloat
    let style: MotionStyle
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

/// Vòng gợn sóng + tia bụi gỗ khi sỏi rơi xuống hốc gỗ.
struct PitRipple: Identifiable, Equatable {
    let id = UUID()
    let pitIndex: Int
    let color: Color
    let withSparks: Bool
}

/// Hiệu ứng vòng ánh sáng quét gom sỏi hoặc pháo hoa vàng khi ăn Quan ngay tại ô bị ăn.
struct CaptureBurstEffect: Identifiable, Equatable {
    let id = UUID()
    let pitIndex: Int
    let isQuan: Bool
}

/// Con số điểm bay lên ngay tại giỏ của người chơi khi sỏi gom ăn vừa chạm giỏ.
struct BasketGainPopup: Identifiable, Equatable {
    let id = UUID()
    let player: Player
    let text: String
    let isQuan: Bool
}

/// Nhắc nhở ngắn khi chuyển sang lượt người chơi mới.
struct TurnAnnouncement: Identifiable, Equatable {
    let id = UUID()
    let player: Player
    let title: String
    let subtitle: String
}

/// Lớp trạng thái hiệu ứng tách riêng khỏi `GameViewModel`!
/// Chỉ `AnimationOverlayView` lắng nghe đối tượng này, giúp `GameView`, `BoardView` và 12 `PitView`
/// KHÔNG BAO GIỜ bị vẽ lại khi tay di chuyển, sỏi bay hay vòng gợn sóng cập nhật!
@MainActor
final class BoardFXState: ObservableObject {
    @Published var floatingHand: FloatingHandState? = nil
    @Published var flyingStones: [FlyingStoneItem] = []
    @Published var activeRipples: [PitRipple] = []
    @Published var activeCaptureBursts: [CaptureBurstEffect] = []
    @Published var basketGainPopups: [BasketGainPopup] = []
    @Published var floatingCallout: FloatingCallout? = nil
    @Published var turnAnnouncement: TurnAnnouncement? = nil

    func resetAll() {
        floatingHand = nil
        flyingStones.removeAll()
        activeRipples.removeAll()
        activeCaptureBursts.removeAll()
        basketGainPopups.removeAll()
        floatingCallout = nil
        turnAnnouncement = nil
    }
}

/// ViewModel trung tâm điều phối toàn bộ luồng chơi, hoạt ảnh mượt mà 120fps,
/// hiệu ứng thả sỏi / gom ăn / ăn Quan, nhắc lượt nhấp nháy, chuỗi nhiều ván (Bán ruộng) và AI.
@MainActor
final class GameViewModel: ObservableObject {

    /// Trạng thái lớp phủ hiệu ứng tách biệt (không trigger re-render cho BoardView!).
    let fx = BoardFXState()

    // MARK: - Published Game State

    @Published private(set) var mode: GameMode
    @Published private(set) var rules: GameRules
    @Published private(set) var boardState: BoardState

    /// Chuỗi nhiều ván liên tiếp (Ván 1, Ván 2...)
    @Published private(set) var roundNumber: Int = 1
    @Published private(set) var bottomRoundsWon: Int = 0
    @Published private(set) var topRoundsWon: Int = 0

    @Published var selectedPitIndex: Int? = nil
    @Published var hoveredSwipeDirection: MoveDirection? = nil
    @Published var hintMove: GameMove? = nil

    @Published private(set) var isAnimating: Bool = false
    @Published private(set) var isAIThinking: Bool = false
    @Published private(set) var statusBannerText: String = ""

    // MARK: - Published Board Highlights

    @Published private(set) var activePitIndex: Int? = nil
    @Published private(set) var impactPitIndex: Int? = nil
    @Published private(set) var highlightedEmptyPitIndex: Int? = nil
    @Published private(set) var highlightedCapturePitIndex: Int? = nil
    @Published private(set) var bottomBasketPulseToken: Int = 0
    @Published private(set) var topBasketPulseToken: Int = 0
    @Published private(set) var showGameOverOverlay: Bool = false

    // MARK: - Board Coordinate Cache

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
    private var turnBannerTask: Task<Void, Never>?

    init(mode: GameMode, settings: SettingsStore) {
        self.mode = mode
        self.settings = settings
        self.rules = settings.rules
        self.boardState = BoardState.initial(rules: settings.rules, startingPlayer: .bottom)
        self.statusBannerText = ""
        self.statusBannerText = buildTurnStatusText(for: .bottom)
        announceTurn(for: .bottom)
    }

    deinit {
        animationTask?.cancel()
        aiTask?.cancel()
        calloutTask?.cancel()
        turnBannerTask?.cancel()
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
        return boardState.ownsPit(index, by: boardState.currentTurn) && boardState.pits[index].danCount > 0
    }

    func playerName(for player: Player) -> String {
        settings.resolvedName(for: player, mode: mode)
    }

    func shortOwnerTag(for player: Player) -> String {
        let name = playerName(for: player)
        if name.count <= 10 {
            return name
        }
        return String(name.prefix(9)) + "…"
    }

    /// Dòng thông tin Cầm / Bán ruộng luôn hiển thị trực quan trên bàn cờ từ Ván 2 trở đi hoặc khi có ruộng đổi chủ / nợ vay.
    var persistentLandLedgerText: String? {
        let bottomOwned = boardState.ownedPitCount(for: .bottom)
        let topOwned = boardState.ownedPitCount(for: .top)
        let hasSoldLand = bottomOwned != 5 || topOwned != 5
        let hasDebt = boardState.bottomDebtToTop > 0 || boardState.topDebtToBottom > 0
        guard roundNumber > 1 || hasSoldLand || hasDebt else { return nil }

        let bName = playerName(for: .bottom)
        let tName = playerName(for: .top)
        var segments: [String] = []

        if bottomOwned > 5 {
            let bought = bottomOwned - 5
            segments.append("Bán ruộng: \(tName) đã bán \(bought) ô cho \(bName) (\(bName) \(bottomOwned) ô – \(tName) \(topOwned) ô)")
        } else if topOwned > 5 {
            let bought = topOwned - 5
            segments.append("Bán ruộng: \(bName) đã bán \(bought) ô cho \(tName) (\(bName) \(bottomOwned) ô – \(tName) \(topOwned) ô)")
        } else {
            segments.append("Ván \(roundNumber) • Ruộng cân bằng 5 – 5")
        }

        if boardState.bottomDebtToTop > 0 {
            segments.append("\(bName) nợ \(boardState.bottomDebtToTop) dân")
        }
        if boardState.topDebtToBottom > 0 {
            segments.append("\(tName) nợ \(boardState.topDebtToBottom) dân")
        }

        return segments.joined(separator: "  •  ")
    }

    func refreshPlayerNames() {
        objectWillChange.send()
        if !boardState.isGameOver && !isAnimating {
            statusBannerText = buildTurnStatusText(for: boardState.currentTurn)
        }
    }

    func updatePlayerName(_ newName: String, for player: Player) {
        settings.updateCustomName(newName, for: player, mode: mode)
        refreshPlayerNames()
    }

    func score(for player: Player) -> Int {
        boardState.netScore(for: player, rules: rules)
    }

    /// Kết quả quyết toán Bán/Chuộc ruộng & kiểm tra Thua chung cuộc khi kết thúc ván.
    var currentRoundSettlement: RoundLandSettlement? {
        guard boardState.isGameOver else { return nil }
        return boardState.computeNextRoundSettlement(rules: rules)
    }

    // MARK: - User Interactions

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

    func clearSelection() {
        guard !isAnimating else { return }
        selectedPitIndex = nil
        hoveredSwipeDirection = nil
    }

    func commitMove(pitIndex: Int, direction: MoveDirection) {
        guard isHumanTurn,
              boardState.ownsPit(pitIndex, by: boardState.currentTurn),
              boardState.pits[pitIndex].danCount > 0 else { return }

        selectedPitIndex = nil
        hoveredSwipeDirection = nil
        hintMove = nil
        fx.turnAnnouncement = nil

        undoStack.append(boardState)
        if undoStack.count > 25 {
            undoStack.removeFirst()
        }
        canUndo = !undoStack.isEmpty

        let move = GameMove(pitIndex: pitIndex, direction: direction)
        runMoveWithAnimation(move)
    }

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
                let rowSide = currentBoard.pits[move.pitIndex].homeSide ?? currentBoard.currentTurn
                self.showCallout(
                    title: "Gợi ý nước đi",
                    subtitle: "Rải \(move.direction.vietnameseLabel(for: rowSide).lowercased())",
                    style: .neutral,
                    anchorPitIndex: move.pitIndex,
                    duration: 2.2
                )
            }
        }
    }

    func undoLastTurn() {
        guard let previous = undoStack.popLast() else { return }
        cancelAllRunningWork()

        boardState = previous
        canUndo = !undoStack.isEmpty
        selectedPitIndex = nil
        hoveredSwipeDirection = nil
        hintMove = nil
        showGameOverOverlay = false
        statusBannerText = buildTurnStatusText(for: boardState.currentTurn)
        announceTurn(for: boardState.currentTurn)

        SoundManager.shared.play(.uiTap, volume: 0.75)
        HapticManager.shared.tap()
        showCallout(
            title: "Đã đi lại!",
            subtitle: "Khôi phục bàn cờ trước nước đi vừa rồi",
            style: .neutral,
            anchorPitIndex: nil,
            duration: 0.95
        )
    }

    /// Chơi lại mới hoàn toàn từ Ván 1 (xóa nợ vay & tỷ số ván).
    func restartGame(newMode: GameMode? = nil) {
        cancelAllRunningWork()
        if let newMode {
            self.mode = newMode
        }
        self.rules = settings.rules
        self.roundNumber = 1
        self.bottomRoundsWon = 0
        self.topRoundsWon = 0
        self.boardState = BoardState.initial(rules: self.rules, startingPlayer: .bottom)
        self.undoStack.removeAll()
        self.canUndo = false
        self.selectedPitIndex = nil
        self.hoveredSwipeDirection = nil
        self.hintMove = nil
        self.showGameOverOverlay = false
        self.statusBannerText = buildTurnStatusText(for: .bottom)

        SoundManager.shared.play(.uiTap, volume: 0.7)
        HapticManager.shared.tap()
        announceTurn(for: .bottom)
    }

    /// Sang ván tiếp theo theo luật truyền thống "Hết quan, tàn dân, thu quân, bán ruộng":
    /// - Áp dụng chuyển nhượng ô ruộng (bán/cầm hoặc chuộc lại ruộng) và khoản nợ lẻ (< 5 dân).
    /// - Nếu đã có người thắng chung cuộc (đối thủ mất hết 5 ô hoặc nợ ≥ 25 dân), đặt lại trận mới.
    func startNextRoundWithBorrowing() {
        let settlement = boardState.computeNextRoundSettlement(rules: rules)
        if settlement.isMatchOver {
            restartGame()
            return
        }

        let previousWinner = boardState.winner
        cancelAllRunningWork()

        self.rules = settings.rules
        self.roundNumber += 1

        let starter: Player
        if case .vsAI = mode {
            starter = .bottom
        } else if let winner = previousWinner {
            starter = winner.opponent
        } else {
            starter = (roundNumber % 2 == 1) ? .bottom : .top
        }

        self.boardState = BoardState.initial(
            rules: self.rules,
            startingPlayer: starter,
            carriedBottomDebt: settlement.carriedBottomDebt,
            carriedTopDebt: settlement.carriedTopDebt,
            pitOwners: settlement.nextPitOwners
        )
        self.undoStack.removeAll()
        self.canUndo = false
        self.selectedPitIndex = nil
        self.hoveredSwipeDirection = nil
        self.hintMove = nil
        self.showGameOverOverlay = false
        self.statusBannerText = buildTurnStatusText(for: starter)

        SoundManager.shared.play(.refill, volume: 0.85)
        HapticManager.shared.tap()

        let delta = settlement.netPitsTransferredToBottom
        let returned = settlement.returnedPitsCount
        let sold = settlement.newlySoldPitsCount
        if delta > 0 {
            let actionTitle: String
            if returned > 0 && sold > 0 {
                actionTitle = "Ván \(roundNumber) • Chuộc \(returned) ô & mua thêm \(sold) ô!"
            } else if returned > 0 {
                actionTitle = "Ván \(roundNumber) • Chuộc lại \(returned) ô ruộng!"
            } else {
                actionTitle = "Ván \(roundNumber) • Mua thêm \(sold) ô ruộng!"
            }
            let debtNote = settlement.carriedTopDebt > 0 ? " • \(playerName(for: .top)) nợ lẻ \(settlement.carriedTopDebt) dân" : ""
            showCallout(
                title: actionTitle,
                subtitle: "Ruộng hiện tại: \(playerName(for: .bottom)) \(settlement.bottomOwnedCount) ô – \(playerName(for: .top)) \(settlement.topOwnedCount) ô\(debtNote)",
                style: .refill,
                anchorPitIndex: nil,
                duration: 2.8
            )
        } else if delta < 0 {
            let actionTitle: String
            if returned > 0 && sold > 0 {
                actionTitle = "Ván \(roundNumber) • Trả \(returned) ô & bán thêm \(sold) ô!"
            } else if returned > 0 {
                actionTitle = "Ván \(roundNumber) • Trả lại \(returned) ô cho \(playerName(for: .top))!"
            } else {
                actionTitle = "Ván \(roundNumber) • Cầm/Bán \(sold) ô ruộng!"
            }
            let debtNote = settlement.carriedBottomDebt > 0 ? " • \(playerName(for: .bottom)) nợ lẻ \(settlement.carriedBottomDebt) dân" : ""
            showCallout(
                title: actionTitle,
                subtitle: "Ruộng hiện tại: \(playerName(for: .bottom)) \(settlement.bottomOwnedCount) ô – \(playerName(for: .top)) \(settlement.topOwnedCount) ô\(debtNote)",
                style: .warning,
                anchorPitIndex: nil,
                duration: 2.8
            )
        } else if settlement.carriedBottomDebt > 0 || settlement.carriedTopDebt > 0 {
            let debtor = settlement.carriedBottomDebt > 0 ? playerName(for: .bottom) : playerName(for: .top)
            let amt = max(settlement.carriedBottomDebt, settlement.carriedTopDebt)
            showCallout(
                title: "Ván \(roundNumber) • Vay lẻ \(amt) dân",
                subtitle: "\(debtor) mang khoản nợ lẻ \(amt) dân sang ván mới",
                style: .refill,
                anchorPitIndex: nil,
                duration: 2.4
            )
        } else {
            announceTurn(for: starter)
        }

        if starter == .top, case .vsAI = mode {
            triggerAIIfNeeded()
        }
    }

    func syncRulesIfAtStart() {
        if boardState.turnCount == 0 && !isAnimating {
            rules = settings.rules
            boardState = BoardState.initial(
                rules: rules,
                startingPlayer: boardState.currentTurn,
                carriedBottomDebt: boardState.bottomDebtToTop,
                carriedTopDebt: boardState.topDebtToBottom,
                pitOwners: boardState.currentPitOwnersMap
            )
        }
    }

    func cycleAnimationSpeed() {
        settings.animationSpeed = settings.animationSpeed.next
        SoundManager.shared.play(.uiTap, volume: 0.55)
        HapticManager.shared.tap()
    }

    // MARK: - Animation Pipeline (Nhịp thả sỏi êm, rõ từng viên + hiệu ứng gom ăn & ăn Quan)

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
                        duration: 1.05 * mult()
                    )
                    try? await sleepSeconds(0.32 * mult())
                    if Task.isCancelled { return }
                }

                // Rút quân khỏi ô nhấc lên nắm tay
                withAnimation(.spring(response: 0.30, dampingFraction: 0.74)) {
                    boardState.pits[pitIndex].danCount = 0
                    fx.floatingHand = FloatingHandState(
                        pitIndex: pitIndex,
                        stonesRemaining: stoneCount,
                        player: player,
                        isPickingUp: true
                    )
                }
                triggerRipple(at: pitIndex, color: FolkTheme.parchment.opacity(0.75), withSparks: false)
                SoundManager.shared.play(.pickup, volume: 0.85)
                HapticManager.shared.pickup()
                statusBannerText = isRelay
                    ? "\(playerName(for: player)) bốc nối tiếp (\(stoneCount) quân)..."
                    : "\(playerName(for: player)) đang rải \(stoneCount) quân..."

                try? await sleepSeconds(0.46 * mult())
                if Task.isCancelled { return }

            case let .drop(player, _, toPitIndex, remainingInHand):
                // Đồng bộ 100% pha chuyển động giữa bàn tay và viên sỏi:
                // 1) Bàn tay lướt êm từ ô trước sang ĐÚNG TRÊN TÂM ô đích (lúc này viên sỏi vẫn đang trên tay!)
                // 2) Khi tay đã tới đúng ô đích -> đầu ngón tay gật nhẹ thả 1 viên sỏi rơi thẳng xuống hốc gỗ!
                // 3) Viên sỏi chạm đáy -> kêu lách cách + gợn sóng + cộng +1 vào ô!
                let glideDur = max(0.14, 0.25 * mult())
                let fallDur = max(0.10, 0.16 * mult())
                let isLastStoneInHand = (remainingInHand == 0)

                // Pha 1: Bàn tay lướt mượt sang đúng phía trên ô đích (vẫn giữ nguyên số sỏi đang cầm)
                let currentPulse = fx.floatingHand?.dropPulse ?? 0
                withAnimation(.easeInOut(duration: glideDur)) {
                    fx.floatingHand = FloatingHandState(
                        pitIndex: toPitIndex,
                        stonesRemaining: remainingInHand + 1,
                        player: player,
                        isPickingUp: false,
                        dropPulse: currentPulse
                    )
                }
                try? await sleepSeconds(glideDur)
                if Task.isCancelled { return }

                // Pha 2: Tay ĐÃ TỚI Ô -> đầu ngón tay gật nhẹ thả 1 viên rơi thẳng từ đầu ngón xuống tâm ô!
                fx.floatingHand = FloatingHandState(
                    pitIndex: toPitIndex,
                    stonesRemaining: remainingInHand,
                    player: player,
                    isPickingUp: false,
                    dropPulse: currentPulse + 1
                )

                if let toPt = pitCenters[toPitIndex] {
                    spawnFlyingStone(
                        from: CGPoint(x: toPt.x, y: toPt.y - 26),
                        to: toPt,
                        isQuan: false,
                        seed: toPitIndex * 17 + remainingInHand,
                        delay: 0,
                        duration: fallDur,
                        arcHeight: 0,
                        style: .handDrop
                    )
                }

                try? await sleepSeconds(fallDur)
                if Task.isCancelled { return }

                // Pha 3: Viên sỏi chạm đáy hốc gỗ -> cập nhật gọn 1 lần, âm thanh chạy background queue
                activePitIndex = toPitIndex
                boardState.pits[toPitIndex].danCount += 1
                triggerRipple(at: toPitIndex, color: FolkTheme.warmGold, withSparks: true)
                SoundManager.shared.playStoneDrop()
                HapticManager.shared.stoneDrop()

                if isLastStoneInHand {
                    try? await sleepSeconds(0.10 * mult())
                    if Task.isCancelled { return }
                }

            case let .capture(player, emptyPitIndex, targetPitIndex, capturedDan, capturedQuan, pointsEarned, comboIndex):
                // Hạ tay để chuẩn bị hiệu ứng gom ăn hoành tráng
                withAnimation(.easeOut(duration: 0.2)) {
                    fx.floatingHand = nil
                }

                // 1) Nhấn mạnh ô đệm trống + ô mục tiêu sắp bị gom ăn
                highlightedEmptyPitIndex = emptyPitIndex
                highlightedCapturePitIndex = targetPitIndex
                activePitIndex = targetPitIndex

                let calloutTitle: String
                if capturedQuan {
                    calloutTitle = comboIndex > 1 ? "ĂN QUAN LIÊN HOÀN!" : "ĂN QUAN! +\(pointsEarned)"
                } else if comboIndex >= 3 {
                    calloutTitle = "LIÊN HOÀN ×\(comboIndex)! +\(pointsEarned)"
                } else if comboIndex == 2 {
                    calloutTitle = "ĂN KÉP ×2! +\(pointsEarned)"
                } else {
                    calloutTitle = "ĂN SỎI +\(pointsEarned)!"
                }

                let calloutSubtitle: String?
                if capturedQuan {
                    calloutSubtitle = capturedDan > 0 ? "1 Quân Quan + \(capturedDan) dân thu về giỏ!" : "Thu trọn Quân Quan về giỏ!"
                } else {
                    calloutSubtitle = "Gom \(capturedDan) quân dân về giỏ"
                }

                showCallout(
                    title: calloutTitle,
                    subtitle: calloutSubtitle,
                    style: capturedQuan ? .quanCapture : .capture,
                    anchorPitIndex: capturedQuan ? nil : targetPitIndex,
                    duration: (capturedQuan ? 1.85 : 1.30) * mult()
                )
                statusBannerText = capturedQuan
                    ? "🎉 \(playerName(for: player)) ĂN QUAN (+\(pointsEarned) điểm)!"
                    : "\(playerName(for: player)) gom ăn +\(pointsEarned) điểm!"

                // Dừng nhịp để người chơi nhìn rõ ô trống đệm + ô mục tiêu bừng sáng
                try? await sleepSeconds((capturedQuan ? 0.42 : 0.32) * mult())
                if Task.isCancelled { return }

                // 2) Kích hoạt hiệu ứng quét gom sỏi / pháo hoa vàng ăn Quan, âm thanh & lồng tiếng nữ miền Nam!
                triggerCaptureBurst(at: targetPitIndex, isQuan: capturedQuan)
                triggerRipple(at: targetPitIndex, color: capturedQuan ? FolkTheme.emberRed : FolkTheme.brightGold, withSparks: true)
                SoundManager.shared.playCapture(isQuan: capturedQuan, comboIndex: comboIndex)
                HapticManager.shared.capture(isQuan: capturedQuan)

                // Lồng tiếng giọng nữ miền Nam (trễ nhẹ 0.16s sau tiếng chiêng/phách để nghe rõ cả 2 lớp âm!)
                if capturedQuan && comboIndex >= 2 {
                    SoundManager.shared.playVoice(.quanCombo, delay: 0.16)
                } else if capturedQuan {
                    SoundManager.shared.playVoice(.quanCapture, delay: 0.16)
                } else if comboIndex >= 3 {
                    SoundManager.shared.playVoice(.combo3, delay: 0.14)
                } else if comboIndex == 2 {
                    SoundManager.shared.playVoice(.combo2, delay: 0.14)
                }

                // 3) Phóng dòng sỏi & quân Quan bay vòng cung thu về giỏ người ăn!
                let basketPoint = (player == .bottom) ? bottomBasketCenter : topBasketCenter
                let sweepDuration = (capturedQuan ? 0.78 : 0.62) * mult()

                if let sourcePoint = pitCenters[targetPitIndex], basketPoint != .zero {
                    let visualCount = min(max(capturedDan, capturedQuan ? 0 : 1), 14)
                    for i in 0..<visualCount {
                        let angle = Double(i) * 1.15
                        let jitterX = CGFloat(cos(angle)) * 11
                        let jitterY = CGFloat(sin(angle)) * 9
                        spawnFlyingStone(
                            from: CGPoint(x: sourcePoint.x + jitterX, y: sourcePoint.y + jitterY),
                            to: basketPoint,
                            isQuan: false,
                            seed: targetPitIndex * 31 + i,
                            delay: Double(i) * 0.042 * mult(),
                            duration: sweepDuration,
                            arcHeight: 54 + CGFloat(i % 4) * 16,
                            style: .captureSweep
                        )
                    }
                    if capturedQuan {
                        spawnFlyingStone(
                            from: sourcePoint,
                            to: basketPoint,
                            isQuan: true,
                            seed: targetPitIndex * 99,
                            delay: 0.08 * mult(),
                            duration: 0.92 * mult(),
                            arcHeight: 88,
                            style: .quanSweep
                        )
                    }
                }

                // Rút quân khỏi ô bị ăn
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                    boardState.pits[targetPitIndex].danCount = 0
                    boardState.pits[targetPitIndex].hasQuan = false
                }

                try? await sleepSeconds((capturedQuan ? 0.78 : 0.56) * mult())
                if Task.isCancelled { return }

                // 4) Sỏi chạm vào giỏ -> giỏ nảy sáng + bật chữ "+điểm" bay lên ngay tại giỏ + nhảy số điểm!
                withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                    boardState.addCaptured(dan: capturedDan, quan: capturedQuan, to: player)
                    if player == .bottom {
                        bottomBasketPulseToken += 1
                    } else {
                        topBasketPulseToken += 1
                    }
                }
                spawnBasketGainPopup(
                    for: player,
                    text: capturedQuan ? "+\(pointsEarned) QUAN!" : "+\(pointsEarned)",
                    isQuan: capturedQuan
                )

                try? await sleepSeconds((capturedQuan ? 0.62 : 0.36) * mult())
                if Task.isCancelled { return }

                highlightedEmptyPitIndex = nil
                highlightedCapturePitIndex = nil

            case let .stopTurn(_, reason, atPitIndex):
                withAnimation(.easeOut(duration: 0.22)) {
                    fx.floatingHand = nil
                }
                activePitIndex = atPitIndex
                if reason == .forbiddenEarlyQuan {
                    showCallout(
                        title: "Chưa đủ ăn Quan",
                        subtitle: "Cần ít nhất \(rules.minDanToCaptureQuan) dân ở ô Quan",
                        style: .warning,
                        anchorPitIndex: atPitIndex,
                        duration: 1.5
                    )
                    try? await sleepSeconds(0.65 * mult())
                } else if reason == .hitQuanPit {
                    triggerRipple(at: atPitIndex, color: FolkTheme.parchment.opacity(0.65), withSparks: false)
                    try? await sleepSeconds(0.32 * mult())
                } else {
                    try? await sleepSeconds(0.24 * mult())
                }
                if Task.isCancelled { return }

            case let .refill(player, fromOwnDan, borrowedDan, placedPits):
                let refillCount = placedPits.count
                let title = borrowedDan > 0 ? "Rải lại • Vay \(borrowedDan) quân!" : "Hết dân • Rải lại \(refillCount) quân"
                let subtitle = borrowedDan > 0
                    ? "\(playerName(for: player)) lấy \(fromOwnDan) dân và mượn đối thủ \(borrowedDan) dân"
                    : "\(playerName(for: player)) lấy \(refillCount) dân từ giỏ rải vào \(refillCount) ô ruộng"

                showCallout(
                    title: title,
                    subtitle: subtitle,
                    style: .refill,
                    anchorPitIndex: nil,
                    duration: 1.8 * mult()
                )
                statusBannerText = title
                SoundManager.shared.play(.refill, volume: 0.88)
                HapticManager.shared.refill()

                withAnimation(.easeInOut(duration: 0.28)) {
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
                            delay: Double(offset) * 0.11 * mult(),
                            duration: 0.44 * mult(),
                            arcHeight: 44,
                            style: .refillScatter
                        )
                    }
                }

                try? await sleepSeconds(0.38 * mult())
                if Task.isCancelled { return }

                for pitIndex in placedPits {
                    if Task.isCancelled { return }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.70)) {
                        boardState.pits[pitIndex].danCount += 1
                    }
                    triggerRipple(at: pitIndex, color: FolkTheme.warmGold, withSparks: true)
                    SoundManager.shared.playStoneDrop()
                    try? await sleepSeconds(0.11 * mult())
                }

                try? await sleepSeconds(0.45 * mult())
                if Task.isCancelled { return }

            case let .endgameSweep(bottomRemaining, topRemaining, bottomPits, topPits):
                showCallout(
                    title: "Hết Quan • Thu Ruộng!",
                    subtitle: "Ruộng nhà ai nhà nấy thu về giỏ",
                    style: .quanCapture,
                    anchorPitIndex: nil,
                    duration: 1.9
                )
                statusBannerText = "Cả 2 Quan đã hết — Đang thu quân ruộng mỗi bên..."
                SoundManager.shared.play(.capture, volume: 0.92)

                for (i, idx) in bottomPits.enumerated() {
                    if let src = pitCenters[idx], bottomBasketCenter != .zero {
                        spawnFlyingStone(
                            from: src,
                            to: bottomBasketCenter,
                            isQuan: false,
                            seed: idx * 19,
                            delay: Double(i) * 0.08,
                            duration: 0.60,
                            arcHeight: 48,
                            style: .captureSweep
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
                            delay: Double(i) * 0.08,
                            duration: 0.60,
                            arcHeight: 48,
                            style: .captureSweep
                        )
                    }
                    boardState.pits[idx].danCount = 0
                }

                try? await sleepSeconds(0.75)
                if Task.isCancelled { return }

                withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) {
                    boardState.addCaptured(dan: bottomRemaining, quan: false, to: .bottom)
                    boardState.addCaptured(dan: topRemaining, quan: false, to: .top)
                    if bottomRemaining > 0 { bottomBasketPulseToken += 1 }
                    if topRemaining > 0 { topBasketPulseToken += 1 }
                }
                if bottomRemaining > 0 {
                    spawnBasketGainPopup(for: .bottom, text: "+\(bottomRemaining) thu ruộng", isQuan: false)
                }
                if topRemaining > 0 {
                    spawnBasketGainPopup(for: .top, text: "+\(topRemaining) thu ruộng", isQuan: false)
                }

                try? await sleepSeconds(0.65)
                if Task.isCancelled { return }
            }
        }

        // Đồng bộ chính xác tuyệt đối với kết quả từ GameEngine
        fx.floatingHand = nil
        withAnimation(.easeInOut(duration: 0.22)) {
            boardState = finalState
            activePitIndex = nil
            impactPitIndex = nil
            highlightedEmptyPitIndex = nil
            highlightedCapturePitIndex = nil
        }

        isAnimating = false

        if finalState.isGameOver {
            await handleGameOver(finalState)
        } else {
            SoundManager.shared.play(.turnSwitch, volume: 0.55)
            statusBannerText = buildTurnStatusText(for: finalState.currentTurn)
            announceTurn(for: finalState.currentTurn)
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

            let thinkDelay = difficulty == .easy ? 0.55 : (difficulty == .medium ? 0.72 : 0.85)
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

            self.activePitIndex = move.pitIndex
            try? await self.sleepSeconds(0.32 * self.settings.animationSpeed.durationMultiplier)
            if Task.isCancelled { return }

            self.runMoveWithAnimation(move)
        }
    }

    // MARK: - Game Over & Visual Helpers

    private func handleGameOver(_ finalState: BoardState) async {
        if finalState.winner == .bottom {
            bottomRoundsWon += 1
        } else if finalState.winner == .top {
            topRoundsWon += 1
        }

        let userWon: Bool
        switch mode {
        case .vsAI:
            userWon = (finalState.winner == .bottom || finalState.winner == nil)
        case .twoPlayers:
            userWon = true
        }

        let settlement = finalState.computeNextRoundSettlement(rules: rules)
        if let grandWinner = settlement.matchWinner {
            statusBannerText = "🏆 \(playerName(for: grandWinner)) ĐẠI THẮNG CHUNG CUỘC!"
        } else if let winner = finalState.winner {
            statusBannerText = "\(playerName(for: winner)) chiến thắng Ván \(roundNumber)!"
        } else {
            statusBannerText = "Hòa nhau ở Ván \(roundNumber)!"
        }

        SoundManager.shared.play(userWon ? .victory : .defeat, volume: 0.92)
        HapticManager.shared.gameOver(won: userWon)

        // Lồng tiếng chúc mừng chiến thắng / hòa / khích lệ khi bảng tổng kết bật lên!
        if let grandWinner = settlement.matchWinner {
            if mode.isVsAI && grandWinner == .top {
                SoundManager.shared.playVoice(.loseAI, delay: 0.30)
            } else {
                SoundManager.shared.playVoice(.winMatch, delay: 0.32)
            }
        } else if finalState.winner == nil {
            SoundManager.shared.playVoice(.draw, delay: 0.28)
        } else if mode.isVsAI && finalState.winner == .top {
            SoundManager.shared.playVoice(.loseAI, delay: 0.28)
        } else {
            SoundManager.shared.playVoice(.winRound, delay: 0.30)
        }

        // Dọn dẹp các nhãn nổi tạm thời và tự động mở ngay bảng tổng kết ván đấu!
        calloutTask?.cancel()
        turnBannerTask?.cancel()
        fx.floatingCallout = nil
        fx.turnAnnouncement = nil

        try? await sleepSeconds(0.28)
        guard !Task.isCancelled, boardState.isGameOver else { return }
        withAnimation(.easeOut(duration: 0.25)) {
            showGameOverOverlay = true
        }
    }

    func presentGameOverOverlay() {
        guard boardState.isGameOver else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            showGameOverOverlay = true
        }
    }

    private func announceTurn(for player: Player) {
        turnBannerTask?.cancel()
        let name = playerName(for: player)
        let boughtCount = boardState.ownedDanPitIndices(for: player).filter { boardState.pits[$0].isSoldToOpponent }.count
        let title: String
        let subtitle: String
        switch (player, mode) {
        case (.bottom, .vsAI):
            title = "Đến lượt \(name)!"
            subtitle = boughtCount > 0
                ? "Bốc được cả \(boughtCount) ô có cờ đã mua ở hàng trên"
                : "Chạm hoặc vuốt ô ruộng hàng dưới để rải"
        case (.top, .vsAI):
            title = "Đến lượt \(name)"
            subtitle = "Máy đang suy nghĩ nước đi..."
        case (.bottom, .twoPlayers):
            title = "Đến lượt \(name)!"
            subtitle = boughtCount > 0
                ? "Hàng dưới + \(boughtCount) ô có cờ đã mua bên hàng trên"
                : "Chọn ô ruộng ở hàng dưới"
        case (.top, .twoPlayers):
            title = "Đến lượt \(name)!"
            subtitle = boughtCount > 0
                ? "Hàng trên + \(boughtCount) ô có cờ đã mua bên hàng dưới"
                : "Chọn ô ruộng ở hàng trên"
        }

        let announcement = TurnAnnouncement(player: player, title: title, subtitle: subtitle)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
            fx.turnAnnouncement = announcement
        }

        turnBannerTask = Task { [weak self] in
            try? await self?.sleepSeconds(1.35)
            if Task.isCancelled { return }
            await MainActor.run {
                if self?.fx.turnAnnouncement?.id == announcement.id {
                    withAnimation(.easeOut(duration: 0.32)) {
                        self?.fx.turnAnnouncement = nil
                    }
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
        arcHeight: CGFloat,
        style: FlyingStoneItem.MotionStyle
    ) {
        let item = FlyingStoneItem(
            id: UUID(),
            fromPoint: from,
            toPoint: to,
            isQuan: isQuan,
            colorSeed: seed,
            delay: delay,
            duration: duration,
            arcHeight: arcHeight,
            style: style
        )
        fx.flyingStones.append(item)

        let cleanupDelay = delay + duration + 0.02
        Task { [weak self] in
            try? await self?.sleepSeconds(cleanupDelay)
            await MainActor.run {
                self?.fx.flyingStones.removeAll { $0.id == item.id }
            }
        }
    }

    private func triggerRipple(at pitIndex: Int, color: Color, withSparks: Bool) {
        let ripple = PitRipple(pitIndex: pitIndex, color: color, withSparks: withSparks)
        fx.activeRipples.append(ripple)
        Task { [weak self] in
            try? await self?.sleepSeconds(0.50)
            await MainActor.run {
                self?.fx.activeRipples.removeAll { $0.id == ripple.id }
            }
        }
    }

    private func triggerCaptureBurst(at pitIndex: Int, isQuan: Bool) {
        let burst = CaptureBurstEffect(pitIndex: pitIndex, isQuan: isQuan)
        fx.activeCaptureBursts.append(burst)
        Task { [weak self] in
            try? await self?.sleepSeconds(isQuan ? 1.35 : 0.85)
            await MainActor.run {
                self?.fx.activeCaptureBursts.removeAll { $0.id == burst.id }
            }
        }
    }

    private func spawnBasketGainPopup(for player: Player, text: String, isQuan: Bool) {
        let popup = BasketGainPopup(player: player, text: text, isQuan: isQuan)
        fx.basketGainPopups.append(popup)
        Task { [weak self] in
            try? await self?.sleepSeconds(1.25)
            await MainActor.run {
                self?.fx.basketGainPopups.removeAll { $0.id == popup.id }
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
        withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
            fx.floatingCallout = callout
        }

        calloutTask = Task { [weak self] in
            try? await self?.sleepSeconds(duration)
            if Task.isCancelled { return }
            await MainActor.run {
                if self?.fx.floatingCallout?.id == callout.id {
                    withAnimation(.easeOut(duration: 0.28)) {
                        self?.fx.floatingCallout = nil
                    }
                }
            }
        }
    }

    private func cancelAllRunningWork() {
        animationTask?.cancel()
        aiTask?.cancel()
        calloutTask?.cancel()
        turnBannerTask?.cancel()
        isAnimating = false
        isAIThinking = false
        fx.resetAll()
        activePitIndex = nil
        impactPitIndex = nil
        highlightedEmptyPitIndex = nil
        highlightedCapturePitIndex = nil
    }

    private func sleepSeconds(_ seconds: Double) async throws {
        let clamped = max(0.01, seconds)
        try await Task.sleep(nanoseconds: UInt64(clamped * 1_000_000_000))
    }

    private func buildTurnStatusText(for player: Player) -> String {
        let name = playerName(for: player)
        let boughtCount = boardState.ownedDanPitIndices(for: player).filter { boardState.pits[$0].isSoldToOpponent }.count
        switch (player, mode) {
        case (.bottom, .vsAI):
            return boughtCount > 0
                ? "Lượt \(name) • Có \(boughtCount) ô đã mua ở hàng trên"
                : "Lượt \(name) • Chạm hoặc vuốt ô dân để rải"
        case (.top, .vsAI):
            return "Lượt \(name)"
        case (.bottom, .twoPlayers):
            return boughtCount > 0
                ? "Lượt \(name) (Hàng dưới + \(boughtCount) ô đã mua)"
                : "Lượt \(name) (Hàng dưới)"
        case (.top, .twoPlayers):
            return boughtCount > 0
                ? "Lượt \(name) (Hàng trên + \(boughtCount) ô đã mua)"
                : "Lượt \(name) (Hàng trên)"
        }
    }
}
