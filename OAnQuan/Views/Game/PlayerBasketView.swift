import SwiftUI

/// Giỏ tre / bát gỗ hiển thị thông tin, quân Quan đã ăn, số Dân đã gom, nợ vay, tổng điểm
/// và hiệu ứng NHẤP NHÁY NHẮC LƯỢT nổi bật khi đến lượt Người chơi 1 hoặc Người chơi 2.
struct PlayerBasketView: View {
    let player: Player
    let name: String
    let capturedQuan: Int
    let capturedDan: Int
    let debtOwed: Int
    let netScore: Int
    let ownedPitCount: Int
    let roundsWon: Int
    let isCurrentTurn: Bool
    let isThinking: Bool
    let receivePulseToken: Int
    let isRotatedForFaceToFace: Bool
    var onEditName: (() -> Void)? = nil

    @State private var turnBlink = false
    @State private var basketBounce = false

    var body: some View {
        HStack(spacing: 10) {
            // Avatar, tên người chơi & nhãn nhắc lượt nhấp nháy nổi bật
            HStack(spacing: 8) {
                ZStack {
                    if isCurrentTurn {
                        Circle()
                            .fill(FolkTheme.brightGold.opacity(turnBlink ? 0.55 : 0.14))
                            .frame(width: turnBlink ? 38 : 30, height: turnBlink ? 38 : 30)
                    }

                    Circle()
                        .fill(isCurrentTurn ? FolkTheme.lacquerButtonGradient : FolkTheme.woodButtonGradient)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isCurrentTurn ? FolkTheme.brightGold : FolkTheme.warmGold.opacity(0.45),
                                    lineWidth: isCurrentTurn ? 2.0 : 1.0
                                )
                        )

                    if isThinking {
                        ProgressView()
                            .scaleEffect(0.62)
                            .tint(FolkTheme.brightGold)
                    } else {
                        Image(systemName: player == .bottom ? "person.fill" : "sparkles")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isCurrentTurn ? FolkTheme.brightGold : FolkTheme.parchment.opacity(0.8))
                    }
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if let onEditName {
                            Button(action: onEditName) {
                                HStack(spacing: 4) {
                                    Text(name)
                                        .font(.system(size: 13.5, weight: .bold, design: .serif))
                                        .foregroundStyle(isCurrentTurn ? FolkTheme.brightGold : FolkTheme.parchment)
                                        .lineLimit(1)
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(FolkTheme.warmGold.opacity(0.8))
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Đổi tên \(name)")
                        } else {
                            Text(name)
                                .font(.system(size: 13.5, weight: .bold, design: .serif))
                                .foregroundStyle(isCurrentTurn ? FolkTheme.brightGold : FolkTheme.parchment)
                                .lineLimit(1)
                        }

                        if ownedPitCount != 5 {
                            Text("\(ownedPitCount) ruộng")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(ownedPitCount > 5 ? FolkTheme.brightGold : Color(red: 1.0, green: 0.78, blue: 0.65))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(
                                    Capsule().fill(ownedPitCount > 5 ? FolkTheme.bambooGreen.opacity(0.85) : FolkTheme.lacquerRed.opacity(0.85))
                                )
                        }

                        if roundsWon > 0 {
                            Text("★ \(roundsWon) ván")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(FolkTheme.brightGold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(FolkTheme.warmGold.opacity(0.22)))
                        }
                    }

                    if isCurrentTurn {
                        // Nhãn nhấp nháy báo rõ đang tới lượt ai!
                        HStack(spacing: 5) {
                            Circle()
                                .fill(FolkTheme.brightGold)
                                .frame(width: 7, height: 7)
                                .opacity(turnBlink ? 1.0 : 0.25)
                                .scaleEffect(turnBlink ? 1.25 : 0.85)
                            Text(isThinking ? "MÁY ĐANG TÍNH..." : "ĐẾN LƯỢT!")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .tracking(0.6)
                                .foregroundStyle(FolkTheme.inkBrown)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(turnBlink ? FolkTheme.brightGold : FolkTheme.warmGold)
                        )
                        .shadow(color: FolkTheme.brightGold.opacity(turnBlink ? 0.7 : 0.2), radius: 6)
                    } else {
                        Text("Đang chờ lượt")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(FolkTheme.parchment.opacity(0.55))
                    }
                }
            }

