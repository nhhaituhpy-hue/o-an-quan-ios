import SwiftUI

/// Bảng tổng kết ván đấu dạng cuộn giấy sắc phong dân gian:
/// - Hiển thị chi tiết Quan, Dân (đã gồm quân thu từ ruộng mỗi nhà), quyết toán nợ vay, tổng điểm ròng.
/// - Hiển thị rõ quyết toán **Bán / Cầm / Chuộc ruộng** cho ván kế tiếp và phát hiện **Thắng/Thua chung cuộc** khi mất sạch 5 ô ruộng hoặc nợ ≥ 25 dân!
struct GameOverOverlayView: View {
    @ObservedObject var viewModel: GameViewModel
    let onReturnHome: () -> Void

    private var state: BoardState { viewModel.boardState }
    private var rules: GameRules { viewModel.rules }
    private var settlement: RoundLandSettlement {
        state.computeNextRoundSettlement(rules: rules)
    }

    private var headlineText: String {
        if let grandWinner = settlement.matchWinner {
            if case .vsAI = viewModel.mode {
                return grandWinner == .bottom ? "ĐẠI THẮNG CHUNG CUỘC!" : "THUA CHUNG CUỘC!"
            }
            return "\(viewModel.playerName(for: grandWinner).uppercased()) THẮNG CHUNG CUỘC!"
        }
        if let winner = state.winner {
            if case .vsAI = viewModel.mode {
                return winner == .bottom ? "CHIẾN THẮNG VÁN \(viewModel.roundNumber)!" : "MÁY THẮNG VÁN \(viewModel.roundNumber)!"
            }
            return "\(viewModel.playerName(for: winner).uppercased()) THẮNG VÁN \(viewModel.roundNumber)!"
        }
        return "HÒA NHAU VÁN \(viewModel.roundNumber)!"
    }

    private var subtitleText: String {
        if let reason = settlement.bankruptcyReason {
            return reason
        }
        if let winner = state.winner {
            let diff = abs(state.netScore(for: .bottom, rules: rules) - state.netScore(for: .top, rules: rules))
            return "Hết 2 ô Quan • Ruộng ai nấy thu • Hơn \(diff) điểm sau \(state.turnCount) lượt"
        }
        return "Hết 2 ô Quan • Bất phân thắng bại sau \(state.turnCount) lượt"
    }

