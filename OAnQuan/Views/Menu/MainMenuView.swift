import SwiftUI

/// Màn hình chính trên nền sân đình làng quê Việt Nam ấm áp,
/// hỗ trợ chọn chế độ Đấu Máy (3 độ khó) hoặc Chơi 2 Người (kèm đặt tên 2 người chơi).
struct MainMenuView: View {
    @ObservedObject var settings: SettingsStore
    let onStartGame: (GameMode) -> Void

    private enum ActivePanel {
        case main
        case aiDifficulty
        case twoPlayersSetup
    }

    @State private var showRules = false
    @State private var showSettings = false
    @State private var activePanel: ActivePanel = .main

    var body: some View {
        GeometryReader { geo in
            let isCompactHeight = geo.size.height < 460

            HStack(spacing: 24) {
                // Cột trái: Biển hiệu gỗ thư pháp "Ô ĂN QUAN" + họa tiết quân Quan & sỏi cuội
                VStack(alignment: .leading, spacing: isCompactHeight ? 10 : 16) {
                    Spacer()

                    HStack(spacing: 8) {
                        Text("TRÒ CHƠI DÂN GIAN VIỆT NAM")
                            .font(.system(size: isCompactHeight ? 11 : 12, weight: .bold, design: .serif))
                            .tracking(2.0)
                            .foregroundStyle(FolkTheme.brightGold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(FolkTheme.darkWood.opacity(0.82))
                                    .overlay(Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.7), lineWidth: 1))
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ô Ăn Quan")
                            .font(.system(size: isCompactHeight ? 46 : 60, weight: .black, design: .serif))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [FolkTheme.brightGold, FolkTheme.parchment, FolkTheme.warmGold],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .shadow(color: FolkTheme.darkWood.opacity(0.9), radius: 2, x: 0, y: 3)
                            .shadow(color: Color.black.opacity(0.65), radius: 14, x: 0, y: 8)

                        Text("Bốc quân rải sỏi • Ăn Quan bán ruộng • Gìn giữ ký ức sân đình")
                            .font(.system(size: isCompactHeight ? 13 : 15, weight: .medium, design: .serif))
                            .foregroundStyle(FolkTheme.parchment.opacity(0.92))
                            .shadow(color: Color.black.opacity(0.75), radius: 6, y: 2)
                    }

                    // Biểu trưng minh họa nhỏ quân Quan và cụm sỏi cuội
                    HStack(spacing: 10) {
                        QuanStoneView(size: isCompactHeight ? 28 : 34, isGlowing: true)
                        HStack(spacing: -4) {
                            DanPebbleView(seed: 1, size: 15)
                            DanPebbleView(seed: 2, size: 16)
                            DanPebbleView(seed: 3, size: 14)
                            DanPebbleView(seed: 4, size: 15)
                            DanPebbleView(seed: 5, size: 13)
                        }
                        Text("Luật hiện tại: Quan = \(settings.rules.quanValue) điểm")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FolkTheme.parchment.opacity(0.85))
                            .padding(.leading, 4)
                    }
                    .padding(.top, 4)

                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Cột phải: Bảng chọn chế độ chơi (có ScrollView tự cuộn khi bàn phím hiện trên iPhone ngang)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: isCompactHeight ? 10 : 14) {
                        switch activePanel {
                        case .main:
                            mainButtonsPanel(isCompact: isCompactHeight)
                                .transition(.opacity)
                        case .aiDifficulty:
                            difficultyPanel(isCompact: isCompactHeight)
                                .transition(.opacity)
                        case .twoPlayersSetup:
                            twoPlayersSetupPanel(isCompact: isCompactHeight)
                                .transition(.opacity)
                        }
                    }
                    .padding(isCompactHeight ? 14 : 20)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(FolkTheme.darkWood.opacity(0.86))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 2)
                            )
                            .shadow(color: Color.black.opacity(0.55), radius: 20, y: 10)
                    )
                    .frame(minHeight: max(0, geo.size.height - (isCompactHeight ? 32 : 56)), alignment: .center)
                }
                .frame(width: min(350, geo.size.width * 0.44))
            }
            .padding(.horizontal, max(24, geo.size.width * 0.055))
            .padding(.vertical, isCompactHeight ? 16 : 28)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        // Đặt ảnh nền trong .background để scaledToFill() KHÔNG BAO GIỜ kéo giãn khung layout trên iPad!
        .background {
            ZStack {
                Image("bg_menu")
                    .resizable()
                    .scaledToFill()
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.30),
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.56)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showRules) {
            RulesGuideView()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(settings: settings, isInActiveGame: false)
        }
        .statusBarHidden(true)
    }

    // MARK: - Panels

    private func mainButtonsPanel(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? 9 : 12) {
            Button {
                SoundManager.shared.play(.uiTap, volume: 0.7)
                HapticManager.shared.tap()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    activePanel = .aiDifficulty
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "cpu.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Chơi với Máy")
                            .font(.system(size: isCompact ? 15 : 17, weight: .bold, design: .serif))
                            .foregroundStyle(FolkTheme.brightGold)
                        Text("3 cấp độ • Hiện tại: \(settings.selectedDifficulty.title)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FolkTheme.parchment.opacity(0.85))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold.opacity(0.8))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, isCompact ? 11 : 14)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))

            Button {
                SoundManager.shared.play(.uiTap, volume: 0.7)
                HapticManager.shared.tap()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    activePanel = .twoPlayersSetup
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(FolkTheme.warmGold)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Chơi 2 Người")
                            .font(.system(size: isCompact ? 15 : 17, weight: .bold, design: .serif))
                            .foregroundStyle(FolkTheme.parchment)
                        Text("Đặt tên 2 người chơi • Cùng máy")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FolkTheme.parchment.opacity(0.75))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FolkTheme.warmGold.opacity(0.75))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, isCompact ? 11 : 14)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

            HStack(spacing: 8) {
                Button {
                    SoundManager.shared.play(.uiTap, volume: 0.65)
                    showRules = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "book.closed.fill")
                        Text("Luật chơi")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FolkTheme.parchment)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 9 : 11)
                }
                .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                Button {
                    SoundManager.shared.play(.uiTap, volume: 0.65)
                    showSettings = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "gearshape.fill")
                        Text("Cài đặt")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FolkTheme.parchment)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 9 : 11)
                }
                .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                Button {
                    settings.musicEnabled.toggle()
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    HapticManager.shared.tap()
                } label: {
                    Image(systemName: settings.musicEnabled ? "music.note" : "speaker.slash.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(settings.musicEnabled ? FolkTheme.brightGold : FolkTheme.parchment.opacity(0.5))
                        .frame(width: 42)
                        .padding(.vertical, isCompact ? 9 : 11)
                }
                .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))
                .accessibilityLabel(settings.musicEnabled ? "Tắt nhạc nền" : "Bật nhạc nền")
            }
        }
    }

    private func difficultyPanel(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? 7 : 10) {
            HStack {
                Button {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        activePanel = .main
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Quay lại")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FolkTheme.warmGold)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("Chọn trình độ Máy")
                    .font(.system(size: 13, weight: .bold, design: .serif))
                    .foregroundStyle(FolkTheme.parchment)
            }
            .padding(.bottom, 2)

            ForEach(AIDifficulty.allCases) { level in
                let isSelected = settings.selectedDifficulty == level
                Button {
                    SoundManager.shared.play(.uiTap, volume: 0.72)
                    HapticManager.shared.tap()
                    settings.selectedDifficulty = level
                    onStartGame(.vsAI(level))
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: level.iconName)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(isSelected ? FolkTheme.brightGold : FolkTheme.warmGold)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(level.title)
                                .font(.system(size: isCompact ? 14 : 15, weight: .bold, design: .serif))
                                .foregroundStyle(isSelected ? FolkTheme.brightGold : FolkTheme.parchment)
                            Text(level.subtitle)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(FolkTheme.parchment.opacity(0.75))
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(FolkTheme.brightGold)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, isCompact ? 8 : 11)
                }
                .buttonStyle(FolkActionButtonStyle(variant: isSelected ? .primaryRed : .secondaryWood))
            }
        }
    }

    private func twoPlayersSetupPanel(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? 8 : 11) {
            HStack {
                Button {
                    SoundManager.shared.play(.uiTap, volume: 0.6)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        activePanel = .main
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Quay lại")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FolkTheme.warmGold)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("Thiết lập 2 Người chơi")
                    .font(.system(size: 13, weight: .bold, design: .serif))
                    .foregroundStyle(FolkTheme.parchment)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Người chơi 1 (Hàng dưới)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FolkTheme.brightGold)
                TextField("Nhập tên Người chơi 1", text: $settings.player1Name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment)
                    .padding(.horizontal, 12)
                    .padding(.vertical, isCompact ? 7 : 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.black.opacity(0.35))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(FolkTheme.warmGold.opacity(0.55), lineWidth: 1)
                            )
                    )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Người chơi 2 (Hàng trên)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FolkTheme.brightGold)
                TextField("Nhập tên Người chơi 2", text: $settings.player2Name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment)
                    .padding(.horizontal, 12)
                    .padding(.vertical, isCompact ? 7 : 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.black.opacity(0.35))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(FolkTheme.warmGold.opacity(0.55), lineWidth: 1)
                            )
                    )
            }

            Toggle(isOn: $settings.faceToFaceRotation) {
                Text("Xoay bảng Người chơi 2 (ngồi đối diện)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(FolkTheme.parchment.opacity(0.9))
            }
            .tint(FolkTheme.lacquerRed)

            Button {
                SoundManager.shared.play(.uiTap, volume: 0.75)
                HapticManager.shared.tap()
                onStartGame(.twoPlayers)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                    Text("Bắt đầu ván đấu!")
                }
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundStyle(FolkTheme.brightGold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 10 : 12)
            }
            .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
        }
    }
}
