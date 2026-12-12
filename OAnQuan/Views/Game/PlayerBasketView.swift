import SwiftUI

/// Giỏ tre / bát gỗ hiển thị thông tin, quân Quan đã ăn, số Dân đã gom, nợ vay và tổng điểm của từng người chơi.
struct PlayerBasketView: View {
    let player: Player
    let name: String
    let capturedQuan: Int
    let capturedDan: Int
    let debtOwed: Int
    let netScore: Int
    let isCurrentTurn: Bool
    let isThinking: Bool
    let isRotatedForFaceToFace: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Avatar & tên người chơi + chỉ báo lượt đi
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(isCurrentTurn ? FolkTheme.lacquerButtonGradient : FolkTheme.woodButtonGradient)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isCurrentTurn ? FolkTheme.brightGold : FolkTheme.warmGold.opacity(0.45),
                                    lineWidth: isCurrentTurn ? 1.8 : 1.0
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

                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundStyle(FolkTheme.parchment)
                        .lineLimit(1)

                    Text(isCurrentTurn ? (isThinking ? "Đang tính nước..." : "Đang đi lượt") : "Chờ lượt")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(isCurrentTurn ? FolkTheme.brightGold : FolkTheme.parchment.opacity(0.6))
                }
            }

            Spacer(minLength: 4)

            // Bát gỗ mini chứa quân Quan & quân Dân đã gom ăn (đích bay của hoạt ảnh gom quân!)
            HStack(spacing: 8) {
                // Quân Quan đã ăn
                if capturedQuan > 0 {
                    HStack(spacing: 3) {
                        ForEach(0..<capturedQuan, id: \.self) { _ in
                            QuanStoneView(size: 16, isGlowing: false)
                        }
                        Text("×\(capturedQuan)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(FolkTheme.brightGold)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.32)))
                }

                // Quân Dân đã ăn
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
                            Capsule().strokeBorder(FolkTheme.warmGold.opacity(0.35), lineWidth: 0.8)
                        )
                )

                // Nhãn nợ vay nếu có vay quân
                if debtOwed > 0 {
                    Text("Nợ -\(debtOwed)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.78, blue: 0.65))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(FolkTheme.lacquerRed.opacity(0.85)))
                }
            }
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
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.4))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isCurrentTurn ? FolkTheme.brightGold : FolkTheme.warmGold.opacity(0.4),
                                lineWidth: isCurrentTurn ? 1.5 : 1.0
                            )
                    )
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FolkTheme.darkWood.opacity(isCurrentTurn ? 0.90 : 0.74))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isCurrentTurn ? FolkTheme.goldBorderGradient : LinearGradient(colors: [FolkTheme.warmGold.opacity(0.3)], startPoint: .top, endPoint: .bottom),
                            lineWidth: isCurrentTurn ? 1.8 : 1.0
                        )
                )
                .shadow(color: Color.black.opacity(0.35), radius: 6, y: 3)
        )
        .rotationEffect(isRotatedForFaceToFace ? .degrees(180) : .zero)
        .animation(.easeInOut(duration: 0.25), value: isCurrentTurn)
    }
}
