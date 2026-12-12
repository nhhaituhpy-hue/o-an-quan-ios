import Foundation

/// Trạng thái của một ô trên bàn Ô Ăn Quan (ô dân hoặc ô quan).
struct Pit: Codable, Equatable, Hashable, Identifiable, Sendable {
    let index: Int
    let isQuan: Bool
    var danCount: Int
    var hasQuan: Bool

    /// Chủ sở hữu hiện tại của ô dân (có thể chuyển sang đối phương khi Cầm / Bán ruộng!).
    /// Ô Quan luôn có `owner == nil`.
    var owner: Player?

    var id: Int { index }

    init(index: Int, isQuan: Bool, danCount: Int, hasQuan: Bool, owner: Player? = nil) {
        self.index = index
        self.isQuan = isQuan
        self.danCount = danCount
        self.hasQuan = hasQuan
        if isQuan {
            self.owner = nil
        } else {
            self.owner = owner ?? Self.defaultHomeSide(for: index)
        }
    }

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

    /// Hàng vật lý cố định trên bàn cờ (0...4 là hàng dưới `.bottom`, 6...10 là hàng trên `.top`).
    /// Dùng để tính hướng vuốt Trái/Phải trên màn hình không bị đảo khi ô đã bán cho đối phương.
    var homeSide: Player? {
        Self.defaultHomeSide(for: index)
    }

    /// Ô ruộng này hiện có đang bị bán/cầm cho đối phương hay không.
    var isSoldToOpponent: Bool {
        guard !isQuan, let home = homeSide, let currentOwner = owner else { return false }
        return home != currentOwner
    }

    static let rightQuanIndex = 5
    static let leftQuanIndex = 11

    static func isQuanIndex(_ index: Int) -> Bool {
        index == rightQuanIndex || index == leftQuanIndex
    }

    static func defaultHomeSide(for index: Int) -> Player? {
        if (0...4).contains(index) { return .bottom }
        if (6...10).contains(index) { return .top }
        return nil
    }
}
