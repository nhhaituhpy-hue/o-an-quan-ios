import SwiftUI

/// Lớp phủ diễn hoạt toàn bàn chơi:
/// - Nắm tay bốc & thả từng viên sỏi mượt mà
/// - Viên sỏi rơi xuống hốc gỗ kèm vòng gợn sóng & tia bụi vàng
/// - Hiệu ứng gom ăn sỏi (vòng sáng quét + dòng sỏi bay thu về giỏ + điểm "+N" bật lên tại giỏ)
/// - Hiệu ứng Ăn Quan hoành tráng (pháo sáng hoa sen vàng 16 tia + quân Quan phóng lớn bay về giỏ)
/// - Dải ruy-băng nhắc lượt chơi mới rõ ràng
struct AnimationOverlayView: View {
    let viewModel: GameViewModel
    @ObservedObject var fx: BoardFXState

    var body: some View {
        ZStack {
            // 1. Vòng gợn sóng + tia bụi gỗ khi sỏi chạm xuống ô
            ForEach(fx.activeRipples) { ripple in
                if let pt = viewModel.pitCenters[ripple.pitIndex] {
                    RippleRingView(color: ripple.color, withSparks: ripple.withSparks)
                        .position(pt)
                }
            }

            // 2. Hiệu ứng quét gom ăn / pháo hoa vàng Ăn Quan tại ô bị ăn
            ForEach(fx.activeCaptureBursts) { burst in
                if let pt = viewModel.pitCenters[burst.pitIndex] {
                    if burst.isQuan {
                        QuanCaptureBurstView()
                            .position(pt)
                    } else {
                        CaptureSweepAuraView()
                            .position(pt)
                    }
                }
            }

            // 3. Các viên sỏi & quân Quan đang bay (rơi xuống ô / gom ăn về giỏ / rải lại)
            ForEach(fx.flyingStones) { stone in
                FlyingStoneParticleView(item: stone)
            }

            // 4. Bàn tay minh họa chuyên nghiệp đang bốc và thả từng viên sỏi vào mỗi ô
            if let hand = fx.floatingHand,
               let anchor = viewModel.pitCenters[hand.pitIndex] {
                let yOffset: CGFloat = hand.player == .bottom ? -18 : 18
                ArtisanSowingHandView(hand: hand)
                    .position(x: anchor.x + (hand.player == .bottom ? 12 : -12), y: anchor.y + yOffset)
                    .transition(.opacity)
            }

            // 5. Điểm bay lên ngay tại giỏ người chơi khi sỏi thu về giỏ
            ForEach(fx.basketGainPopups) { popup in
                let anchor = popup.player == .bottom ? viewModel.bottomBasketCenter : viewModel.topBasketCenter
                if anchor != .zero {
                    BasketGainPopupView(popup: popup)
                        .position(x: anchor.x, y: anchor.y)
                }
            }

            // 6. Chữ thông báo nổi (Bốc tiếp!, ĂN SỎI!, ĂN QUAN!, ĂN KÉP!, Rải lại...)
            if let callout = fx.floatingCallout {
                let targetPoint: CGPoint? = callout.anchorPitIndex.flatMap { viewModel.pitCenters[$0] }
                CalloutBannerView(callout: callout)
                    .modifier(OptionalPositionModifier(point: targetPoint))
                    .transition(.opacity)
            }

            // 7. Nhắc nhở chuyển lượt (khi không có callout lớn đang che)
            if let turn = fx.turnAnnouncement, fx.floatingCallout == nil {
                TurnAnnouncementRibbon(announcement: turn)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct OptionalPositionModifier: ViewModifier {
    let point: CGPoint?

    func body(content: Content) -> some View {
        if let point {
            content.position(x: point.x, y: max(58, point.y - 48))
        } else {
            content
        }
    }
}

/// Biểu tượng bàn tay minh họa thủ công (thuần vector 60fps, không blur/shadow nặng):
/// - Khi bốc (`isPickingUp`): bàn tay khum mở rộng gom cụm sỏi thật vào lòng bàn tay.
/// - Khi rải (`!isPickingUp`): ngón cái và ngón trỏ chụm nhẹ thả từng viên sỏi xuống ô,
///   nhịp cổ tay gật khẽ theo từng viên thả, kèm các viên sỏi còn lại nằm gọn trong lòng bàn tay!
private struct ArtisanSowingHandView: View {
    let hand: FloatingHandState
    @State private var pinchDip: Bool = false

    private let skinLight = Color(red: 0.98, green: 0.84, blue: 0.72)
    private let skinMid = Color(red: 0.91, green: 0.71, blue: 0.56)
    private let skinShade = Color(red: 0.75, green: 0.53, blue: 0.39)
    private let skinOutline = Color(red: 0.45, green: 0.27, blue: 0.16).opacity(0.65)

    private var visibleHeldStones: Int {
        min(hand.stonesRemaining, 7)
    }

    var body: some View {
        ZStack {
            // Bóng đổ phẳng mềm dưới bàn tay trên mặt bàn gỗ (thuần Ellipse phẳng, 0ms GPU blur!)
            Ellipse()
                .fill(Color.black.opacity(0.30))
                .frame(width: 58, height: 34)
                .offset(x: 6, y: 20)

            // Toàn bộ cụm bàn tay (tự xoay hướng tự nhiên theo phía Người chơi 1 / Người chơi 2)
            ZStack {
                // Cổ tay áo truyền thống đỏ son viền chỉ vàng
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [FolkTheme.lacquerRed, Color(red: 0.44, green: 0.08, blue: 0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 28, height: 18)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(FolkTheme.warmGold.opacity(0.85), lineWidth: 1.2)
                    )
                    .offset(x: 12, y: 26)
                    .rotationEffect(.degrees(-14))

                // 3 ngón giữa/áp út/út khum phía sau ôm giữ cụm sỏi
                Group {
                    fingerShape(width: 10, height: 22)
                        .offset(x: 13, y: -11)
                        .rotationEffect(.degrees(hand.isPickingUp ? 16 : 6))
                    fingerShape(width: 10.5, height: 25)
                        .offset(x: 4, y: -15)
                        .rotationEffect(.degrees(hand.isPickingUp ? 6 : -4))
                    fingerShape(width: 10, height: 21)
                        .offset(x: 20, y: -5)
                        .rotationEffect(.degrees(hand.isPickingUp ? 28 : 16))
                }

                // Lòng bàn tay khum tròn ấm áp
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [skinLight, skinMid, skinShade],
                            center: UnitPoint(x: 0.42, y: 0.35),
                            startRadius: 3,
                            endRadius: 24
                        )
                    )
                    .overlay(
                        Ellipse()
                            .strokeBorder(skinOutline, lineWidth: 1.0)
                    )
                    .frame(width: 36, height: 32)
                    .offset(x: 5, y: 7)

                // Cụm sỏi thật nằm gọn trong lòng bàn tay khum (số viên giảm dần theo từng lần thả!)
                ZStack {
                    ForEach(0..<visibleHeldStones, id: \.self) { i in
                        let offsets: [CGPoint] = [
                            CGPoint(x: -5, y: -2),
                            CGPoint(x: 3, y: -3),
                            CGPoint(x: -1, y: 3),
                            CGPoint(x: 7, y: 2),
                            CGPoint(x: -8, y: 3),
                            CGPoint(x: 1, y: -7),
                            CGPoint(x: 6, y: -6)
                        ]
                        let pt = offsets[i % offsets.count]
                        DanPebbleView(seed: hand.pitIndex * 19 + i * 11 + 5, size: 9.5)
                            .offset(x: pt.x + 1, y: pt.y + 1)
                    }
                }
                .scaleEffect(hand.isPickingUp ? 1.12 : 1.0)

                // Ngón trỏ (bên trái) & ngón cái (bên dưới) chụm thả từng viên sỏi xuống ô
                fingerShape(width: 10.5, height: 25)
                    .offset(x: -6, y: hand.isPickingUp ? -14 : -10)
                    .rotationEffect(.degrees(hand.isPickingUp ? -16 : (pinchDip ? -26 : -18)))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [skinLight, skinMid, skinShade],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(skinOutline, lineWidth: 0.9)
                    )
                    .frame(width: 11, height: 22)
                    .offset(x: -11, y: hand.isPickingUp ? 6 : 2)
                    .rotationEffect(.degrees(hand.isPickingUp ? -56 : (pinchDip ? -36 : -44)))
            }
            .scaleEffect(hand.isPickingUp ? 1.08 : (pinchDip ? 0.95 : 1.0))
            .offset(y: pinchDip ? 4 : 0)
            .rotationEffect(.degrees(hand.player == .bottom ? -12 : 168))

            // Huy hiệu số viên còn trên tay nhỏ gọn, thanh lịch đặt cạnh cổ tay (không xoay ngược chữ)
            if hand.stonesRemaining > 0 {
                Text("\(hand.stonesRemaining)")
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(FolkTheme.inkBrown)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(FolkTheme.parchment)
                            .overlay(Capsule().strokeBorder(FolkTheme.warmGold, lineWidth: 1.3))
                    )
                    .offset(x: hand.player == .bottom ? 24 : -24, y: hand.player == .bottom ? 18 : -18)
            }
        }
        .onChange(of: hand.dropPulse) { _ in
            withAnimation(.easeOut(duration: 0.11)) {
                pinchDip = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeOut(duration: 0.14)) {
                    pinchDip = false
                }
            }
        }
    }

    private func fingerShape(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [skinLight, skinMid, skinShade],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Capsule()
                    .strokeBorder(skinOutline, lineWidth: 0.9)
            )
            .frame(width: width, height: height)
    }
}

