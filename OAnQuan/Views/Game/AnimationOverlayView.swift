import SwiftUI

/// Lớp phủ diễn hoạt toàn màn hình bàn chơi:
/// - Bàn tay / nắm sỏi di chuyển theo từng bước rải quân (hiển thị số viên còn lại trên tay)
/// - Đường bay vòng cung của từng viên sỏi khi rải, khi gom ăn về giỏ, hoặc khi rải lại
/// - Vòng gợn sóng khi sỏi chạm mặt gỗ
/// - Chữ thông báo nổi phong cách dân gian (Bốc tiếp!, ĂN +8!, ĂN QUAN!, ĂN KÉP x2!, Vay quân...)
struct AnimationOverlayView: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        ZStack {
            // 1. Vòng gợn sóng tại ô vừa có sỏi rơi / bị ăn
            ForEach(viewModel.activeRipples) { ripple in
                if let pt = viewModel.pitCenters[ripple.pitIndex] {
                    RippleRingView(color: ripple.color)
                        .position(pt)
                }
            }

            // 2. Các viên sỏi & quân Quan đang bay vòng cung
            ForEach(viewModel.flyingStones) { stone in
                FlyingStoneParticleView(item: stone)
            }

            // 3. Nắm tay mang sỏi di chuyển theo từng bước rải
            if let hand = viewModel.floatingHand,
               let anchor = viewModel.pitCenters[hand.pitIndex] {
                FloatingHandBadge(hand: hand)
                    .position(x: anchor.x, y: anchor.y - 34)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }

            // 4. Thông báo nổi (Ăn quân / Ăn Quan / Bốc tiếp / Rải lại)
            if let callout = viewModel.floatingCallout {
                let targetPoint: CGPoint? = callout.anchorPitIndex.flatMap { viewModel.pitCenters[$0] }
                CalloutBannerView(callout: callout)
                    .modifier(OptionalPositionModifier(point: targetPoint))
                    .transition(.scale(scale: 0.78).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }
}

private struct OptionalPositionModifier: ViewModifier {
    let point: CGPoint?

    func body(content: Content) -> some View {
        if let point {
            content.position(x: point.x, y: max(54, point.y - 44))
        } else {
            content
        }
    }
}

/// Nắm sỏi đang lơ lửng trên ô khi rải từng viên.
private struct FloatingHandBadge: View {
    let hand: FloatingHandState

    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [FolkTheme.brightGold, FolkTheme.warmGold],
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 20
                        )
                    )
                    .frame(width: 28, height: 28)
                Image(systemName: hand.isPickingUp ? "hand.raised.fill" : "hand.point.down.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FolkTheme.inkBrown)
            }

            if hand.stonesRemaining > 0 {
                Text("\(hand.stonesRemaining)")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(FolkTheme.parchment)
                    .padding(.trailing, 6)
            }
        }
        .padding(.leading, 3)
        .padding(.vertical, 3)
        .padding(.trailing, hand.stonesRemaining > 0 ? 4 : 3)
        .background(
            Capsule()
                .fill(FolkTheme.darkWood.opacity(0.92))
        )
        .overlay(
            Capsule()
                .strokeBorder(FolkTheme.brightGold, lineWidth: 1.6)
        )
        .shadow(color: Color.black.opacity(0.5), radius: 6, y: 4)
    }
}

/// Một viên sỏi / quân Quan bay theo đường cong parabol từ điểm A tới điểm B.
private struct FlyingStoneParticleView: View {
    let item: FlyingStoneItem
    @State private var progress: CGFloat = 0
    @State private var isVisible: Bool = false

    var body: some View {
        let t = progress
        let x = item.fromPoint.x + (item.toPoint.x - item.fromPoint.x) * t
        let linearY = item.fromPoint.y + (item.toPoint.y - item.fromPoint.y) * t
        let arcOffset = -4 * item.arcHeight * t * (1 - t)
        let scale = 1.0 + 0.25 * sin(t * .pi)

        Group {
            if item.isQuan {
                QuanStoneView(size: 32, isGlowing: true)
            } else {
                DanPebbleView(seed: item.colorSeed, size: 15)
            }
        }
        .scaleEffect(scale)
        .opacity(isVisible ? 1 : 0)
        .position(x: x, y: linearY + arcOffset)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + item.delay) {
                isVisible = true
                withAnimation(.easeInOut(duration: item.duration)) {
                    progress = 1.0
                }
            }
        }
    }
}

/// Vòng gợn sóng lan tỏa khi sỏi thả xuống hốc gỗ.
private struct RippleRingView: View {
    let color: Color
    @State private var expanded = false

    var body: some View {
        Circle()
            .stroke(color, lineWidth: expanded ? 0.5 : 2.8)
            .frame(width: expanded ? 66 : 16, height: expanded ? 66 : 16)
            .opacity(expanded ? 0 : 0.9)
            .onAppear {
                withAnimation(.easeOut(duration: 0.45)) {
                    expanded = true
                }
            }
    }
}

/// Nhãn thông báo nổi đậm chất lễ hội dân gian.
private struct CalloutBannerView: View {
    let callout: FloatingCallout

    var body: some View {
        VStack(spacing: 2) {
            Text(callout.title)
                .font(.system(size: isBig ? 17 : 14, weight: .black, design: .serif))
                .foregroundStyle(titleColor)
            if let subtitle = callout.subtitle {
                Text(subtitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment.opacity(0.92))
            }
        }
        .padding(.horizontal, isBig ? 18 : 13)
        .padding(.vertical, isBig ? 9 : 6)
        .background(
            Capsule()
                .fill(backgroundGradient)
        )
        .overlay(
            Capsule()
                .strokeBorder(borderColor, lineWidth: isBig ? 2.0 : 1.4)
        )
        .shadow(color: Color.black.opacity(0.55), radius: 10, y: 5)
    }

    private var isBig: Bool {
        callout.style == .quanCapture || callout.style == .refill
    }

    private var titleColor: Color {
        switch callout.style {
        case .quanCapture: return FolkTheme.brightGold
        case .capture: return Color(red: 1.0, green: 0.92, blue: 0.62)
        case .relay: return FolkTheme.parchment
        case .refill: return FolkTheme.brightGold
        case .warning: return Color(red: 1.0, green: 0.85, blue: 0.72)
        case .neutral: return FolkTheme.parchment
        }
    }

    private var backgroundGradient: LinearGradient {
        switch callout.style {
        case .quanCapture:
            return FolkTheme.lacquerButtonGradient
        case .capture:
            return LinearGradient(
                colors: [Color(red: 0.56, green: 0.14, blue: 0.10), Color(red: 0.34, green: 0.08, blue: 0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
        case .relay:
            return LinearGradient(
                colors: [FolkTheme.bambooGreen, Color(red: 0.14, green: 0.30, blue: 0.18)],
                startPoint: .top,
                endPoint: .bottom
            )
        case .refill:
            return FolkTheme.woodButtonGradient
        case .warning:
            return LinearGradient(
                colors: [Color(red: 0.45, green: 0.22, blue: 0.08), Color(red: 0.28, green: 0.12, blue: 0.04)],
                startPoint: .top,
                endPoint: .bottom
            )
        case .neutral:
            return FolkTheme.woodButtonGradient
        }
    }

    private var borderColor: Color {
        switch callout.style {
        case .quanCapture, .capture, .refill: return FolkTheme.brightGold
        default: return FolkTheme.warmGold.opacity(0.8)
        }
    }
}
