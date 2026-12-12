import Foundation

/// Đại diện cho hai người chơi trên bàn Ô Ăn Quan.
/// - `bottom`: Người chơi 1 (hàng dưới, các ô dân 0...4)
/// - `top`: Người chơi 2 hoặc Máy (hàng trên, các ô dân 6...10)
enum Player: String, Codable, CaseIterable, Hashable, Sendable {
    case bottom
    case top

    var opponent: Player {
        switch self {
        case .bottom: return .top
        case .top: return .bottom
        }
    }

    /// 5 chỉ số ô dân thuộc về người chơi này (theo chiều vòng bàn cờ).
    /// - Hàng dưới (trái -> phải): 0, 1, 2, 3, 4
    /// - Hàng trên (phải -> trái): 6, 7, 8, 9, 10
    var danPitIndices: [Int] {
        switch self {
        case .bottom: return [0, 1, 2, 3, 4]
        case .top: return [6, 7, 8, 9, 10]
        }
    }

    /// Thứ tự hiển thị từ trái sang phải trên màn hình.
    var visualDanPitIndices: [Int] {
        switch self {
        case .bottom: return [0, 1, 2, 3, 4]
        case .top: return [10, 9, 8, 7, 6]
        }
    }

    func ownsPit(_ index: Int) -> Bool {
        switch self {
        case .bottom: return (0...4).contains(index)
        case .top: return (6...10).contains(index)
        }
    }

    func defaultName(for mode: GameMode) -> String {
        switch (self, mode) {
        case (.bottom, .vsAI):
            return "Bạn"
        case (.top, .vsAI(let difficulty)):
            return "Máy (\(difficulty.shortName))"
        case (.bottom, .twoPlayers):
            return "Người chơi 1"
        case (.top, .twoPlayers):
            return "Người chơi 2"
        }
    }
}

/// Chiều rải quân quanh vòng tròn 12 ô.
/// Bố cục vòng 12 ô:
///   Hàng trên (trái -> phải): 10, 9, 8, 7, 6
///   Quan trái: 11                            Quan phải: 5
///   Hàng dưới (trái -> phải): 0, 1, 2, 3, 4
///
/// - `.counterClockwise` (+1): 0 -> 1 -> 2 -> 3 -> 4 -> 5 -> 6 -> 7 -> 8 -> 9 -> 10 -> 11 -> 0
///   (Với hàng dưới là đi sang PHẢI; với hàng trên là đi sang TRÁI)
/// - `.clockwise` (-1): 4 -> 3 -> 2 -> 1 -> 0 -> 11 -> 10 -> 9 -> 8 -> 7 -> 6 -> 5 -> 4
///   (Với hàng dưới là đi sang TRÁI; với hàng trên là đi sang PHẢI)
enum MoveDirection: Int, Codable, CaseIterable, Hashable, Sendable {
    case clockwise = -1
    case counterClockwise = 1

    var step: Int { rawValue }

    /// Chuyển từ hướng vuốt trên màn hình (trái / phải) sang chiều vòng bàn cờ tương ứng với người chơi.
    static func fromScreenSwipe(isRight: Bool, for player: Player) -> MoveDirection {
        switch player {
        case .bottom:
            return isRight ? .counterClockwise : .clockwise
        case .top:
            return isRight ? .clockwise : .counterClockwise
        }
    }

    /// Hướng hiển thị trên màn hình (trái hay phải) đối với hàng của người chơi.
    func isScreenRight(for player: Player) -> Bool {
        switch player {
        case .bottom:
            return self == .counterClockwise
        case .top:
            return self == .clockwise
        }
    }

    func vietnameseLabel(for player: Player) -> String {
        isScreenRight(for: player) ? "Sang phải" : "Sang trái"
    }
}

/// Một nước đi hợp lệ gồm ô dân xuất phát và chiều rải.
struct GameMove: Codable, Hashable, Sendable {
    let pitIndex: Int
    let direction: MoveDirection
}