/// Viên sỏi hoặc quân Quan bay thuần CoreAnimation (`.position` + `.scaleEffect` + `.opacity`),
/// chạy 100% trên GPU Render Server, 0% tải CPU Main Thread (không dùng AnimatableModifier hay blur động).
private struct FlyingStoneParticleView: View {
    let item: FlyingStoneItem
    @State private var landed: Bool = false
    @State private var isVisible: Bool = false

    var body: some View {
        ZStack {
            if item.style == .quanSweep {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [FolkTheme.brightGold.opacity(0.65), FolkTheme.emberRed.opacity(0.22), Color.clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: 32
                        )
                    )
                    .frame(width: 64, height: 64)
            } else if item.style == .captureSweep {
                Circle()
                    .fill(FolkTheme.brightGold.opacity(0.28))
                    .frame(width: 24, height: 24)
            }

            if item.isQuan {
                QuanStoneView(size: 36, isGlowing: false)
            } else {
                DanPebbleView(seed: item.colorSeed, size: item.style == .handDrop ? 16 : 15)
            }
        }
        .scaleEffect(landed ? 1.0 : (item.style == .quanSweep ? 1.42 : 1.18))
        .opacity(isVisible ? 1 : 0)
        .position(landed ? item.toPoint : item.fromPoint)
        .onAppear {
            let anim: Animation = (item.style == .handDrop)
                ? .easeIn(duration: item.duration)
                : .easeInOut(duration: item.duration)

            if item.delay <= 0.001 {
                isVisible = true
                withAnimation(anim) {
                    landed = true
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + item.delay) {
                    isVisible = true
                    withAnimation(anim) {
                        landed = true
                    }
                }
            }
        }
    }
}

