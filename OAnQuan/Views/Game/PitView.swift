import SwiftUI

/// Ô Dân hình vuông bo tròn lõm sâu trên bàn gỗ, hỗ trợ cả:
/// 1) Chạm để bốc lên + chọn mũi tên Trái/Phải
/// 2) Vuốt ngang trực tiếp (trái/phải) để bốc & rải ngay lập tức!
struct DanPitView: View {
    let pit: Pit
    let isOwnedByActiveHuman: Bool
    let isSelected: Bool
    let isActiveStep: Bool
    let isImpactStep: Bool
    let isEmptyHighlight: Bool
    let isCaptureHighlight: Bool
    let isPreviewStep: Bool
    let soldOwnerTag: String?
    let hintDirection: MoveDirection?
    let onTap: () -> Void
    let onChooseDirection: (MoveDirection) -> Void
    let onHoverSwipeDirection: (MoveDirection?) -> Void

    @State private var dragOffsetX: CGFloat = 0
    @State private var playablePulse: Bool = false

    /// Dùng hàng vật lý cố định (`homeSide`) cho hướng vuốt Trái/Phải trên màn hình kể cả khi ô đã đổi chủ!
    private var rowGeometrySide: Player {
        pit.homeSide ?? .bottom
    }

    private var visiblePebbleCount: Int {
        min(pit.danCount, 18)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minDim = min(w, h)
            let pebbleSize = max(10, min(16.5, minDim * 0.185))
            let radiusX = w * 0.30
            let radiusY = h * 0.27

            ZStack {
                // Hốc gỗ lõm sâu
                RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: [
                                FolkTheme.pitInteriorWarm,
                                FolkTheme.pitInteriorDark,
                                Color.black.opacity(0.68)
                            ],
                            center: .center,
                            startRadius: minDim * 0.08,
                            endRadius: minDim * 0.65
                        )
                    )
                    .overlay(
                        // Bóng lõm phía trên trái tạo cảm giác khắc sâu xuống mặt gỗ
                        RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous)
                            .stroke(Color.black.opacity(0.58), lineWidth: 2.5)
                            .blur(radius: 1.5)
                            .offset(x: 1, y: 1.5)
                            .mask(RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous))
                    )
                    .overlay(
                        // Viền sáng / nhấn trạng thái
                        RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous)
                            .strokeBorder(borderStyle, lineWidth: borderWidth)
                    )

                // Ánh sáng highlight khi là ô đệm trống hoặc ô sắp bị gom ăn
                if isEmptyHighlight {
                    Circle()
                        .strokeBorder(FolkTheme.brightGold, style: StrokeStyle(lineWidth: 2.2, dash: [5, 4]))
                        .frame(width: minDim * 0.56, height: minDim * 0.56)
                        .opacity(0.95)
                }

                if isCaptureHighlight {
                    RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous)
                        .fill(FolkTheme.brightGold.opacity(0.28))
                }

                if isPreviewStep && !isSelected {
                    Circle()
                        .fill(FolkTheme.brightGold.opacity(0.24))
                        .frame(width: minDim * 0.42, height: minDim * 0.42)
                }

                // Cụm sỏi cuội tự nhiên (nhấc bổng nhẹ lên khi người chơi chạm chọn để bốc!)
                ZStack {
                    ForEach(0..<visiblePebbleCount, id: \.self) { i in
                        let pt = StoneClusterLayout.offset(
                            for: i,
                            totalVisible: visiblePebbleCount,
                            pitSeed: pit.index + 11,
                            maxRadiusX: radiusX,
                            maxRadiusY: radiusY
                        )
                        DanPebbleView(seed: pit.index * 31 + i * 13 + 7, size: pebbleSize)
                            .offset(x: pt.x, y: pt.y)
                    }
                }
                .scaleEffect(isSelected ? 1.12 : (isCaptureHighlight ? 1.08 : 1.0))
                .offset(
                    x: dragOffsetX * 0.28,
                    y: isSelected ? -6 : 0
                )
                .shadow(color: isSelected ? Color.black.opacity(0.45) : .clear, radius: 5, y: 6)
                .animation(.spring(response: 0.24, dampingFraction: 0.7), value: isSelected)
                .animation(.spring(response: 0.22, dampingFraction: 0.72), value: pit.danCount)

                // Huy hiệu số quân dân góc dưới phải rõ nét để dễ đếm chiến thuật
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        PitCountBadge(
                            count: pit.danCount,
                            isHighlighted: isSelected || isActiveStep || isCaptureHighlight
                        )
                        .padding(4)
                    }
                }

                // Nền ánh màu phân biệt rõ ô ruộng đã bị Cầm/Bán cho đối phương
                if soldOwnerTag != nil {
                    RoundedRectangle(cornerRadius: minDim * 0.22, style: .continuous)
                        .fill(
                            pit.owner == .bottom
                                ? FolkTheme.jadeGreen.opacity(0.24)
                                : FolkTheme.lacquerRed.opacity(0.26)
                        )
                }

                // Chấm sáng nhấp nháy gợi ý ô đi được & dải nhãn nổi bật chủ mới khi ô ruộng đã đổi chủ!
                VStack {
                    HStack(spacing: 4) {
                        if isOwnedByActiveHuman && pit.danCount > 0 && !isSelected {
                            Circle()
                                .fill(FolkTheme.brightGold.opacity(playablePulse ? 0.98 : 0.35))
                                .frame(width: playablePulse ? 7.5 : 5.0, height: playablePulse ? 7.5 : 5.0)
                                .shadow(color: FolkTheme.brightGold.opacity(playablePulse ? 0.9 : 0.1), radius: 5)
                        }
                        Spacer(minLength: 2)
                        if let soldTag = soldOwnerTag {
                            HStack(spacing: 3) {
                                Image(systemName: "flag.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(soldTag)
                                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(FolkTheme.brightGold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule()
                                    .fill(pit.owner == .bottom ? FolkTheme.bambooGreen : FolkTheme.lacquerRed)
                                    .overlay(Capsule().strokeBorder(FolkTheme.brightGold, lineWidth: 1.0))
                            )
                            .shadow(color: Color.black.opacity(0.45), radius: 3, y: 1)
                        }
                    }
                    .padding(.horizontal, 5)
                    .padding(.top, 5)
                    Spacer()
                }

                // Hai nút mũi tên chọn chiều rải khi ô đang được chọn (hoặc đang gợi ý)
                if isSelected {
                    DirectionPickerOverlay(
                        player: rowGeometrySide,
                        hintDirection: hintDirection,
                        dragOffsetX: dragOffsetX,
                        onPick: onChooseDirection
                    )
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .scaleEffect(isImpactStep ? 1.06 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.55), value: isImpactStep)
            .contentShape(Rectangle())
            .onTapGesture {
                onTap()
            }
            .gesture(swipeGesture)
            .onAppear {
                if isOwnedByActiveHuman && pit.danCount > 0 {
                    withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                        playablePulse = true
                    }
                }
            }
            .onChange(of: isOwnedByActiveHuman) { active in
                if active && pit.danCount > 0 {
                    playablePulse = false
                    withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                        playablePulse = true
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        playablePulse = false
                    }
                }
            }
            .reportBoardAnchor(.pit(pit.index))
        }
    }

    private var borderStyle: Color {
        if isCaptureHighlight { return FolkTheme.brightGold }
        if isSelected { return FolkTheme.brightGold }
        if isActiveStep { return FolkTheme.warmGold }
        if isPreviewStep { return FolkTheme.brightGold.opacity(0.75) }
        if isEmptyHighlight { return FolkTheme.warmGold.opacity(0.9) }
        if soldOwnerTag != nil {
            return pit.owner == .bottom ? FolkTheme.jadeGreen : FolkTheme.emberRed
        }
        if isOwnedByActiveHuman && pit.danCount > 0 { return FolkTheme.warmGold.opacity(0.42) }
        return FolkTheme.warmGold.opacity(0.20)
    }

    private var borderWidth: CGFloat {
        if isSelected || isCaptureHighlight { return 2.8 }
        if soldOwnerTag != nil { return 2.5 }
        if isActiveStep || isPreviewStep { return 2.0 }
        return 1.1
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard isOwnedByActiveHuman, pit.danCount > 0 else { return }
                let dx = value.translation.width
                dragOffsetX = max(-26, min(26, dx))
                if abs(dx) >= 16 {
                    let dir = MoveDirection.fromScreenSwipe(isRight: dx > 0, for: rowGeometrySide)
                    onHoverSwipeDirection(dir)
                } else {
                    onHoverSwipeDirection(nil)
                }
            }
            .onEnded { value in
                defer {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        dragOffsetX = 0
                    }
                    onHoverSwipeDirection(nil)
                }
                guard isOwnedByActiveHuman, pit.danCount > 0 else { return }
                let dx = value.translation.width
                if abs(dx) >= 24 {
                    let dir = MoveDirection.fromScreenSwipe(isRight: dx > 0, for: rowGeometrySide)
                    onChooseDirection(dir)
                }
            }
    }
}

