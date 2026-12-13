import SwiftUI

/// Màn hình Cài đặt âm thanh, rung haptic, tốc độ rải quân, chế độ 2 người và tùy chỉnh biến thể luật Ô Ăn Quan.
struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    let isInActiveGame: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Âm thanh, Nhạc nền & Lồng tiếng") {
                    Toggle("Nhạc nền dân gian (Đàn tranh & Sáo trúc)", isOn: $settings.musicEnabled)
                    if settings.musicEnabled {
                        Picker("Âm lượng nhạc nền", selection: $settings.musicVolume) {
                            ForEach(MusicVolumeLevel.allCases) { level in
                                Text(level.displayName).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    Toggle("Hiệu ứng âm thanh sỏi & chiêng", isOn: $settings.soundEnabled)
                    Toggle("Lồng tiếng Việt (Giọng nữ miền Nam)", isOn: $settings.voiceEnabled)
                    if settings.voiceEnabled {
                        Button {
                            SoundManager.shared.playVoice(.quanCapture)
                        } label: {
                            Label("Nghe thử giọng lồng tiếng", systemImage: "waveform.circle.fill")
                        }
                    }
                }

                Section("Trải nghiệm & Hoạt ảnh") {
                    Toggle("Phản hồi rung (Haptics)", isOn: $settings.hapticsEnabled)
                    Toggle("Hiển thị đường rải dự kiến khi vuốt", isOn: $settings.showMovePreview)

                    Picker("Tốc độ rải quân", selection: $settings.animationSpeed) {
                        ForEach(AnimationSpeed.allCases) { speed in
                            Text("\(speed.displayName) (\(speed.badgeText))").tag(speed)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Tên người chơi") {
                    HStack {
                        Text("Tên bạn (Đấu máy)")
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Bạn", text: $settings.soloPlayerName)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("Người chơi 1 (2P)")
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Người chơi 1", text: $settings.player1Name)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("Người chơi 2 (2P)")
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Người chơi 2", text: $settings.player2Name)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section("Chế độ 2 Người") {
                    Toggle("Xoay giỏ Người chơi 2 (ngồi đối diện)", isOn: $settings.faceToFaceRotation)
                }

                Section {
                    Picker("Giá trị 1 quân Quan", selection: $settings.rules.quanValue) {
                        Text("10 điểm (Chuẩn phổ biến)").tag(10)
                        Text("5 điểm (Đơn giản)").tag(5)
                    }

                    Toggle("Cấm ăn Quan non", isOn: $settings.rules.forbidEarlyQuanCapture)

                    if settings.rules.forbidEarlyQuanCapture {
                        Stepper(
                            "Cần tối thiểu \(settings.rules.minDanToCaptureQuan) dân trong ô Quan",
                            value: $settings.rules.minDanToCaptureQuan,
                            in: 1...8
                        )
                    }

                    Toggle("Cả 2 ô Quan trống sạch (hết cả Quan & dân lẻ) mới hết ván", isOn: $settings.rules.endWhenBothQuansEmpty)
                } header: {
                    Text("Tùy chỉnh Luật Chơi")
                } footer: {
                    if isInActiveGame {
                        Text("Thay đổi luật chơi sẽ áp dụng từ ván mới tiếp theo.")
                    } else {
                        Text("Chuẩn truyền thống (Mặc định bật): Chỉ kết thúc ván khi cả 2 ô Quan đều trống sạch, sau đó ruộng nhà ai nhà nấy thu về, không còn dân lẻ trong ô Quan.")
                    }
                }

                Section("Thông tin & Quyền riêng tư") {
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text(appVersionString)
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("100% Ngoại tuyến & Bảo mật")
                            .font(.subheadline.weight(.semibold))
                        Text("Ô Ăn Quan không thu thập bất kỳ dữ liệu cá nhân nào, không quảng cáo và không theo dõi người dùng. Mọi cài đặt chỉ lưu cục bộ trên thiết bị của bạn.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }

                Section {
                    Button("Khôi phục cài đặt mặc định", role: .destructive) {
                        settings.resetDefaults()
                    }
                }
            }
            .tint(FolkTheme.lacquerRed)
            .navigationTitle("Cài Đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") {
                        SoundManager.shared.play(.uiTap, volume: 0.6)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