    private var landSettlementNote: String {
        if let grandWinner = settlement.matchWinner {
            return "🏆 \(viewModel.playerName(for: grandWinner)) thu trọn toàn bộ 10/10 ô ruộng sau \(viewModel.roundNumber) ván đấu!"
        }

        let bName = viewModel.playerName(for: .bottom)
        let tName = viewModel.playerName(for: .top)
        let delta = settlement.netPitsTransferredToBottom
        let returned = settlement.returnedPitsCount
        let sold = settlement.newlySoldPitsCount

        var parts: [String] = []
        if delta > 0 {
            if returned > 0 && sold > 0 {
                parts.append("\(tName) trả lại \(returned) ô và bán thêm \(sold) ô cho \(bName)")
            } else if returned > 0 {
                parts.append("\(tName) trả lại \(returned) ô ruộng cho \(bName)")
            } else {
                parts.append("\(tName) cầm/bán \(sold) ô ruộng cho \(bName)")
            }
        } else if delta < 0 {
            if returned > 0 && sold > 0 {
                parts.append("\(bName) trả lại \(returned) ô và bán thêm \(sold) ô cho \(tName)")
            } else if returned > 0 {
                parts.append("\(bName) trả lại \(returned) ô ruộng cho \(tName)")
            } else {
                parts.append("\(bName) cầm/bán \(sold) ô ruộng cho \(tName)")
            }
        } else {
            parts.append("Giữ nguyên số ô ruộng hiện tại")
        }

        parts.append("Sang Ván \(viewModel.roundNumber + 1): \(bName) \(settlement.bottomOwnedCount) ô – \(tName) \(settlement.topOwnedCount) ô")

        if settlement.carriedBottomDebt > 0 {
            parts.append("\(bName) nợ lẻ \(settlement.carriedBottomDebt) dân")
        } else if settlement.carriedTopDebt > 0 {
            parts.append("\(tName) nợ lẻ \(settlement.carriedTopDebt) dân")
        }

        return parts.joined(separator: " • ") + "."
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.66)
                    .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        // Tiêu đề sắc phong
                        VStack(spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: settlement.isMatchOver ? "trophy.fill" : (state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill"))
                                    .foregroundStyle(FolkTheme.lacquerRed)
                                Text(headlineText)
                                    .font(.system(size: settlement.isMatchOver ? 23 : 21, weight: .black, design: .serif))
                                    .foregroundStyle(FolkTheme.lacquerRed)
                                    .multilineTextAlignment(.center)
                                Image(systemName: settlement.isMatchOver ? "trophy.fill" : (state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill"))
                                    .foregroundStyle(FolkTheme.lacquerRed)
                            }
                            Text(subtitleText)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(FolkTheme.subtleInk)
                                .multilineTextAlignment(.center)
                        }

                        // Bảng chi tiết điểm 2 bên
                        HStack(spacing: 12) {
                            scoreCard(for: .bottom, nextOwnedPits: settlement.bottomOwnedCount)
                            scoreCard(for: .top, nextOwnedPits: settlement.topOwnedCount)
                        }

                        // Hộp quyết toán Cầm / Bán / Chuộc ruộng
                        HStack(spacing: 8) {
                            Image(systemName: settlement.isMatchOver ? "flag.checkered.2.crossed" : "map.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FolkTheme.lacquerRed)
                            Text(landSettlementNote)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(FolkTheme.inkBrown)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(settlement.isMatchOver ? FolkTheme.lacquerRed.opacity(0.14) : FolkTheme.warmGold.opacity(0.18))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            settlement.isMatchOver ? FolkTheme.lacquerRed.opacity(0.55) : FolkTheme.warmGold.opacity(0.55),
                                            lineWidth: 1.1
                                        )
                                )
                        )

                        // Nút hành động
                        HStack(spacing: 10) {
                            Button {
                                SoundManager.shared.play(.uiTap, volume: 0.65)
                                onReturnHome()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "house.fill")
                                    Text("Menu")
                                }
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FolkTheme.parchment)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                            }
                            .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                            if settlement.isMatchOver {
                                Button {
                                    viewModel.restartGame()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.counterclockwise")
                                        Text("Đấu trận mới (Reset 5–5 ruộng)")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FolkTheme.brightGold)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                            } else {
                                Button {
                                    viewModel.restartGame()
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "arrow.counterclockwise")
                                        Text("Đấu mới từ đầu")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FolkTheme.parchment)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                                Button {
                                    viewModel.startNextRoundWithBorrowing()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "play.fill")
                                        Text("Ván \(viewModel.roundNumber + 1) (Bán/Chuộc ruộng)")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FolkTheme.brightGold)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 600)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(FolkTheme.parchmentGradient)
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 3)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(FolkTheme.lacquerRed.opacity(0.35), lineWidth: 1.2)
                                    .padding(6)
                            )
                            .shadow(color: Color.black.opacity(0.6), radius: 24, y: 12)
                    )
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .frame(minHeight: geo.size.height, alignment: .center)
                }
            }
        }
    }

    private func scoreCard(for player: Player, nextOwnedPits: Int) -> some View {
        let isWinner = (settlement.matchWinner ?? state.winner) == player
        let quanCount = state.capturedQuan(for: player)
        let danCount = state.capturedDan(for: player)
        let debtOut = state.debtOwed(by: player)
        let debtIn = state.debtOwed(by: player.opponent)
        let finalScore = state.netScore(for: player, rules: rules)
        let roundsWon = (player == .bottom) ? viewModel.bottomRoundsWon : viewModel.topRoundsWon

        return VStack(spacing: 6) {
            HStack(spacing: 4) {
                if isWinner {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(FolkTheme.lacquerRed)
                }
                Text(viewModel.playerName(for: player))
                    .font(.system(size: 14, weight: .bold, design: .serif))
                    .foregroundStyle(FolkTheme.inkBrown)
                    .lineLimit(1)
                if roundsWon > 0 {
                    Text("(\(roundsWon) thắng)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(FolkTheme.lacquerRed)
                }
            }

            Divider().overlay(FolkTheme.warmGold.opacity(0.5))

            VStack(spacing: 3) {
                detailRow("Quân Quan", "\(quanCount) × \(rules.quanValue)đ")
                detailRow("Quân Dân & Thu ruộng", "\(danCount) điểm")
                if debtOut > 0 {
                    detailRow("Trả nợ vay", "-\(debtOut) điểm", accent: FolkTheme.lacquerRed)
                }
                if debtIn > 0 {
                    detailRow("Thu nợ cho vay", "+\(debtIn) điểm", accent: FolkTheme.bambooGreen)
                }
                detailRow(
                    "Ruộng sau ván",
                    "\(nextOwnedPits) / 10 ô",
                    accent: nextOwnedPits == 0 ? FolkTheme.lacquerRed : (nextOwnedPits > 5 ? FolkTheme.bambooGreen : FolkTheme.inkBrown)
                )
            }

            Divider().overlay(FolkTheme.warmGold.opacity(0.5))

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(finalScore)")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundStyle(isWinner ? FolkTheme.lacquerRed : FolkTheme.inkBrown)
                Text("điểm")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FolkTheme.subtleInk)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isWinner ? FolkTheme.brightGold.opacity(0.24) : Color.white.opacity(0.45))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isWinner ? FolkTheme.lacquerRed.opacity(0.65) : FolkTheme.warmGold.opacity(0.45),
                            lineWidth: isWinner ? 1.8 : 1.0
                        )
                )
        )
    }

    private func detailRow(_ label: String, _ value: String, accent: Color = FolkTheme.inkBrown) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(FolkTheme.subtleInk)
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
        }
    }
}