/// Nút mũi tên Trái / Phải hiện hai bên ô dân khi người chơi chạm bốc.
private struct DirectionPickerOverlay: View {
    let player: Player
    let hintDirection: MoveDirection?
    let dragOffsetX: CGFloat
    let onPick: (MoveDirection) -> Void

    var body: some View {
        let leftDir = MoveDirection.fromScreenSwipe(isRight: false, for: player)
        let rightDir = MoveDirection.fromScreenSwipe(isRight: true, for: player)

        HStack {
            directionButton(
                systemName: "arrow.left",
                direction: leftDir,
                isEmphasized: hintDirection == leftDir || dragOffsetX < -14
            )
            Spacer(minLength: 8)
            directionButton(
                systemName: "arrow.right",
                direction: rightDir,
                isEmphasized: hintDirection == rightDir || dragOffsetX > 14
            )
        }
        .padding(.horizontal, -8)
        .zIndex(20)
    }

    private func directionButton(systemName: String, direction: MoveDirection, isEmphasized: Bool) -> some View {
        Button {
            onPick(direction)
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(isEmphasized ? FolkTheme.inkBrown : FolkTheme.parchment)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(
                            isEmphasized
                                ? AnyShapeStyle(FolkTheme.brightGold)
                                : AnyShapeStyle(FolkTheme.lacquerButtonGradient)
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(FolkTheme.brightGold, lineWidth: 1.6)
                )
                .shadow(color: Color.black.opacity(0.55), radius: 4, y: 2)
                .scaleEffect(isEmphasized ? 1.16 : 1.0)
        }
        .buttonStyle(.plain)
    }
}