/// Vòng gợn sóng + 6 tia bụi vàng siêu nhẹ thuần CoreAnimation (không dùng `.drawingGroup()` gây tạo Metal texture mỗi lần thả!).
private struct RippleRingView: View {
    let color: Color
    let withSparks: Bool
    @State private var expanded = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(color, lineWidth: 2.2)
                .frame(width: 28, height: 28)
                .scaleEffect(expanded ? 2.3 : 0.55)
                .opacity(expanded ? 0 : 0.85)

            if withSparks {
                ForEach(0..<6, id: \.self) { i in
                    let angle = Double(i) * (.pi / 3.0) + 0.25
                    Circle()
                        .fill(FolkTheme.brightGold)
                        .frame(width: 4, height: 4)
                        .offset(
                            x: expanded ? CGFloat(cos(angle)) * 30 : 0,
                            y: expanded ? CGFloat(sin(angle)) * 30 : 0
                        )
                        .opacity(expanded ? 0 : 0.9)
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.40)) {
                expanded = true
            }
        }
    }
}

/// Vòng sáng quét gom sỏi khi ăn một ô dân.
private struct CaptureSweepAuraView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [FolkTheme.brightGold.opacity(0.55), FolkTheme.warmGold.opacity(0.12), Color.clear],
                        center: .center,
                        startRadius: 6,
                        endRadius: 48
                    )
                )
                .frame(width: animate ? 104 : 36, height: animate ? 104 : 36)
                .opacity(animate ? 0 : 1)

            Circle()
                .strokeBorder(FolkTheme.brightGold, lineWidth: animate ? 1 : 3.5)
                .frame(width: animate ? 96 : 24, height: animate ? 96 : 24)
                .opacity(animate ? 0 : 0.95)

            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) * (.pi / 4.0)
                Image(systemName: "sparkle")
                    .font(.system(size: animate ? 8 : 13, weight: .bold))
                    .foregroundStyle(FolkTheme.brightGold)
                    .offset(
                        x: animate ? CGFloat(cos(angle)) * 46 : CGFloat(cos(angle)) * 10,
                        y: animate ? CGFloat(sin(angle)) * 46 : CGFloat(sin(angle)) * 10
                    )
                    .opacity(animate ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.72)) {
                animate = true
            }
        }
    }
}

