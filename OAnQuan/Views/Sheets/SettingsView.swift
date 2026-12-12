import SwiftUI

/// Màn hình Cài đặt âm thanh, rung haptic, tốc độ rải quân, chế độ 2 người và tùy chỉnh biến thể luật Ô Ăn Quan.
struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    let isInActiveGame: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Trải nghiệm & Hoạt ảnh") {
                    Toggle("Âm thanh sỏi & đàn tranh", isOn: $settings.soundEnabled)
                    Toggle("Phản hồi rung (Haptics)", isOn: $settings.hapticsEnabled)
                    Toggle("Hiển thị đường rải dự kiến khi vuốt", isOn: $settings.showMovePreview)

                    Picker("Tốc độ rải quân", selection: $settings.animationSpeed) {
                        ForEach(AnimationSpeed.allCases) { speed in
                            Text("\(speed.displayName) (\(speed.badgeText))").tag(speed)
                        }
                    }
                    .pickerStyle(.segmented)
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

                    Toggle("Đợi 2 ô Quan trống sạch cả quân dân mới hết ván", isOn: $settings.rules.endWhenBothQuansEmpty)
                } header: {
                    Text("Tùy chỉnh Luật Chơi")
                } footer: {
                    if isInActiveGame {
                        Text("Thay đổi luật chơi sẽ áp dụng từ ván mới tiếp theo.")
                    } else {
                        Text("Mặc định (Tắt): Hết 2 quân Quan lớn là kết thúc ván ngay và ruộng nhà ai nhà nấy thu về. Bật lên nếu muốn chơi đến khi cả quân dân lẻ trong 2 ô Quan cũng trống sạch.")
                    }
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
}
