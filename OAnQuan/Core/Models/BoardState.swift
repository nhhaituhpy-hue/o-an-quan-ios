import Foundation

/// Kết quả quyết toán Bán ruộng / Cầm ruộng / Chuộc ruộng sau khi kết thúc một ván.
struct RoundLandSettlement: Equatable, Sendable {
    /// Chủ sở hữu mới cho từng ô dân (0...4, 6...10) ở ván kế tiếp.
    let nextPitOwners: [Int: Player]

    /// Số ô ruộng mỗi bên sở hữu ở ván kế tiếp (tổng luôn = 10).
    let bottomOwnedCount: Int
    let topOwnedCount: Int

    /// Số ô ruộng vừa đổi chủ trong lần quyết toán này (dương = bottom nhận thêm từ top; âm = top nhận thêm từ bottom).
    let netPitsTransferredToBottom: Int

    /// Tách bạch rõ trong số ô vừa chuyển: bao nhiêu ô là TRẢ LẠI ruộng cũ cho chủ gốc, và bao nhiêu ô là BÁN MỚI từ ruộng gốc.
    let returnedPitsCount: Int
    let newlySoldPitsCount: Int

    /// Số dân nợ lẻ (< 5) mang sang ván sau sau khi đã quy đổi bội số 5 dân thành ô ruộng.
    let carriedBottomDebt: Int
    let carriedTopDebt: Int

    /// Chỉ thắng/thua chung cuộc khi một bên thực sự mất sạch toàn bộ ô ruộng (còn 0/10 ô)!
    let matchWinner: Player?

    /// Lý do thắng chung cuộc (nếu có).
    let bankruptcyReason: String?

    var isMatchOver: Bool {
        matchWinner != nil
    }
}

/// Trạng thái toàn bộ ván chơi tại một thời điểm (bất biến / value-type hỗ trợ Undo, Bán ruộng & AI tìm kiếm cực nhanh).
struct BoardState: Codable, Equatable, Hashable, Sendable {
    /// 12 ô xếp theo vòng:
    /// - 0...4: hàng dưới (mặc định của `.bottom`, có thể bị bán sang `.top`)
    /// - 5: ô Quan phải
    /// - 6...10: hàng trên (mặc định của `.top`, có thể bị bán sang `.bottom`)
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

    /// Số quân dân mà người chơi `.bottom` đang nợ `.top`.
    var bottomDebtToTop: Int = 0
    /// Số quân dân mà người chơi `.top` đang nợ `.bottom`.
    var topDebtToBottom: Int = 0

    /// Số lượt đã đi trong ván.
    var turnCount: Int = 0

    /// Đánh dấu ván đã kết thúc hay chưa.
    var isGameOver: Bool = false

    /// Người thắng ván hiện tại (nil nếu đang chơi hoặc hòa).
    var winner: Player? = nil

    /// Khởi tạo bàn cờ mới theo luật chơi (hỗ trợ giữ quyền sở hữu ruộng đã bán/mua & khoản nợ lẻ từ ván trước).
    static func initial(
        rules: GameRules = .standard,
        startingPlayer: Player = .bottom,
        carriedBottomDebt: Int = 0,
        carriedTopDebt: Int = 0,
        pitOwners: [Int: Player]? = nil
    ) -> BoardState {
        let pits = (0..<12).map { index in
            let isQuan = Pit.isQuanIndex(index)
            let assignedOwner: Player? = isQuan ? nil : (pitOwners?[index] ?? Pit.defaultHomeSide(for: index))
            return Pit(
                index: index,
                isQuan: isQuan,
                danCount: isQuan ? 0 : rules.initialDanPerPit,
                hasQuan: isQuan,
                owner: assignedOwner
            )
        }
        return BoardState(
            pits: pits,
            currentTurn: startingPlayer,
            bottomDebtToTop: max(0, carriedBottomDebt),
            topDebtToBottom: max(0, carriedTopDebt)
        )
    }

    // MARK: - Quyền sở hữu ruộng (hỗ trợ Cầm / Bán ruộng)