/// Ô Quan hình bán nguyệt hai đầu bàn cờ, chứa viên Quan hổ phách lớn cùng các quân dân được rải vào.
struct QuanPitView: View {
    let pit: Pit
    let isLeftSide: Bool
    let isActiveStep: Bool
    let isImpactStep: Bool
    let isEmptyHighlight: Bool
    let isCaptureHighlight: Bool
    let isPreviewStep: Bool
    let rules: GameRules

    private var visibleDanCount: Int {
        min(pit.danCount, 18)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minDim = min(w, h)
            let pebbleSize = max(10, min(15.5, minDim * 0.175))
            let quanSize = max(28, min(44, minDim * 0.44))
            let shape = QuanSemicircleShape(isLeftSide: isLeftSide)

            ZStack {
                // Hốc bán nguyệt khắc sâu vào gỗ
                shape
                    .fill(
                        RadialGradient(
                            colors: [
                                FolkTheme.pitInteriorWarm,
                                FolkTheme.pitInteriorDark,
                                Color.black.opacity(0.75)
                            ],
                            center: UnitPoint(x: isLeftSide ? 0.62 : 0.38, y: 0.5),
                            startRadius: minDim * 0.06,
                            endRadius: max(w, h) * 0.62
                        )
                    )
                    .overlay(
                        shape
                            .stroke(Color.black.opacity(0.65), lineWidth: 3)
                            .blur(radius: 1.8)
                            .offset(x: 1, y: 2)
                            .mask(shape)
                    )
                    .overlay(
                        shape
                            .strokeBorder(borderColor, lineWidth: borderWidth)
                    )

                // Nhãn "Ô QUAN" khắc chìm tinh tế phía trên
                VStack {
                    Text("Ô QUAN")
                        .font(.system(size: max(9, min(11.5, minDim * 0.125)), weight: .bold, design: .serif))
                        .tracking(1.4)
                        .foregroundStyle(FolkTheme.warmGold.opacity(pit.hasQuan ? 0.72 : 0.30))
                        .padding(.top, 8)
                    Spacer()
                }
                .offset(x: isLeftSide ? 4 : -4)

                if isEmptyHighlight {
                    Circle()
                        .strokeBorder(FolkTheme.brightGold, style: StrokeStyle(lineWidth: 2.2, dash: [5, 4]))
                        .frame(width: minDim * 0.5, height: minDim * 0.5)
                }

                if isCaptureHighlight {
                    shape.fill(FolkTheme.brightGold.opacity(0.28))
                }

                if isPreviewStep {
                    Circle()
                        .fill(FolkTheme.brightGold.opacity(0.22))
                        .frame(width: minDim * 0.4, height: minDim * 0.4)
                }

                // Các quân dân rơi vào ô Quan (xếp phía dưới / vòng quanh quân Quan)
                ZStack {
                    ForEach(0..<visibleDanCount, id: \.self) { i in
                        let pt = StoneClusterLayout.offset(
                            for: i,
                            totalVisible: visibleDanCount,
                            pitSeed: pit.index + 37,
                            maxRadiusX: w * 0.24,
                            maxRadiusY: h * 0.28
                        )
                        DanPebbleView(seed: pit.index * 47 + i * 17 + 3, size: pebbleSize)
                            .offset(x: pt.x + (isLeftSide ? 5 : -5), y: pt.y + (pit.hasQuan ? 14 : 0))
                    }
                }
                .animation(.spring(response: 0.24, dampingFraction: 0.72), value: pit.danCount)

                // Quân Quan hổ phách lớn nổi bật
                if pit.hasQuan {
                    QuanStoneView(size: quanSize, isGlowing: isCaptureHighlight || isActiveStep)
                        .offset(x: isLeftSide ? 5 : -5, y: pit.danCount > 0 ? -10 : 0)
                        .scaleEffect(isCaptureHighlight ? 1.12 : 1.0)
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: pit.hasQuan)
                }

                // Huy hiệu rõ ràng phía dưới ô Quan: "Quan 10đ" (+ số dân nếu có) hoặc "Trống"
                VStack {
                    Spacer()
                    HStack(spacing: 4) {
                        if pit.hasQuan {
                            Text("Quan \(rules.quanValue)đ")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundStyle(FolkTheme.inkBrown)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(FolkTheme.brightGold))
                                .shadow(color: Color.black.opacity(0.35), radius: 2, y: 1)
                        }
                        if pit.danCount > 0 {
                            PitCountBadge(
                                count: pit.danCount,
                                isHighlighted: isActiveStep || isCaptureHighlight
                            )
                        } else if !pit.hasQuan {
                            Text("Trống")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(FolkTheme.parchment.opacity(0.6))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.black.opacity(0.45)))
                        }
                    }
                    .padding(.bottom, 8)
                    .offset(x: isLeftSide ? 4 : -4)
                }
            }
            .scaleEffect(isImpactStep ? 1.05 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.55), value: isImpactStep)
            .reportBoardAnchor(.pit(pit.index))
        }
    }

    private var borderColor: Color {
        if isCaptureHighlight { return FolkTheme.brightGold }
        if isActiveStep { return FolkTheme.warmGold }
        if isPreviewStep { return FolkTheme.brightGold.opacity(0.75) }
        return FolkTheme.warmGold.opacity(pit.hasQuan ? 0.55 : 0.22)
    }

    private var borderWidth: CGFloat {
        (isCaptureHighlight || isActiveStep) ? 2.4 : 1.3
    }
}

