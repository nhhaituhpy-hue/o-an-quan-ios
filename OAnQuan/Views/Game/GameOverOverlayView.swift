import SwiftUI

/// Bảng tổng kết ván đấu dạng cuộn giấy sắc phong dân gian:
/// - Hiển thị chi tiết số Quan, số Dân (đã gồm quân thu từ ruộng mỗi nhà), quyết toán nợ vay, tổng điểm ròng.
/// - Hiển thị rõ luật vay quân khi chơi tiếp sang ván sau (bên dưới 25 điểm vay phần thiếu sang ván kế tiếp).
struct GameOverOverlayView: View {
    @ObservedObject var viewModel: GameViewModel
    let onReturnHome: () -> Void

    private var state: BoardState { viewModel.boardState }
    private var rules: GameRules { viewModel.rules }

    private var headlineText: String {
        if let winner = state.winner {
            if case .vsAI = viewModel.mode {
                return winner == .bottom ? "CHIẾN THẮNG VÁN \(viewModel.roundNumber)!" : "MÁY THẮNG VÁN \(viewModel.roundNumber)!"
            }
            return "\(viewModel.playerName(for: winner).uppercased()) THẮNG!"
        }
        return "HÒA NHAU VÁN \(viewModel.roundNumber)!"
    }

    private var subtitleText: String {
        if let winner = state.winner {
            let diff = abs(state.netScore(for: .bottom, rules: rules) - state.netScore(for: .top, rules: rules))
            return "Hết 2 Quan • Ruộng nhà ai nhà nấy thu • Hơn \(diff) điểm sau \(state.turnCount) lượt"
        }
        return "Hết 2 Quan • Bất phân thắng bại sau \(state.turnCount) lượt"
    }

    private var nextRoundDebtNote: String {
        let required = rules.initialDanPerPit * 5
        let carry = state.nextRoundCarryOverDebt(rules: rules)
        if carry.bottomDebt > 0 {
            return "Sang Ván \(viewModel.roundNumber + 1): \(viewModel.playerName(for: .bottom)) thiếu \(carry.bottomDebt) dân để xếp đủ \(required) quân ruộng → vay đối thủ \(carry.bottomDebt) quân."
        } else if carry.topDebt > 0 {
            return "Sang Ván \(viewModel.roundNumber + 1): \(viewModel.playerName(for: .top)) thiếu \(carry.topDebt) dân để xếp đủ \(required) quân ruộng → vay đối thủ \(carry.topDebt) quân."
        } else {
            return "Sang Ván \(viewModel.roundNumber + 1): Cả hai bên đều đủ tối thiểu \(required) điểm xếp ruộng (không ai phải vay quân)."
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.64)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                // Tiêu đề sắc phong
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill")
                            .foregroundStyle(FolkTheme.lacquerRed)
                        Text(headlineText)
                            .font(.system(size: 22, weight: .black, design: .serif))
                            .foregroundStyle(FolkTheme.lacquerRed)
                        Image(systemName: state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill")
                            .foregroundStyle(FolkTheme.lacquerRed)
                    }
                    Text(subtitleText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FolkTheme.subtleInk)
                        .multilineTextAlignment(.center)
                }

                // Bảng chi tiết điểm 2 bên
                HStack(spacing: 12) {
                    scoreCard(for: .bottom)
                    scoreCard(for: .top)
                }

                // Ghi chú luật vay quân khi tiếp tục ván sau
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(FolkTheme.lacquerRed)
                    Text(nextRoundDebtNote)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(FolkTheme.inkBrown)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(FolkTheme.warmGold.opacity(0.18))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(FolkTheme.warmGold.opacity(0.55), lineWidth: 1)
                        )
                )

                // Nút hành động: Về Menu | Chơi mới từ đầu | Ván tiếp (Giữ nợ vay)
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

                    Button {
                        viewModel.restartGame()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Chơi mới từ đầu")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FolkTheme.parchment)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                    Button {
                        viewModel.startNextRoundWithBorrowing()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                            Text("Ván \(viewModel.roundNumber + 1) (Giữ nợ vay)")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .frame(maxWidth: 590)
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
        }
    }

    private func scoreCard(for player: Player) -> some View {
        let isWinner = state.winner == player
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
            }

            Divider().overlay(FolkTheme.warmGold.opacity(0.5))

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(finalScore)")
                    .font(.system(size: 26, weight: .black, design: .rounded))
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
