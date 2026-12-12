import Foundation

/// Trạng thái của một ô trên bàn Ô Ăn Quan (ô dân hoặc ô quan).
struct Pit: Codable, Equatable, Hashable, Identifiable, Sendable {
    let index: Int
    let isQuan: Bool
    var danCount: Int
    var hasQuan: Bool

    var id: Int { index }

    /// Ô có hoàn toàn trống (không còn cả quân Quan lẫn quân Dân) hay không.
    var isEmpty: Bool {
        danCount == 0 && !hasQuan
    }

    /// Tổng số viên vật lý đang nằm trong ô (gồm cả quân Quan nếu còn).
    var physicalStoneCount: Int {
        danCount + (hasQuan ? 1 : 0)
    }

    /// Tổng điểm quy đổi hiện có trong ô.
    func pointValue(rules: GameRules) -> Int {
        danCount + (hasQuan ? rules.quanValue : 0)
    }

    /// Chủ sở hữu ô dân (nil nếu là ô Quan).
    var owner: Player? {
        if (0...4).contains(index) { return .bottom }
        if (6...10).contains(index) { return .top }
        return nil
    }

    static let rightQuanIndex = 5
    static let leftQuanIndex = 11

    static func isQuanIndex(_ index: Int) -> Bool {
        index == rightQuanIndex || index == leftQuanIndex
    }
}
