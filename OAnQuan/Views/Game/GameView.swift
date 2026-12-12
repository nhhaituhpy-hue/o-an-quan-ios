import SwiftUI

/// Màn hình bàn chơi chính ở chế độ ngang (Landscape) trên nền sân gạch tàu & chiếu cói làng quê.
struct GameView: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var viewModel: GameViewModel
    let onExitToMenu: () -> Void

    @State private var showRulesSheet = false
    @State private var showSettingsSheet = false
    @State private var showRestartConfirm = false

    init(mode: GameMode, settings: SettingsStore, onExitToMenu: @escaping () -> Void) {
        self.settings = settings
        self.onExitToMenu = onExitToMenu
        _viewModel = StateObject(wrappedValue: GameViewModel(mode: mode, settings: settings))
    }

    var body: some View {
        ZStack {
            // 1. Ảnh nền sân gạch tàu & chiếu cói truyền thống
            Image("bg_courtyard")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
                .overlay(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.28),
                            Color.clear,
                            Color.black.opacity(0.28)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.clearSelection()
                }

            // 2. Bố cục chính: Thanh công cụ + Giỏ trên + Bàn gỗ Ô Ăn Quan + Giỏ dưới
            GeometryReader { geo in
                let isCompactHeight = geo.size.height < 460
                let horizontalPad = max(14, min(40, geo.size.width * 0.035))
                let maxBoardWidth = min(geo.size.width - horizontalPad * 2, isCompactHeight ? 740 : 940)

                VStack(spacing: isCompactHeight ? 6 : 12) {
                    // Thanh công cụ trên cùng
                    topToolbar
                        .padding(.horizontal, horizontalPad)

                    // Khung giỏ trên + bàn gỗ + giỏ dưới canh giữa gọn gàng
                    VStack(spacing: isCompactHeight ? 6 : 10) {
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
                            isRotatedForFaceToFace: !viewModel.mode.isVsAI && settings.faceToFaceRotation
                        )

                        BoardView(viewModel: viewModel)
                            .frame(maxHeight: isCompactHeight ? 245 : 360)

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
                            isRotatedForFaceToFace: false
                        )
                    }
                    .frame(maxWidth: maxBoardWidth)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.top, isCompactHeight ? 4 : 10)
                .padding(.bottom, isCompactHeight ? 6 : 12)
            }

            // 3. Lớp hoạt ảnh bốc, thả từng viên, gom ăn về giỏ & chữ nổi dân gian
            AnimationOverlayView(viewModel: viewModel)

            // 4. Bảng tổng kết ván đấu
            if viewModel.showGameOverOverlay {
                GameOverOverlayView(viewModel: viewModel, onReturnHome: onExitToMenu)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .zIndex(50)
            }
        }
        .coordinateSpace(name: GameTableCoordinate.spaceName)
        .onPreferenceChange(BoardAnchorPreferenceKey.self) { anchors in
            for (key, pt) in anchors {
                switch key {
                case .pit(let idx):
                    viewModel.pitCenters[idx] = pt
                case .bottomBasket:
                    viewModel.bottomBasketCenter = pt
                case .topBasket:
                    viewModel.topBasketCenter = pt
                }
            }
        }
        .sheet(isPresented: $showRulesSheet) {
            RulesGuideView()
        }
        .sheet(isPresented: $showSettingsSheet, onDismiss: {
            viewModel.syncRulesIfAtStart()
        }) {
            SettingsView(settings: settings, isInActiveGame: viewModel.boardState.turnCount > 0)
        }
        .alert("Chơi lại ván mới?", isPresented: $showRestartConfirm) {
            Button("Hủy", role: .cancel) {}
            Button("Chơi lại", role: .destructive) {
                viewModel.restartGame()
            }
        } message: {
            Text("Tiến trình ván đấu hiện tại sẽ được đặt lại từ đầu.")
        }
        .statusBarHidden(true)
    }

    // MARK: - Top Toolbar

    private var topToolbar: some View {
        HStack(spacing: 8) {
            // Nút về Menu chính
            Button {
                SoundManager.shared.play(.uiTap, volume: 0.65)
                HapticManager.shared.tap()
                onExitToMenu()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("Menu")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(FolkTheme.parchment)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))

            // Nhãn chế độ chơi & số ván
            Text("Ván \(viewModel.roundNumber) • \(viewModel.mode.title)")
                .font(.system(size: 11, weight: .semibold, design: .serif))
                .foregroundStyle(FolkTheme.brightGold)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(FolkTheme.darkWood.opacity(0.75))
                        .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.35), lineWidth: 0.8))
                )
                .lineLimit(1)

            Spacer(minLength: 6)

            // Dòng trạng thái lượt đi ở giữa
            Text(viewModel.statusBannerText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(FolkTheme.parchment)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.45))
                        .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.3), lineWidth: 0.8))
                )

            Spacer(minLength: 6)

            // Cụm nút tiện ích: Tốc độ, Gợi ý, Đi lại, Chơi lại, Luật, Cài đặt
            HStack(spacing: 6) {
                toolbarPill(text: settings.animationSpeed.badgeText, systemImage: "hare.fill", active: true) {
                    viewModel.cycleAnimationSpeed()
                }
                .accessibilityLabel("Đổi tốc độ rải quân")

                toolbarIconButton(systemImage: "lightbulb.fill", enabled: viewModel.isHumanTurn) {
                    viewModel.requestHint()
                }
                .accessibilityLabel("Gợi ý nước đi")

                toolbarIconButton(systemImage: "arrow.uturn.backward", enabled: viewModel.canUndo && !viewModel.isAnimating) {
                    viewModel.undoLastTurn()
                }
                .accessibilityLabel("Đi lại")

                toolbarIconButton(systemImage: "arrow.counterclockwise", enabled: true) {
                    if viewModel.boardState.turnCount > 0 && !viewModel.boardState.isGameOver {
                        showRestartConfirm = true
                    } else {
                        viewModel.restartGame()
                    }
                }
                .accessibilityLabel("Chơi lại")

                toolbarIconButton(systemImage: "book.closed.fill", enabled: true) {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    showRulesSheet = true
                }
                .accessibilityLabel("Luật chơi")

                toolbarIconButton(systemImage: "gearshape.fill", enabled: true) {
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
                    .font(.system(size: 11, weight: .bold))
                Text(text)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .foregroundStyle(active ? FolkTheme.brightGold : FolkTheme.parchment.opacity(0.45))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
        }
        .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))
    }

    private func toolbarIconButton(systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? FolkTheme.parchment : FolkTheme.parchment.opacity(0.35))
                .frame(width: 30, height: 28)
        }
        .disabled(!enabled)
        .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))
    }
}
