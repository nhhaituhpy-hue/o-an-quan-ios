import SwiftUI

/// Vẽ viên sỏi cuội tự nhiên (quân Dân) với sắc độ đá sông Việt Nam, ánh sáng nổi khối và bóng đổ mềm.
struct DanPebbleView: View {
    let seed: Int
    var size: CGFloat = 15

    private static let palettes: [(light: Color, mid: Color, dark: Color)] = [
        // Đá cuội xám tro
        (Color(red: 0.76, green: 0.74, blue: 0.70), Color(red: 0.48, green: 0.46, blue: 0.43), Color(red: 0.25, green: 0.24, blue: 0.22)),
        // Sỏi trắng ngà
        (Color(red: 0.96, green: 0.93, blue: 0.87), Color(red: 0.78, green: 0.73, blue: 0.65), Color(red: 0.49, green: 0.44, blue: 0.37)),
        // Sỏi nâu đất ấm
        (Color(red: 0.80, green: 0.66, blue: 0.50), Color(red: 0.55, green: 0.41, blue: 0.29), Color(red: 0.30, green: 0.20, blue: 0.13)),
        // Đá cuội xanh rêu nhạt
        (Color(red: 0.65, green: 0.70, blue: 0.64), Color(red: 0.40, green: 0.45, blue: 0.40), Color(red: 0.21, green: 0.25, blue: 0.21)),
        // Sỏi hổ phách nhạt
        (Color(red: 0.90, green: 0.74, blue: 0.50), Color(red: 0.67, green: 0.47, blue: 0.26), Color(red: 0.38, green: 0.24, blue: 0.12))
    ]

    private var palette: (light: Color, mid: Color, dark: Color) {
        Self.palettes[abs(seed) % Self.palettes.count]
    }

    private var aspectRatio: CGFloat {
        let variants: [CGFloat] = [1.18, 1.06, 1.25, 0.96, 1.14]
        return variants[abs(seed * 7) % variants.count]
    }

    private var rotationAngle: Angle {
        Angle(degrees: Double((abs(seed * 37) % 160) - 80))
    }

    var body: some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [palette.light, palette.mid, palette.dark],
                    center: UnitPoint(x: 0.32, y: 0.28),
                    startRadius: size * 0.05,
                    endRadius: size * 0.78
                )
            )
            .overlay(
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.45), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )
                    .padding(size * 0.14)
            )
            .overlay(
                Ellipse()
                    .stroke(Color.black.opacity(0.28), lineWidth: 0.6)
            )
            .frame(width: size * aspectRatio, height: size)
            .rotationEffect(rotationAngle)
            .shadow(color: Color.black.opacity(0.42), radius: 2, x: 1, y: 1.8)
    }
}

/// Vẽ quân Quan lớn (viên đá ngọc hổ phách chạm hoa văn sen vàng sang trọng, dễ nhận diện nổi bật ở 2 ô Quan).
struct QuanStoneView: View {
    var size: CGFloat = 34
    var isGlowing: Bool = false

    var body: some View {
        ZStack {
            // Hào quang ấm nhẹ khi ô Quan sẵn sàng hoặc đang bị ăn
            if isGlowing {
                Ellipse()
                    .fill(FolkTheme.brightGold.opacity(0.45))
                    .frame(width: size * 1.48, height: size * 1.15)
                    .blur(radius: 7)
            }

            // Thân đá hổ phách bán trong suốt
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 1.0, green: 0.87, blue: 0.42),
                            Color(red: 0.88, green: 0.52, blue: 0.11),
                            Color(red: 0.56, green: 0.24, blue: 0.04)
                        ],
                        center: UnitPoint(x: 0.34, y: 0.28),
                        startRadius: size * 0.08,
                        endRadius: size * 0.85
                    )
                )
                .frame(width: size * 1.32, height: size * 0.96)
                .overlay(
                    // Ánh phản quang mặt trên
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.62), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .center
                            )
                        )
                        .padding(size * 0.12)
                )
                .overlay(
                    // Họa tiết khắc sen / vân mây cách điệu trên mặt quân Quan
                    Image(systemName: "seal.fill")
                        .font(.system(size: size * 0.36, weight: .regular))
                        .foregroundStyle(Color(red: 1.0, green: 0.93, blue: 0.68).opacity(0.55))
                )
                .overlay(
                    Ellipse()
                        .strokeBorder(
                            LinearGradient(
                                colors: [FolkTheme.brightGold.opacity(0.9), Color(red: 0.45, green: 0.20, blue: 0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .shadow(color: Color.black.opacity(0.55), radius: 4, x: 1.5, y: 3)
        }
    }
}

/// Tạo vị trí phân bố tự nhiên và CỐ ĐỊNH theo `stoneIndex` (không phụ thuộc tổng số viên trong ô),
/// nhờ đó các viên sỏi cũ nằm im tuyệt đối, không bị giật/xô lệch mỗi khi thả thêm 1 viên mới!
enum StoneClusterLayout {
    static func offset(
        for stoneIndex: Int,
        totalVisible: Int,
        pitSeed: Int,
        maxRadiusX: CGFloat,
        maxRadiusY: CGFloat
    ) -> CGPoint {
        if stoneIndex == 0 && totalVisible == 1 {
            return .zero
        }
        let goldenAngle = 2.399963229728653
        let hash = Double(abs((pitSeed * 97 + stoneIndex * 53) % 100)) / 100.0
        let angle = Double(stoneIndex) * goldenAngle + Double(pitSeed) * 0.7

        // Vòng trong dần ra vòng ngoài theo đúng chỉ số viên (cố định tuyệt đối!)
        let normalizedR: Double
        switch stoneIndex {
        case 0:
            normalizedR = 0.16
        case 1...4:
            normalizedR = 0.42 + Double(stoneIndex - 1) * 0.06
        case 5...10:
            normalizedR = 0.66 + Double(stoneIndex - 5) * 0.04
        default:
            normalizedR = min(0.96, 0.86 + Double(stoneIndex - 11) * 0.018)
        }

        let jitter = 0.90 + hash * 0.18
        let rx = maxRadiusX * CGFloat(normalizedR * jitter)
        let ry = maxRadiusY * CGFloat(normalizedR * jitter)
        return CGPoint(
            x: cos(angle) * rx,
            y: sin(angle) * ry
        )
    }
}