            Spacer(minLength: 4)

            // Bát gỗ mini chứa quân Quan & quân Dân đã gom ăn (đích bay của hoạt ảnh gom quân!)
            HStack(spacing: 8) {
                if capturedQuan > 0 {
                    HStack(spacing: 3) {
                        ForEach(0..<capturedQuan, id: \.self) { _ in
                            QuanStoneView(size: 16, isGlowing: basketBounce)
                        }
                        Text("×\(capturedQuan)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(FolkTheme.brightGold)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.32)))
                }

                HStack(spacing: 4) {
                    DanPebbleView(seed: player == .bottom ? 12 : 25, size: 11)
                    Text("\(capturedDan) dân")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(FolkTheme.parchment.opacity(0.92))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(FolkTheme.pitInteriorDark.opacity(0.85))
                        .overlay(
                            Capsule().strokeBorder(
                                basketBounce ? FolkTheme.brightGold : FolkTheme.warmGold.opacity(0.35),
                                lineWidth: basketBounce ? 1.5 : 0.8
                            )
                        )
                )

                if debtOwed > 0 {
                    Text("Nợ -\(debtOwed)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.78, blue: 0.65))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(FolkTheme.lacquerRed.opacity(0.88)))
                }
            }
            .scaleEffect(basketBounce ? 1.12 : 1.0)
            .reportBoardAnchor(player == .bottom ? .bottomBasket : .topBasket)

            // Tổng điểm ròng nổi bật
            HStack(spacing: 4) {
                Text("\(netScore)")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(FolkTheme.brightGold)
                    .contentTransition(.numericText())
                Text("điểm")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(FolkTheme.parchment.opacity(0.75))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .scaleEffect(basketBounce ? 1.14 : 1.0)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.42))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isCurrentTurn ? FolkTheme.brightGold : FolkTheme.warmGold.opacity(0.4),
                                lineWidth: isCurrentTurn ? 1.6 : 1.0
                            )
                    )
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FolkTheme.darkWood.opacity(isCurrentTurn ? 0.94 : 0.72))
                .overlay(
                    // Viền sáng nhấp nháy quanh khung người chơi đang tới lượt
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isCurrentTurn
                                ? FolkTheme.goldBorderGradient
                                : LinearGradient(colors: [FolkTheme.warmGold.opacity(0.28)], startPoint: .top, endPoint: .bottom),
                            lineWidth: isCurrentTurn ? (turnBlink ? 2.6 : 1.6) : 1.0
                        )
                )
                .shadow(
                    color: isCurrentTurn
                        ? FolkTheme.brightGold.opacity(turnBlink ? 0.58 : 0.16)
                        : Color.black.opacity(0.35),
                    radius: isCurrentTurn ? (turnBlink ? 12 : 5) : 6,
                    y: isCurrentTurn ? 0 : 3
                )
        )
        .rotationEffect(isRotatedForFaceToFace ? .degrees(180) : .zero)
        .onAppear {
            updateBlinkAnimation()
        }
        .onChange(of: isCurrentTurn) { _ in
            updateBlinkAnimation()
        }
        .onChange(of: receivePulseToken) { _ in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.48)) {
                basketBounce = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                withAnimation(.easeOut(duration: 0.25)) {
                    basketBounce = false
                }
            }
        }
    }

    private func updateBlinkAnimation() {
        if isCurrentTurn {
            turnBlink = false
            withAnimation(.easeInOut(duration: 0.72).repeatForever(autoreverses: true)) {
                turnBlink = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                turnBlink = false
            }
        }
    }
}
