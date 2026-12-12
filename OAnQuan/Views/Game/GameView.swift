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
            // 1. Vùng chạm nền trong suốt để bỏ chọn ô khi chạm ra ngoài bàn cờ
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.clearSelection()
                }

            // 2. Bố cục chính đo chuẩn theo kích thước màn hình thật (không bị ảnh nền .scaledToFill() làm tràn lề trên iPad!)
            GeometryReader { geo in
                let isCompactHeight = geo.size.height < 460
                let horizontalPad = max(16, min(28, geo.size.width * 0.026))
                // Căn chỉnh bàn gỗ rộng hài hòa và nằm cân chính giữa tấm chiếu cói
                let maxBoardWidth = min(geo.size.width - horizontalPad * 2, isCompactHeight ? 740 : min(geo.size.width * 0.84, 980))
                let boardHeight = isCompactHeight
                    ? min(240, geo.size.height * 0.56)
                    : min(440, geo.size.height * 0.54)

                VStack(spacing: isCompactHeight ? 5 : 8) {
                    // Thanh công cụ trên cùng — gọn gàng bên trong lề an toàn
                    topToolbar(isCompact: isCompactHeight)
                        .padding(.horizontal, horizontalPad)

                    // Dải thông tin Bán / Cầm ruộng cố định (hiển thị ngay từ Ván 2 hoặc khi có ô đổi chủ / nợ)
                    if let ledgerText = viewModel.persistentLandLedgerText {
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
                .padding(.top, isCompactHeight ? 6 : 12)
                .padding(.bottom, isCompactHeight ? 6 : 14)
                .frame(width: geo.size.width, height: geo.size.height)
            }

            // 3. Lớp hoạt ảnh bốc, thả từng viên, gom ăn về giỏ & chữ nổi dân gian
            AnimationOverlayView(viewModel: viewModel)

            // 4. Bảng tổng kết ván đấu / Quyết toán Bán ruộng
            if viewModel.showGameOverOverlay {
                GameOverOverlayView(viewModel: viewModel, onReturnHome: onExitToMenu)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .zIndex(50)
            }
        }
        // Ảnh nền đặt trong .background để giữ đúng kích thước khung thật của iPad & iPhone, không làm lẹm nút 2 bên!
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
            viewModel.refreshPlayerNames()
        }) {
            SettingsView(settings: settings, isInActiveGame: viewModel.boardState.turnCount > 0)
        }
        .alert("Thoát về Màn hình chính?", isPresented: $showExitConfirm) {
            Button("Tiếp tục chơi", role: .cancel) {}
            Button("Thoát ra Menu", role: .destructive) {
                onExitToMenu()
            }
        } message: {
            Text("Ván đấu đang chơi sẽ kết thúc và không được lưu lại. Bạn có chắc muốn thoát ra Menu không?")
        }
        .alert("Chơi lại từ đầu?", isPresented: $showRestartConfirm) {
            Button("Hủy", role: .cancel) {}
            Button("Chơi lại", role: .destructive) {
                viewModel.restartGame()
            }
        } message: {
            Text("Toàn bộ tiến trình ván đấu và tỷ số ruộng hiện tại sẽ được đặt lại 5–5 từ Ván 1.")
        }
        .alert("Đổi tên người chơi", isPresented: Binding(
            get: { renamingPlayer != nil },
            set: { if !$0 { renamingPlayer = nil } }
        )) {
            TextField("Nhập tên mới", text: $draftPlayerName)
            Button("Hủy", role: .cancel) {
                renamingPlayer = nil
            }
            Button("Lưu tên") {
                if let target = renamingPlayer {
                    viewModel.updatePlayerName(draftPlayerName, for: target)
                }
                renamingPlayer = nil
            }
        } message: {
            if let target = renamingPlayer {
                Text("Nhập tên hiển thị cho \(target == .bottom ? "hàng dưới" : "hàng trên"):")
            }
        }
        .statusBarHidden(true)
    }

    private func beginRename(for player: Player) {
        SoundManager.shared.play(.uiTap, volume: 0.6)
        draftPlayerName = viewModel.playerName(for: player)
        renamingPlayer = player
    }

    // MARK: - Top Toolbar

    private func topToolbar(isCompact: Bool) -> some View {
        HStack(spacing: 8) {
            // Nút về Menu chính (có cảnh báo xác nhận nếu đang trong trận!)
            Button {
                SoundManager.shared.play(.uiTap, volume: 0.65)
                HapticManager.shared.tap()
                if (viewModel.boardState.turnCount > 0 || viewModel.roundNumber > 1) && !viewModel.boardState.isGameOver {
                    showExitConfirm = true
                } else {
                    onExitToMenu()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("Menu")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(FolkTheme.parchment)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .subtlePill))

            // Nhãn chế độ chơi & số ván
            Text("Ván \(viewModel.roundNumber) • \(viewModel.mode.title)")
                .font(.system(size: 11.5, weight: .semibold, design: .serif))
                .foregroundStyle(FolkTheme.brightGold)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(FolkTheme.darkWood.opacity(0.78))
                        .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.4), lineWidth: 0.8))
                )
                .lineLimit(1)

            Spacer(minLength: 6)

            // Dòng trạng thái lượt đi ở giữa
            Text(viewModel.statusBannerText)
                .font(.system(size: isCompact ? 11.5 : 12.5, weight: .semibold))
                .foregroundStyle(FolkTheme.parchment)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.48))
                        .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.32), lineWidth: 0.8))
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
                    if (viewModel.boardState.turnCount > 0 || viewModel.roundNumber > 1) && !viewModel.boardState.isGameOver {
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
