import SwiftUI

/// Bảng màu, chất liệu và phong cách dân gian mộc mạc Việt Nam (gỗ mít/gụ, chiếu cói, gạch tàu, sơn mài đỏ son & ánh vàng đồng).
enum FolkTheme {
    // MARK: - Core Palette
    static let darkWood = Color(red: 0.22, green: 0.12, blue: 0.06)
    static let warmWood = Color(red: 0.38, green: 0.21, blue: 0.10)
    static let pitInteriorDark = Color(red: 0.16, green: 0.08, blue: 0.04)
    static let pitInteriorWarm = Color(red: 0.28, green: 0.15, blue: 0.07)

    static let lacquerRed = Color(red: 0.64, green: 0.14, blue: 0.11)
    static let emberRed = Color(red: 0.80, green: 0.22, blue: 0.15)
    static let warmGold = Color(red: 0.88, green: 0.67, blue: 0.26)
    static let brightGold = Color(red: 0.98, green: 0.83, blue: 0.42)
    static let bambooGreen = Color(red: 0.23, green: 0.45, blue: 0.27)
    static let jadeGreen = Color(red: 0.20, green: 0.56, blue: 0.38)

    static let parchment = Color(red: 0.96, green: 0.91, blue: 0.81)
    static let parchmentDark = Color(red: 0.88, green: 0.80, blue: 0.66)
    static let inkBrown = Color(red: 0.20, green: 0.11, blue: 0.06)
    static let subtleInk = Color(red: 0.42, green: 0.29, blue: 0.19)

    // MARK: - Gradients
    static let goldBorderGradient = LinearGradient(
        colors: [brightGold, warmGold, Color(red: 0.65, green: 0.44, blue: 0.14)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let lacquerButtonGradient = LinearGradient(
        colors: [Color(red: 0.74, green: 0.18, blue: 0.13), Color(red: 0.48, green: 0.09, blue: 0.07)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let woodButtonGradient = LinearGradient(
        colors: [Color(red: 0.44, green: 0.25, blue: 0.12), Color(red: 0.25, green: 0.13, blue: 0.06)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let parchmentGradient = LinearGradient(
        colors: [Color(red: 0.98, green: 0.94, blue: 0.85), Color(red: 0.91, green: 0.83, blue: 0.69)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Nút bấm phong cách gỗ sơn mài viền vàng đồng.
struct FolkActionButtonStyle: ButtonStyle {
    enum Variant {
        case primaryRed
        case secondaryWood
        case subtlePill
    }

    let variant: Variant

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(backgroundView)
            .overlay(borderOverlay)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.78 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .shadow(color: Color.black.opacity(variant == .subtlePill ? 0.25 : 0.35), radius: variant == .subtlePill ? 3 : 5, x: 0, y: 2)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    @ViewBuilder
    private var backgroundView: some View {
        switch variant {
        case .primaryRed:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FolkTheme.lacquerButtonGradient)
        case .secondaryWood:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FolkTheme.woodButtonGradient)
        case .subtlePill:
            Capsule()
                .fill(FolkTheme.darkWood.opacity(0.82))
        }
    }

    @ViewBuilder
    private var borderOverlay: some View {
        switch variant {
        case .primaryRed:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 1.8)
        case .secondaryWood:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(FolkTheme.warmGold.opacity(0.65), lineWidth: 1.4)
        case .subtlePill:
            Capsule()
                .strokeBorder(FolkTheme.warmGold.opacity(0.55), lineWidth: 1.2)
        }
    }
}
