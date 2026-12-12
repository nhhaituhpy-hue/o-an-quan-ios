import Foundation

/// Cấu hình luật chơi Ô Ăn Quan có thể tùy chỉnh trong Cài đặt.
struct GameRules: Codable, Equatable, Hashable, Sendable {
    /// Số điểm quy đổi của mỗi quân Quan (chuẩn phổ biến: 10 dân; biến thể đơn giản: 5 dân).
    var quanValue: Int = 10

    /// Số quân dân đặt ở mỗi ô dân lúc khởi đầu (chuẩn: 5 quân).
    var initialDanPerPit: Int = 5

    /// Luật cấm ăn Quan non: nếu bật, chỉ được ăn ô Quan khi ô Quan đó đã có ít nhất `minDanToCaptureQuan` quân dân đi kèm
    /// (hoặc sau khi qua vòng đầu tiên tùy biến thể; ở đây dùng chuẩn phổ biến >= 5 dân ở ô Quan).
    var forbidEarlyQuanCapture: Bool = false

    /// Số quân dân tối thiểu trong ô Quan để được ăn khi bật `forbidEarlyQuanCapture`.
    var minDanToCaptureQuan: Int = 5

    /// Tự động gom tàn cuộc khi hai ô Quan đều đã trống (hết quan, tàn dân, thu quân).
    var endWhenBothQuansEmpty: Bool = true

    static let standard = GameRules(
        quanValue: 10,
        initialDanPerPit: 5,
        forbidEarlyQuanCapture: false,
        minDanToCaptureQuan: 5,
        endWhenBothQuansEmpty: true
    )

    static let strictFolk = GameRules(
        quanValue: 10,
        initialDanPerPit: 5,
        forbidEarlyQuanCapture: true,
        minDanToCaptureQuan: 5,
        endWhenBothQuansEmpty: true
    )

    static let casual = GameRules(
        quanValue: 5,
        initialDanPerPit: 5,
        forbidEarlyQuanCapture: false,
        minDanToCaptureQuan: 5,
        endWhenBothQuansEmpty: true
    )
}

/// Tốc độ hoạt ảnh rải quân và gom ăn.
enum AnimationSpeed: String, Codable, CaseIterable, Identifiable, Sendable {
    case slow
    case normal
    case fast

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .slow: return "Chậm"
        case .normal: return "Vừa"
        case .fast: return "Nhanh"
        }
    }

    var badgeText: String {
        switch self {
        case .slow: return "0.7x"
        case .normal: return "1x"
        case .fast: return "1.7x"
        }
    }

    /// Hệ số nhân thời lượng (nhỏ hơn = nhanh hơn).
    var durationMultiplier: Double {
        switch self {
        case .slow: return 1.4
        case .normal: return 1.0
        case .fast: return 0.58
        }
    }

    var next: AnimationSpeed {
        switch self {
        case .slow: return .normal
        case .normal: return .fast
        case .fast: return .slow
        }
    }
}
