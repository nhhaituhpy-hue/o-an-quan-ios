import SwiftUI

/// Màn hình bàn chơi chính ở chế độ ngang (Landscape) trên nền sân gạch tàu & chiếu cói làng quê.
struct GameView: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var viewModel: GameViewModel
    let onExitToMenu: () -> Void

    @State private var showRulesSheet = false
    @State private var showSettingsSheet = false
    @State private var showRestartConfirm = false
    @State private var showExitConfirm = false

    @State private var renamingPlayer: Player? = nil
    @State private var draftPlayerName: String = ""

    init(mode: GameMode, settings: SettingsStore, onExitToMenu: @escaping () -> Void) {
        self.settings = settings
        self.onExitToMenu = onExitToMenu
        _viewModel = StateObject(wrappedValue: GameViewModel(mode: mode, settings: settings))
    }

    var body: some View {
        ZStack {
            // 1. Bố cục chính đo chuẩn theo kích thước màn hình thật (không bị ảnh nền kéo giãn trên iPad!)
            GeometryReader { geo in
                let isCompactHeight = geo.size.height < 460
                let isCompactWidth = geo.size.width < 760
                let horizontalPad = max(12, min(28, geo.size.width * 0.026))
                let maxBoardWidth = min(geo.size.width - horizontalPad * 2, isCompactHeight ? 740 : min(geo.size.width * 0.84, 980))
                let boardHeight = isCompactHeight
                    ? min(232, geo.size.height * 0.54)
                    : min(440, geo.size.height * 0.54)

                VStack(spacing: isCompactHeight ? 4 : 8) {
                    // Thanh công cụ trên cùng — co giãn thông minh theo iPhone SE đến iPad Pro, không bao giờ lẹm nút
                    topToolbar(isCompactHeight: isCompactHeight, isCompactWidth: isCompactWidth)
                        .padding(.horizontal, horizontalPad)
                        .zIndex(20)

                    // Vùng bàn chơi phía dưới thanh công cụ
                    ZStack {
                        // Chạm vùng trống xung quanh bàn cờ để bỏ chọn ô
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.clearSelection()
                            }

                        VStack(spacing: isCompactHeight ? 5 : 8) {
                            // Dải thông tin Bán / Cầm ruộng cố định (hoặc nút mở bảng tổng kết nếu ván đã kết thúc)
                            if viewModel.boardState.isGameOver && !viewModel.showGameOverOverlay {
                                Button {
                                    SoundManager.shared.play(.uiTap, volume: 0.7)
                                    viewModel.presentGameOverOverlay()
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: "trophy.fill")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(FolkTheme.brightGold)
                                        Text("Ván \(viewModel.roundNumber) đã kết thúc • Nhấn để xem Tổng kết & Ván tiếp")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(FolkTheme.brightGold)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                            } else if let ledgerText = viewModel.persistentLandLedgerText {
                                HStack(spacing: 7) {
                                    Image(systemName: "flag.2.crossed.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(FolkTheme.brightGold)
                                    Text(ledgerText)
                                        .font(.system(size: isCompactHeight ? 10.5 : 12, weight: .bold))
                                        .foregroundStyle(FolkTheme.parchment)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, isCompactHeight ? 4 : 6)
                                .background(
                                    Capsule()
                                        .fill(FolkTheme.lacquerRed.opacity(0.88))
                                        .overlay(Capsule().strokeBorder(FolkTheme.brightGold.opacity(0.85), lineWidth: 1.2))
                                )
                                .shadow(color: Color.black.opacity(0.45), radius: 5, y: 2)
                                .padding(.horizontal, horizontalPad)
                            }

                            Spacer(minLength: 2)

                            // Cụm Giỏ trên + Bàn gỗ Ô Ăn Quan + Giỏ dưới canh giữa hoàn hảo trên tấm chiếu
                            VStack(spacing: isCompactHeight ? 6 : 12) {
                                PlayerBasketView(
                                    player: .top,
                                    name: viewModel.playerName(for: .top),
                                    capturedQuan: viewModel.boardState.topCapturedQuan,
                                    capturedDan: viewModel.boardState.topCapturedDan,
                                    debtOwed: viewModel.boardState.topDebtToBottom,
                                    netScore: viewModel.score(for: .top),
                                    ownedPitCount: viewModel.boardState.ownedPitCount(for: .top),
                                    roundsWon: viewModel.topRoundsWon,
                                    isCurrentTurn: !viewModel.boardState.isGameOver && viewModel.boardState.currentTurn == .top,
                                    isThinking: viewModel.isAIThinking,
                                    receivePulseToken: viewModel.topBasketPulseToken,
                                    isRotatedForFaceToFace: !viewModel.mode.isVsAI && settings.faceToFaceRotation,
                                    onEditName: viewModel.mode.isVsAI ? nil : {
                                        beginRename(for: .top)
                                    }
                                )

                                BoardView(viewModel: viewModel)
                                    .frame(height: boardHeight)

                                PlayerBasketView(
                                    player: .bottom,
                                    name: viewModel.playerName(for: .bottom),
                                    capturedQuan: viewModel.boardState.bottomCapturedQuan,
                                    capturedDan: viewModel.boardState.bottomCapturedDan,
                                    debtOwed: viewModel.boardState.bottomDebtToTop,
                                    netScore: viewModel.score(for: .bottom),
                                    ownedPitCount: viewModel.boardState.ownedPitCount(for: .bottom),
                                    roundsWon: viewModel.bottomRoundsWon,
                                    isCurrentTurn: !viewModel.boardState.isGameOver && viewModel.boardState.currentTurn == .bottom,
                                    isThinking: false,
                                    receivePulseToken: viewModel.bottomBasketPulseToken,
                                    isRotatedForFaceToFace: false,
                                    onEditName: {
                                        beginRename(for: .bottom)
                                    }
                                )
                            }
                            .frame(maxWidth: maxBoardWidth)
                            .frame(maxWidth: .infinity)

                            Spacer(minLength: isCompactHeight ? 2 : 12)
                        }
                    }
                }
                .padding(.top, isCompactHeight ? 6 : 12)
                .padding(.bottom, isCompactHeight ? 6 : 14)
                .frame(width: geo.size.width, height: geo.size.height)
            }

            // 2. Lớp hoạt ảnh bốc, thả từng viên, gom ăn về giỏ & chữ nổi dân gian (tách biệt hoàn toàn khỏi BoardView!)
            AnimationOverlayView(viewModel: viewModel, fx: viewModel.fx)
        }
        // Ảnh nền đặt trong .background để giữ đúng kích thước khung thật của iPad & iPhone
        .background {
            ZStack {
                Image("bg_courtyard")
                    .resizable()
                    .scaledToFill()
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.28),
                        Color.clear,
                        Color.black.opacity(0.26)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        }
        // Lớp phủ top-level tách biệt hoàn toàn với cây bàn cờ -> luôn hiển thị mượt mà, tự động 100%!
        .overlay {
            if viewModel.showGameOverOverlay {
                GameOverOverlayView(viewModel: viewModel, onReturnHome: onExitToMenu)
                    .transition(.opacity)
            }
        }
        .overlay {
            if showExitConfirm {
                FolkConfirmDialog(
                    icon: "rectangle.portrait.and.arrow.right",
                    title: "Quay lại màn hình chính?",
                    message: "Bạn muốn quay lại màn hình chính và thoát ván hiện tại nhé? Tiến trình ván đang chơi sẽ không được lưu.",
                    cancelTitle: "Ở lại chơi tiếp",
                    confirmTitle: "Thoát ván",
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.16)) { showExitConfirm = false }
                    },
                    onConfirm: {
                        showExitConfirm = false
                        onExitToMenu()
                    }
                )
                .transition(.opacity)
            }
        }
        .overlay {
            if showRestartConfirm {
                FolkConfirmDialog(
                    icon: "arrow.counterclockwise.circle.fill",
                    title: "Chơi lại từ Ván 1?",
                    message: "Đặt lại bàn cờ, điểm số và tỷ số ruộng về 5–5 từ đầu nhé?",
                    cancelTitle: "Hủy",
                    confirmTitle: "Chơi lại",
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.16)) { showRestartConfirm = false }
                    },
                    onConfirm: {
                        showRestartConfirm = false
                        viewModel.restartGame()
                    }
                )
                .transition(.opacity)
            }
        }
        .overlay {
            if let target = renamingPlayer {
                FolkRenameDialog(
                    playerLabel: target == .bottom ? "hàng dưới" : "hàng trên",
                    nameText: $draftPlayerName,
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.16)) { renamingPlayer = nil }
                    },
                    onSave: {
                        viewModel.updatePlayerName(draftPlayerName, for: target)
                        withAnimation(.easeOut(duration: 0.16)) { renamingPlayer = nil }
                    }
                )
                .transition(.opacity)
            }
        }
        .coordinateSpace(name: GameTableCoordinate.spaceName)
        .onPreferenceChange(BoardAnchorPreferenceKey.self) { anchors in
            for (key, pt) in anchors {
                switch key {
                case .pit(let idx):
                    if let old = viewModel.pitCenters[idx],
                       abs(old.x - pt.x) < 1.0 && abs(old.y - pt.y) < 1.0 {
                        continue
                    }
                    viewModel.pitCenters[idx] = pt
                case .bottomBasket:
                    if abs(viewModel.bottomBasketCenter.x - pt.x) >= 1.0 || abs(viewModel.bottomBasketCenter.y - pt.y) >= 1.0 {
                        viewModel.bottomBasketCenter = pt
                    }
                case .topBasket:
                    if abs(viewModel.topBasketCenter.x - pt.x) >= 1.0 || abs(viewModel.topBasketCenter.y - pt.y) >= 1.0 {
                        viewModel.topBasketCenter = pt
                    }
                }
            }
        }
        .sheet(isPresented: $showRulesSheet) {
            RulesGuideView()
        }
        .sheet(isPresented: $showSettingsSheet, onDismiss: {
            viewModel.syncRulesIfAtStart()
            viewModel.refreshPlayerNames()
        }) {
            SettingsView(settings: settings, isInActiveGame: viewModel.boardState.turnCount > 0)
        }
        .statusBarHidden(true)
    }

    private func beginRename(for player: Player) {
        SoundManager.shared.play(.uiTap, volume: 0.6)
        draftPlayerName = viewModel.playerName(for: player)
        withAnimation(.easeOut(duration: 0.18)) {
            renamingPlayer = player
        }
    }

    // MARK: - Top Toolbar (Vùng chạm rộng rãi, responsive iPhone SE -> iPad Pro, nút Đi lại hoạt động mọi lúc!)

    private func topToolbar(isCompactHeight: Bool, isCompactWidth: Bool) -> some View {
        HStack(spacing: isCompactWidth ? 5 : 8) {
            // Nút về Menu chính (hiện hộp thoại in-game xác nhận thoát ván)
            Button {
                SoundManager.shared.play(.uiTap, volume: 0.65)
                HapticManager.shared.tap()
                if (viewModel.boardState.turnCount > 0 || viewModel.roundNumber > 1) && !viewModel.boardState.isGameOver {
                    withAnimation(.easeOut(duration: 0.18)) {
                        showExitConfirm = true
                    }
                } else {
                    onExitToMenu()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("Menu")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundStyle(FolkTheme.parchment)
                .padding(.horizontal, isCompactWidth ? 10 : 14)
                .frame(minHeight: 34)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))

            // Nhãn chế độ chơi & số ván
            Text(isCompactWidth ? "Ván \(viewModel.roundNumber)" : "Ván \(viewModel.roundNumber) • \(viewModel.mode.title)")
                .font(.system(size: 11.5, weight: .semibold, design: .serif))
                .foregroundStyle(FolkTheme.brightGold)
                .padding(.horizontal, 10)
                .frame(minHeight: 32)
                .background(
                    Capsule()
                        .fill(FolkTheme.darkWood.opacity(0.78))
                        .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.4), lineWidth: 0.8))
                )
                .lineLimit(1)

            Spacer(minLength: 4)

            // Dòng trạng thái lượt đi ở giữa (chỉ hiện khi màn hình đủ rộng để tránh chèn ép nút trên iPhone SE)
            if !isCompactWidth {
                Text(viewModel.statusBannerText)
                    .font(.system(size: isCompactHeight ? 11.5 : 12.5, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.48))
                            .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.32), lineWidth: 0.8))
                    )

                Spacer(minLength: 4)
            }

            // Cụm nút tiện ích góc trên phải: Nhạc nền, Tốc độ, Gợi ý, Đi lại (Undo), Chơi lại, Luật, Cài đặt
            HStack(spacing: isCompactWidth ? 5 : 7) {
                toolbarIconButton(
                    systemImage: settings.musicEnabled ? "music.note" : "speaker.slash.fill",
                    enabled: true,
                    compact: isCompactWidth
                ) {
                    settings.musicEnabled.toggle()
                    SoundManager.shared.play(.uiTap, volume: 0.55)
                    HapticManager.shared.tap()
                }
                .accessibilityLabel(settings.musicEnabled ? "Tắt nhạc nền" : "Bật nhạc nền")

                toolbarPill(text: settings.animationSpeed.badgeText, systemImage: "hare.fill", active: true) {
                    viewModel.cycleAnimationSpeed()
                }
                .accessibilityLabel("Đổi tốc độ rải quân")

                toolbarIconButton(systemImage: "lightbulb.fill", enabled: viewModel.isHumanTurn, compact: isCompactWidth) {
                    viewModel.requestHint()
                }
                .accessibilityLabel("Gợi ý nước đi")

                // Nút Đi lại hoạt động NGAY LẬP TỨC mọi lúc khi có lịch sử (kể cả đang rải nhầm hoặc máy đang nghĩ!)
                toolbarIconButton(systemImage: "arrow.uturn.backward", enabled: viewModel.canUndo, compact: isCompactWidth) {
                    viewModel.undoLastTurn()
                }
                .accessibilityLabel("Đi lại lượt trước")

                toolbarIconButton(systemImage: "arrow.counterclockwise", enabled: true, compact: isCompactWidth) {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    if (viewModel.boardState.turnCount > 0 || viewModel.roundNumber > 1) && !viewModel.boardState.isGameOver {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showRestartConfirm = true
                        }
                    } else {
                        viewModel.restartGame()
                    }
                }
                .accessibilityLabel("Chơi lại")

                toolbarIconButton(systemImage: "book.closed.fill", enabled: true, compact: isCompactWidth) {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    showRulesSheet = true
                }
                .accessibilityLabel("Luật chơi")

                toolbarIconButton(systemImage: "gearshape.fill", enabled: true, compact: isCompactWidth) {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    showSettingsSheet = true
                }
                .accessibilityLabel("Cài đặt")
            }
        }
    }

    private func toolbarPill(text: String, systemImage: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .bold))
                Text(text)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .foregroundStyle(active ? FolkTheme.brightGold : FolkTheme.parchment.opacity(0.45))
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
        }
        .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))
    }

    private func toolbarIconButton(systemImage: String, enabled: Bool, compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: compact ? 13 : 14, weight: .bold))
                .foregroundStyle(enabled ? FolkTheme.parchment : FolkTheme.parchment.opacity(0.32))
                .frame(minWidth: compact ? 34 : 38, minHeight: 34)
        }
        .disabled(!enabled)
        .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))
    }
}