    /// Danh sách các ô dân hiện thuộc quyền sở hữu của `player`.
    func ownedDanPitIndices(for player: Player) -> [Int] {
        pits.compactMap { pit in
            (!pit.isQuan && pit.owner == player) ? pit.index : nil
        }
    }

    func ownedPitCount(for player: Player) -> Int {
        ownedDanPitIndices(for: player).count
    }

    func ownsPit(_ index: Int, by player: Player) -> Bool {
        guard pits.indices.contains(index), !pits[index].isQuan else { return false }
        return pits[index].owner == player
    }

    var currentPitOwnersMap: [Int: Player] {
        var map: [Int: Player] = [:]
        for pit in pits where !pit.isQuan {
            if let owner = pit.owner {
                map[pit.index] = owner
            }
        }
        return map
    }

    // MARK: - Helpers điểm & quân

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

    /// Tổng số quân dân đang nằm trên tất cả các ô ruộng thuộc sở hữu của người chơi.
    func danOnSide(for player: Player) -> Int {
        ownedDanPitIndices(for: player).reduce(0) { $0 + pits[$1].danCount }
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

    // MARK: - Quyết toán Cầm / Bán ruộng & Chuộc ruộng sang ván sau

    /// Tính toán quyết toán ruộng & nợ khi kết thúc ván theo luật "Hết quan, tàn dân, thu quân, bán ruộng":
    /// - Tổng điểm toàn bàn = `50 + 2 × quanValue` (70 điểm với Quan = 10đ).
    /// - Mức điểm giữ nguyên toàn bộ số ô ruộng đang có của mỗi bên = `số ô đang sở hữu × 5 + quanValue`
    ///   (5–5 → 35đ/nhà; 7–3 → 45đ và 25đ; tổng 2 ngưỡng luôn bằng đúng 70đ).
    /// - Bên có điểm thấp hơn ngưỡng giữ ruộng sẽ hụt `S = ngưỡng - điểm`:
    ///   + Cứ mỗi **5 dân hụt** chuyển **1 ô ruộng** sang đối phương: **ưu tiên trả lại các ô đã mua của đối phương trước**,
    ///     sau khi trả hết mới bán tiếp sang các ô ruộng gốc của mình! Phần lẻ (`S % 5`) ghi nợ sang ván sau.
    ///   + **Chỉ thua chung cuộc khi mất sạch toàn bộ số ô ruộng đang nắm giữ (còn 0/10 ô, tức `S ≥ số ô đang có × 5`)!**
    ///     (Ví dụ: đang giữ 7 ô mà thua đậm hụt 33 dân → trả lại 2 ô + bán thêm 4 ô → vẫn còn 1 ô & nợ lẻ 3 dân, chưa thua chung cuộc!)
    func computeNextRoundSettlement(rules: GameRules) -> RoundLandSettlement {
        let pitCost = max(1, rules.initialDanPerPit) // 5 dân / ô ruộng

        let bottomOwned = ownedPitCount(for: .bottom)
        let topOwned = ownedPitCount(for: .top)

        let bottomFinal = netScore(for: .bottom, rules: rules)
        let topFinal = netScore(for: .top, rules: rules)

        // Ngưỡng hòa vốn bày lại bàn mới (1 quân Quan + 5 dân cho mỗi ô ruộng hiện đang sở hữu)
        let bottomBaseline = bottomOwned * pitCost + rules.quanValue
        let topBaseline = topOwned * pitCost + rules.quanValue

        var owners = currentPitOwnersMap
        var newBottomOwned = bottomOwned
        var newTopOwned = topOwned
        var carriedBottomDebt = 0
        var carriedTopDebt = 0
        var netTransferredToBottom = 0
        var returnedCount = 0
        var newlySoldCount = 0
        var matchWinner: Player? = nil
        var bankruptcyReason: String? = nil

        if bottomFinal < bottomBaseline {
            let shortage = bottomBaseline - bottomFinal
            let maxLosingCost = bottomOwned * pitCost
            if shortage >= maxLosingCost {
                // Bottom mất sạch toàn bộ số ô ruộng đang có (0/10 ô) -> Top thắng chung cuộc!
                let transfer = transferPits(from: .bottom, to: .top, count: bottomOwned, owners: &owners)
                returnedCount = transfer.returned
                newlySoldCount = transfer.newlySold
                netTransferredToBottom = -transfer.total
                newBottomOwned = 0
                newTopOwned = 10
                matchWinner = .top
                bankruptcyReason = "Hụt \(shortage) dân — Mất sạch toàn bộ \(bottomOwned) ô ruộng còn lại!"
            } else {
                let pitsToTransfer = min(bottomOwned, shortage / pitCost)
                let remainderDebt = shortage % pitCost
                let transfer = transferPits(from: .bottom, to: .top, count: pitsToTransfer, owners: &owners)
                returnedCount = transfer.returned
                newlySoldCount = transfer.newlySold
                netTransferredToBottom = -transfer.total
                newBottomOwned = bottomOwned - transfer.total
                newTopOwned = topOwned + transfer.total
                carriedBottomDebt = remainderDebt
            }
        } else if topFinal < topBaseline {
            let shortage = topBaseline - topFinal
            let maxLosingCost = topOwned * pitCost
            if shortage >= maxLosingCost {
                // Top mất sạch toàn bộ số ô ruộng đang có (0/10 ô) -> Bottom thắng chung cuộc!
                let transfer = transferPits(from: .top, to: .bottom, count: topOwned, owners: &owners)
                returnedCount = transfer.returned
                newlySoldCount = transfer.newlySold
                netTransferredToBottom = transfer.total
                newTopOwned = 0
                newBottomOwned = 10
                matchWinner = .bottom
                bankruptcyReason = "Đối thủ hụt \(shortage) dân — Thu trọn toàn bộ \(topOwned) ô ruộng còn lại!"
            } else {
                let pitsToTransfer = min(topOwned, shortage / pitCost)
                let remainderDebt = shortage % pitCost
                let transfer = transferPits(from: .top, to: .bottom, count: pitsToTransfer, owners: &owners)
                returnedCount = transfer.returned
                newlySoldCount = transfer.newlySold
                netTransferredToBottom = transfer.total
                newTopOwned = topOwned - transfer.total
                newBottomOwned = bottomOwned + transfer.total
                carriedTopDebt = remainderDebt
            }
        }

        return RoundLandSettlement(
            nextPitOwners: owners,
            bottomOwnedCount: newBottomOwned,
            topOwnedCount: newTopOwned,
            netPitsTransferredToBottom: netTransferredToBottom,
            returnedPitsCount: returnedCount,
            newlySoldPitsCount: newlySoldCount,
            carriedBottomDebt: carriedBottomDebt,
            carriedTopDebt: carriedTopDebt,
            matchWinner: matchWinner,
            bankruptcyReason: bankruptcyReason
        )
    }

    /// Chuyển `count` ô ruộng từ `seller` sang `buyer`:
    /// Ưu tiên trả lại các ô vốn thuộc `buyer` trước (`returned`), sau đó mới bán các ô gốc của `seller` (`newlySold`).
    private func transferPits(
        from seller: Player,
        to buyer: Player,
        count: Int,
        owners: inout [Int: Player]
    ) -> (total: Int, returned: Int, newlySold: Int) {
        guard count > 0 else { return (0, 0, 0) }
        let buyerOriginals = buyer.danPitIndices.filter { owners[$0] == seller }
        let sellerOriginals: [Int] = (seller == .bottom ? [4, 3, 2, 1, 0] : [6, 7, 8, 9, 10])
            .filter { owners[$0] == seller }

        var remaining = count
        var returned = 0
        for idx in buyerOriginals where remaining > 0 {
            owners[idx] = buyer
            returned += 1
            remaining -= 1
        }

        var newlySold = 0
        for idx in sellerOriginals where remaining > 0 {
            owners[idx] = buyer
            newlySold += 1
            remaining -= 1
        }

        return (returned + newlySold, returned, newlySold)
    }
}
