import Foundation

/// Trạng thái toàn bộ ván chơi tại một thời điểm (bất biến / value-type để hỗ trợ Undo & AI tìm kiếm cực nhanh).
struct BoardState: Codable, Equatable, Hashable, Sendable {
    /// 12 ô xếp theo vòng:
    /// - 0...4: ô dân của `.bottom` (trái -> phải)
    /// - 5: ô Quan phải
    /// - 6...10: ô dân của `.top` (phải -> trái)
    /// - 11: ô Quan trái
    var pits: [Pit]

    /// Lượt của người chơi hiện tại.
    var currentTurn: Player

    /// Số quân dân hiện có trong giỏ của mỗi người.
    var bottomCapturedDan: Int = 0
    var topCapturedDan: Int = 0

    /// Số quân Quan mỗi người đã ăn được (0...2).
    var bottomCapturedQuan: Int = 0
    var topCapturedQuan: Int = 0

    /// Số quân dân mà người chơi `.bottom` đang nợ `.top` (do vay khi hết dân rải lại).
    var bottomDebtToTop: Int = 0
    /// Số quân dân mà người chơi `.top` đang nợ `.bottom`.
    var topDebtToBottom: Int = 0

    /// Số lượt đã đi trong ván.
    var turnCount: Int = 0

    /// Đánh dấu ván đã kết thúc hay chưa.
    var isGameOver: Bool = false

    /// Người thắng cuộc (nil nếu đang chơi hoặc hòa).
    var winner: Player? = nil

    /// Khởi tạo bàn cờ mới theo luật chơi (có thể mang theo khoản vay quân từ ván trước nếu chơi nhiều ván liên tiếp).
    static func initial(
        rules: GameRules = .standard,
        startingPlayer: Player = .bottom,
        carriedBottomDebt: Int = 0,
        carriedTopDebt: Int = 0
    ) -> BoardState {
        let pits = (0..<12).map { index in
            let isQuan = Pit.isQuanIndex(index)
            return Pit(
                index: index,
                isQuan: isQuan,
                danCount: isQuan ? 0 : rules.initialDanPerPit,
                hasQuan: isQuan
            )
        }
        return BoardState(
            pits: pits,
            currentTurn: startingPlayer,
            bottomDebtToTop: max(0, carriedBottomDebt),
            topDebtToBottom: max(0, carriedTopDebt)
        )
    }

    /// Tính khoản vay khi sang ván mới theo luật truyền thống:
    /// Mỗi bên cần `5 × initialDanPerPit` (25 điểm) để xếp đủ 5 ô ruộng nhà mình.
    /// Nếu ai kết thúc ván với tổng điểm ròng < 25, người đó thiếu bao nhiêu sẽ vay của đối thủ bấy nhiêu sang ván sau.
    func nextRoundCarryOverDebt(rules: GameRules) -> (bottomDebt: Int, topDebt: Int) {
        let requiredToSetup = rules.initialDanPerPit * 5
        let bottomFinal = netScore(for: .bottom, rules: rules)
        let topFinal = netScore(for: .top, rules: rules)

        let bottomShortage = max(0, requiredToSetup - bottomFinal)
        let topShortage = max(0, requiredToSetup - topFinal)
        return (bottomShortage, topShortage)
    }

    // MARK: - Helpers cho từng người chơi

    func capturedDan(for player: Player) -> Int {
        player == .bottom ? bottomCapturedDan : topCapturedDan
    }

    func capturedQuan(for player: Player) -> Int {
        player == .bottom ? bottomCapturedQuan : topCapturedQuan
    }

    func debtOwed(by player: Player) -> Int {
        player == .bottom ? bottomDebtToTop : topDebtToBottom
    }

    /// Điểm ròng hiện tại (đã trừ nợ vay và cộng phần đối phương nợ mình).
    func netScore(for player: Player, rules: GameRules) -> Int {
        let raw = capturedDan(for: player) + capturedQuan(for: player) * rules.quanValue
        let owed = debtOwed(by: player)
        let receivable = debtOwed(by: player.opponent)
        return raw - owed + receivable
    }

    /// Điểm thô trong giỏ (chưa quyết toán nợ vay).
    func rawBasketScore(for player: Player, rules: GameRules) -> Int {
        capturedDan(for: player) + capturedQuan(for: player) * rules.quanValue
    }

    /// Tổng số quân dân đang nằm trên 5 ô sân của người chơi.
    func danOnSide(for player: Player) -> Int {
        player.danPitIndices.reduce(0) { $0 + pits[$1].danCount }
    }

    /// Hai ô Quan đã hoàn toàn trống (hết cả quân Quan lẫn quân dân trong ô Quan).
    var areBothQuansEmpty: Bool {
        pits[Pit.rightQuanIndex].isEmpty && pits[Pit.leftQuanIndex].isEmpty
    }

    /// Hai quân Quan lớn đều đã bị ăn.
    var areBothQuanPiecesCaptured: Bool {
        !pits[Pit.rightQuanIndex].hasQuan && !pits[Pit.leftQuanIndex].hasQuan
    }

    /// Số quân Quan còn lại trên bàn.
    var remainingQuansOnBoard: Int {
        (pits[Pit.rightQuanIndex].hasQuan ? 1 : 0) + (pits[Pit.leftQuanIndex].hasQuan ? 1 : 0)
    }

    mutating func addCaptured(dan: Int, quan: Bool, to player: Player) {
        if player == .bottom {
            bottomCapturedDan += dan
            if quan { bottomCapturedQuan += 1 }
        } else {
            topCapturedDan += dan
            if quan { topCapturedQuan += 1 }
        }
    }

    mutating func removeDan(_ count: Int, from player: Player) {
        if player == .bottom {
            bottomCapturedDan = max(0, bottomCapturedDan - count)
        } else {
            topCapturedDan = max(0, topCapturedDan - count)
        }
    }

    mutating func addDebt(_ count: Int, debtor: Player) {
        if debtor == .bottom {
            bottomDebtToTop += count
        } else {
            topDebtToBottom += count
        }
    }
}
