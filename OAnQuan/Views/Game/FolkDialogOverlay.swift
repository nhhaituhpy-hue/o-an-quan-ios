import SwiftUI

/// Hộp thoại xác nhận in-game phong cách giấy sắc phong & gỗ sơn mài (thay thế hoàn toàn alert hệ thống iOS).
struct FolkConfirmDialog: View {
    let icon: String
    let title: String
    let message: String
    let cancelTitle: String
    let confirmTitle: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    SoundManager.shared.play(.uiTap, volume: 0.5)
                    onCancel()
                }

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(FolkTheme.lacquerRed)
                    Text(title)
                        .font(.system(size: 20, weight: .black, design: .serif))
                        .foregroundStyle(FolkTheme.lacquerRed)
                        .multilineTextAlignment(.center)
                }

                Text(message)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FolkTheme.inkBrown)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)

                HStack(spacing: 12) {
                    Button {
                        SoundManager.shared.play(.uiTap, volume: 0.6)
                        HapticManager.shared.tap()
                        onCancel()
                    } label: {
                        Text(cancelTitle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FolkTheme.parchment)
                            .frame(minWidth: 130)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                    Button {
                        SoundManager.shared.play(.uiTap, volume: 0.72)
                        HapticManager.shared.tap()
                        onConfirm()
                    } label: {
                        Text(confirmTitle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FolkTheme.brightGold)
                            .frame(minWidth: 130)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 22)
            .frame(maxWidth: 450)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(FolkTheme.parchmentGradient)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 3)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(FolkTheme.lacquerRed.opacity(0.32), lineWidth: 1.2)
                            .padding(6)
                    )
                    .shadow(color: Color.black.opacity(0.6), radius: 22, y: 10)
            )
            .padding(.horizontal, 24)
        }
    }
}

/// Hộp thoại đổi tên người chơi ngay trong trận (phong cách in-game dân gian).
struct FolkRenameDialog: View {
    let playerLabel: String
    @Binding var nameText: String
    let onCancel: () -> Void
    let onSave: () -> Void

    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    onCancel()
                }

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "pencil.circle.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(FolkTheme.lacquerRed)
                    Text("Đổi Tên Người Chơi")
                        .font(.system(size: 20, weight: .black, design: .serif))
                        .foregroundStyle(FolkTheme.lacquerRed)
                }

                Text("Nhập tên hiển thị mới cho \(playerLabel):")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(FolkTheme.subtleInk)

                TextField("Nhập tên mới...", text: $nameText)
                    .focused($isFieldFocused)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(FolkTheme.inkBrown)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.85))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(FolkTheme.warmGold, lineWidth: 1.5)
                            )
                    )
                    .submitLabel(.done)
                    .onSubmit {
                        onSave()
                    }

                HStack(spacing: 12) {
                    Button {
                        SoundManager.shared.play(.uiTap, volume: 0.6)
                        onCancel()
                    } label: {
                        Text("Hủy")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FolkTheme.parchment)
                            .frame(minWidth: 110)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                    Button {
                        SoundManager.shared.play(.uiTap, volume: 0.72)
                        HapticManager.shared.tap()
                        onSave()
                    } label: {
                        Text("Lưu tên")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FolkTheme.brightGold)
                            .frame(minWidth: 130)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 22)
            .frame(maxWidth: 430)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(FolkTheme.parchmentGradient)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 3)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(FolkTheme.lacquerRed.opacity(0.32), lineWidth: 1.2)
                            .padding(6)
                    )
                    .shadow(color: Color.black.opacity(0.6), radius: 22, y: 10)
            )
            .padding(.horizontal, 24)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isFieldFocused = true
                }
            }
        }
    }
}