/// Hình bán nguyệt (nửa elip) chuẩn truyền thống cho 2 ô Quan ở đầu trái & phải.
struct QuanSemicircleShape: InsettableShape {
    let isLeftSide: Bool
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> QuanSemicircleShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let cornerRadius = min(r.width * 0.14, 12)
        var path = Path()

        if isLeftSide {
            // Cong tròn bên trái, thẳng bo nhẹ bên phải (áp vào cụm ô dân)
            path.move(to: CGPoint(x: r.maxX - cornerRadius, y: r.minY))
            path.addQuadCurve(
                to: CGPoint(x: r.maxX, y: r.minY + cornerRadius),
                control: CGPoint(x: r.maxX, y: r.minY)
            )
            path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cornerRadius))
            path.addQuadCurve(
                to: CGPoint(x: r.maxX - cornerRadius, y: r.maxY),
                control: CGPoint(x: r.maxX, y: r.maxY)
            )
            path.addCurve(
                to: CGPoint(x: r.minX, y: r.midY),
                control1: CGPoint(x: r.minX + r.width * 0.28, y: r.maxY),
                control2: CGPoint(x: r.minX, y: r.maxY - r.height * 0.18)
            )
            path.addCurve(
                to: CGPoint(x: r.maxX - cornerRadius, y: r.minY),
                control1: CGPoint(x: r.minX, y: r.minY + r.height * 0.18),
                control2: CGPoint(x: r.minX + r.width * 0.28, y: r.minY)
            )
        } else {
            // Thẳng bo nhẹ bên trái, cong tròn bên phải
            path.move(to: CGPoint(x: r.minX + cornerRadius, y: r.minY))
            path.addCurve(
                to: CGPoint(x: r.maxX, y: r.midY),
                control1: CGPoint(x: r.maxX - r.width * 0.28, y: r.minY),
                control2: CGPoint(x: r.maxX, y: r.minY + r.height * 0.18)
            )
            path.addCurve(
                to: CGPoint(x: r.minX + cornerRadius, y: r.maxY),
                control1: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.18),
                control2: CGPoint(x: r.maxX - r.width * 0.28, y: r.maxY)
            )
            path.addQuadCurve(
                to: CGPoint(x: r.minX, y: r.maxY - cornerRadius),
                control: CGPoint(x: r.minX, y: r.maxY)
            )
            path.addLine(to: CGPoint(x: r.minX, y: r.minY + cornerRadius))
            path.addQuadCurve(
                to: CGPoint(x: r.minX + cornerRadius, y: r.minY),
                control: CGPoint(x: r.minX, y: r.minY)
            )
        }

        path.closeSubpath()
        return path
    }
}

/// Huy hiệu số quân trong mỗi ô.
struct PitCountBadge: View {
    let count: Int
    let isHighlighted: Bool

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(isHighlighted ? FolkTheme.inkBrown : FolkTheme.parchment)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(isHighlighted ? FolkTheme.brightGold : Color.black.opacity(0.55))
            )
            .overlay(
                Capsule()
                    .strokeBorder(FolkTheme.warmGold.opacity(isHighlighted ? 0.9 : 0.35), lineWidth: 0.8)
            )
    }
}