/// Hiệu ứng pháo sáng lễ hội hoành tráng khi ĂN QUAN (2 vòng sóng xung kích + 16 tia sáng hổ phách & vàng đồng).
private struct QuanCaptureBurstView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            // Hào quang trung tâm bừng sáng
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.9),
                            FolkTheme.brightGold.opacity(0.75),
                            FolkTheme.emberRed.opacity(0.4),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 90
                    )
                )
                .frame(width: animate ? 190 : 32, height: animate ? 190 : 32)
                .opacity(animate ? 0 : 1)

            // Vòng sóng vàng ngoài
            Circle()
                .strokeBorder(FolkTheme.brightGold, lineWidth: animate ? 1 : 5)
                .frame(width: animate ? 175 : 28, height: animate ? 175 : 28)
                .opacity(animate ? 0 : 0.98)

            // Vòng sóng đỏ son trong
            Circle()
                .strokeBorder(FolkTheme.emberRed, lineWidth: animate ? 0.5 : 3.5)
                .frame(width: animate ? 130 : 20, height: animate ? 130 : 20)
                .opacity(animate ? 0 : 0.9)

            // 16 tia sáng & sao vàng bắn tỏa ra xung quanh
            ForEach(0..<16, id: \.self) { i in
                let angle = Double(i) * (.pi / 8.0)
                let dist: CGFloat = (i % 2 == 0) ? 86 : 62
                Image(systemName: i % 2 == 0 ? "sparkle" : "star.fill")
                    .font(.system(size: i % 2 == 0 ? 15 : 10, weight: .bold))
                    .foregroundStyle(i % 3 == 0 ? Color.white : FolkTheme.brightGold)
                    .rotationEffect(.degrees(animate ? 90 : 0))
                    .offset(
                        x: animate ? CGFloat(cos(angle)) * dist : CGFloat(cos(angle)) * 8,
                        y: animate ? CGFloat(sin(angle)) * dist : CGFloat(sin(angle)) * 8
                    )
                    .opacity(animate ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.18)) {
                animate = true
            }
        }
    }
}

/// Chữ cộng điểm bật bay lên ngay tại giỏ khi sỏi ăn vừa chạm giỏ.
private struct BasketGainPopupView: View {
    let popup: BasketGainPopup
    @State private var floatUp = false

    var body: some View {
        Text(popup.text)
            .font(.system(size: popup.isQuan ? 18 : 15, weight: .black, design: .rounded))
            .foregroundStyle(popup.isQuan ? FolkTheme.brightGold : Color(red: 1.0, green: 0.95, blue: 0.65))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(popup.isQuan ? FolkTheme.lacquerRed : FolkTheme.darkWood.opacity(0.92))
                    .overlay(Capsule().strokeBorder(FolkTheme.brightGold, lineWidth: 1.4))
            )
            .shadow(color: Color.black.opacity(0.55), radius: 6, y: 3)
            .offset(y: floatUp ? (popup.player == .bottom ? -36 : 36) : 0)
            .scaleEffect(floatUp ? 1.08 : 0.75)
            .opacity(floatUp ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 1.15)) {
                    floatUp = true
                }
            }
    }
}

/// Dải thông báo ngắn khi chuyển lượt, kèm mũi tên chỉ rõ về phía người chơi 1 hoặc người chơi 2.
private struct TurnAnnouncementRibbon: View {
    let announcement: TurnAnnouncement

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: announcement.player == .bottom ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(FolkTheme.brightGold)

            VStack(alignment: .leading, spacing: 1) {
                Text(announcement.title)
                    .font(.system(size: 15, weight: .black, design: .serif))
                    .foregroundStyle(FolkTheme.brightGold)
                Text(announcement.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FolkTheme.parchment.opacity(0.9))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(FolkTheme.darkWood.opacity(0.92))
                .overlay(
                    Capsule()
                        .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 1.8)
                )
        )
        .shadow(color: Color.black.opacity(0.55), radius: 12, y: 5)
    }
}

/// Nhãn thông báo nổi đậm chất lễ hội dân gian.
private struct CalloutBannerView: View {
    let callout: FloatingCallout

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                if callout.style == .quanCapture {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold)
                }
                Text(callout.title)
                    .font(.system(size: isBig ? 20 : 15, weight: .black, design: .serif))
                    .foregroundStyle(titleColor)
                if callout.style == .quanCapture {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold)
                }
            }
            if let subtitle = callout.subtitle {
                Text(subtitle)
                    .font(.system(size: isBig ? 12 : 11, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment.opacity(0.94))
            }
        }
        .padding(.horizontal, isBig ? 22 : 14)
        .padding(.vertical, isBig ? 11 : 7)
        .background(
            Capsule()
                .fill(backgroundGradient)
        )
        .overlay(
            Capsule()
                .strokeBorder(borderColor, lineWidth: isBig ? 2.4 : 1.5)
        )
        .shadow(color: callout.style == .quanCapture ? FolkTheme.brightGold.opacity(0.45) : Color.black.opacity(0.55), radius: isBig ? 16 : 10, y: 5)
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
