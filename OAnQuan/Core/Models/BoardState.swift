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

    /// Số dân nợ lẻ (< 5) mang sang ván sau sau khi đã quy đổi bội số 5 dân thành ô ruộng.
    let carriedBottomDebt: Int
    let carriedTopDebt: Int

    /// Nếu một bên mất sạch cả 5 ô ruộng (còn 0 ô) hoặc nợ/thiếu từ 25 dân trở lên → Thắng/Thua chung cuộc!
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
    /// - Mỗi ô ruộng cần `initialDanPerPit` (5 dân) để bày cho ván sau.
    /// - Nếu cuối ván ai có điểm ròng < `số ô đang sở hữu × 5`:
    ///   + Cứ mỗi 5 dân thiếu phải **bán/cầm 1 ô ruộng** cho đối phương; phần lẻ (< 5 dân) ghi nợ sang ván sau.
    ///   + Nếu mất sạch 5 ô ruộng (còn 0 ô) hoặc tổng thiếu/nợ ≥ 25 dân → **Thua chung cuộc!**
    /// - Ngược lại, nếu bên đang bị cầm ruộng (`owned < 5`) thắng ván và có điểm dư, được **chuộc lại ruộng** (mỗi 5 điểm vượt đối phương chuộc 1 ô, tối đa về lại 5 ô).
    func computeNextRoundSettlement(rules: GameRules) -> RoundLandSettlement {
        let pitCost = max(1, rules.initialDanPerPit) // 5 dân / ô ruộng
        let bankruptcyDebtThreshold = pitCost * 5    // 25 dân (tương đương mất trắng 5 ô)

        let bottomOwned = ownedPitCount(for: .bottom)
        let topOwned = ownedPitCount(for: .top)

        let bottomFinal = netScore(for: .bottom, rules: rules)
        let topFinal = netScore(for: .top, rules: rules)

        let bottomNeeded = bottomOwned * pitCost
        let topNeeded = topOwned * pitCost

        var owners = currentPitOwnersMap
        var newBottomOwned = bottomOwned
        var newTopOwned = topOwned
        var carriedBottomDebt = 0
        var carriedTopDebt = 0
        var netTransferredToBottom = 0
        var matchWinner: Player? = nil
        var bankruptcyReason: String? = nil

        // Kiểm tra thua chung cuộc nếu nợ/thiếu vượt ngưỡng 25 dân hoặc mất hết toàn bộ ô ruộng đang có
        if bottomFinal < bottomNeeded {
            let shortage = bottomNeeded - bottomFinal
            if shortage >= bottomNeeded || shortage >= bankruptcyDebtThreshold {
                // Bottom mất trắng toàn bộ ô ruộng còn lại!
                for idx in ownedDanPitIndices(for: .bottom) {
                    owners[idx] = .top
                }
                netTransferredToBottom = -bottomOwned
                newBottomOwned = 0
                newTopOwned = 10
                matchWinner = .top
                bankruptcyReason = shortage >= bankruptcyDebtThreshold
                    ? "Thiếu/nợ \(shortage) dân (≥ \(bankruptcyDebtThreshold) dân) — Phá sản mất hết ruộng!"
                    : "Mất sạch toàn bộ số ô ruộng còn lại!"
            } else {
                let pitsToSell = min(bottomOwned, shortage / pitCost)
                let remainderDebt = shortage % pitCost
                let transferred = transferPits(from: .bottom, to: .top, count: pitsToSell, owners: &owners)
                netTransferredToBottom = -transferred
                newBottomOwned = bottomOwned - transferred
                newTopOwned = topOwned + transferred
                carriedBottomDebt = remainderDebt
                if newBottomOwned == 0 {
                    matchWinner = .top
                    bankruptcyReason = "Mất hết cả 5 ô ruộng!"
                }
            }
        } else if topFinal < topNeeded {
            let shortage = topNeeded - topFinal
            if shortage >= topNeeded || shortage >= bankruptcyDebtThreshold {
                for idx in ownedDanPitIndices(for: .top) {
                    owners[idx] = .bottom
                }
                netTransferredToBottom = topOwned
                newTopOwned = 0
                newBottomOwned = 10
                matchWinner = .bottom
                bankruptcyReason = shortage >= bankruptcyDebtThreshold
                    ? "Đối thủ thiếu/nợ \(shortage) dân (≥ \(bankruptcyDebtThreshold) dân) — Thu trọn 10 ô ruộng!"
                    : "Đối thủ mất sạch toàn bộ số ô ruộng còn lại!"
            } else {
                let pitsToSell = min(topOwned, shortage / pitCost)
                let remainderDebt = shortage % pitCost
                let transferred = transferPits(from: .top, to: .bottom, count: pitsToSell, owners: &owners)
                netTransferredToBottom = transferred
                newTopOwned = topOwned - transferred
                newBottomOwned = bottomOwned + transferred
                carriedTopDebt = remainderDebt
                if newTopOwned == 0 {
                    matchWinner = .bottom
                    bankruptcyReason = "Đối thủ mất hết cả 5 ô ruộng!"
                }
            }
        } else {
            // Không bên nào bị thiếu quân bày ruộng.
            // Xét trường hợp bên đang bị cầm ruộng (< 5 ô) thắng ngược ván này -> được Chuộc lại ruộng!
            if bottomOwned < 5 && bottomFinal > topFinal {
                let pawned = 5 - bottomOwned
                let winMargin = bottomFinal - topFinal
                let canRedeem = min(pawned, max(1, winMargin / pitCost))
                let redeemed = redeemPits(for: .bottom, from: .top, count: canRedeem, owners: &owners)
                netTransferredToBottom = redeemed
                newBottomOwned = bottomOwned + redeemed
                newTopOwned = topOwned - redeemed
            } else if topOwned < 5 && topFinal > bottomFinal {
                let pawned = 5 - topOwned
                let winMargin = topFinal - bottomFinal
                let canRedeem = min(pawned, max(1, winMargin / pitCost))
                let redeemed = redeemPits(for: .top, from: .bottom, count: canRedeem, owners: &owners)
                netTransferredToBottom = -redeemed
                newTopOwned = topOwned + redeemed
                newBottomOwned = bottomOwned - redeemed
            }
        }

        return RoundLandSettlement(
            nextPitOwners: owners,
            bottomOwnedCount: newBottomOwned,
            topOwnedCount: newTopOwned,
            netPitsTransferredToBottom: netTransferredToBottom,
            carriedBottomDebt: carriedBottomDebt,
            carriedTopDebt: carriedTopDebt,
            matchWinner: matchWinner,
            bankruptcyReason: bankruptcyReason
        )
    }

    /// Chuyển `count` ô ruộng từ `seller` sang `buyer`: ưu tiên trả lại ruộng đã mua trước, sau đó bán từ mép gần đối phương.
    private func transferPits(from seller: Player, to buyer: Player, count: Int, owners: inout [Int: Player]) -> Int {
        guard count > 0 else { return 0 }
        // Thứ tự bán tự nhiên: ưu tiên trả lại ô vốn của buyer trước, sau đó bán các ô gốc của seller từ phải sang trái
        let buyerOriginals = buyer.danPitIndices.filter { owners[$0] == seller }
        let sellerOriginals: [Int] = (seller == .bottom ? [4, 3, 2, 1, 0] : [6, 7, 8, 9, 10])
            .filter { owners[$0] == seller }
        let candidates = buyerOriginals + sellerOriginals

        var moved = 0
        for idx in candidates.prefix(count) {
            owners[idx] = buyer
            moved += 1
        }
        return moved
    }

    /// Chuộc lại `count` ô ruộng gốc của `redeemer` hiện đang do `holder` nắm giữ.
    private func redeemPits(for redeemer: Player, from holder: Player, count: Int, owners: inout [Int: Player]) -> Int {
        guard count > 0 else { return 0 }
        let pawnedOriginals = redeemer.danPitIndices.filter { owners[$0] == holder }
        var redeemed = 0
        for idx in pawnedOriginals.prefix(count) {
            owners[idx] = redeemer
            redeemed += 1
        }
        return redeemed
    }
}
