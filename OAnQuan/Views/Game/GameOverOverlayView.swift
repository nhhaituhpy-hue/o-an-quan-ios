import SwiftUI

/// Bảng tổng kết ván đấu dạng cuộn giấy sắc phong dân gian:
/// Hiển thị chi tiết số Quan, số Dân, thanh toán nợ vay và tổng điểm ròng hai bên.
struct GameOverOverlayView: View {
    @ObservedObject var viewModel: GameViewModel
    let onReturnHome: () -> Void

    private var state: BoardState { viewModel.boardState }
    private var rules: GameRules { viewModel.rules }

    private var headlineText: String {
        if let winner = state.winner {
            if case .vsAI = viewModel.mode {
                return winner == .bottom ? "CHIẾN THẮNG!" : "MÁY THẮNG RỒI!"
            }
            return "\(viewModel.playerName(for: winner).uppercased()) THẮNG!"
        }
        return "HÒA NHAU!"
    }

    private var subtitleText: String {
        if let winner = state.winner {
            let diff = abs(state.netScore(for: .bottom, rules: rules) - state.netScore(for: .top, rules: rules))
            return "\(viewModel.playerName(for: winner)) hơn \(diff) điểm sau \(state.turnCount) lượt đi"
        }
        return "Bất phân thắng bại sau \(state.turnCount) lượt đi"
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                // Tiêu đề sắc phong
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill")
                            .foregroundStyle(FolkTheme.lacquerRed)
                        Text(headlineText)
                            .font(.system(size: 24, weight: .black, design: .serif))
                            .foregroundStyle(FolkTheme.lacquerRed)
                        Image(systemName: state.winner == .top && viewModel.mode.isVsAI ? "sparkles" : "crown.fill")
                            .foregroundStyle(FolkTheme.lacquerRed)
                    }
                    Text(subtitleText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FolkTheme.subtleInk)
                }

                // Bảng chi tiết điểm 2 bên
                HStack(spacing: 12) {
                    scoreCard(for: .bottom)
                    scoreCard(for: .top)
                }

                // Nút hành động
                HStack(spacing: 12) {
                    Button {
                        SoundManager.shared.play(.uiTap, volume: 0.65)
                        onReturnHome()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "house.fill")
                            Text("Màn hình chính")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FolkTheme.parchment)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                    Button {
                        viewModel.restartGame()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Chơi ván mới")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FolkTheme.brightGold)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 540)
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
            .padding(.horizontal, 24)
        }
    }

    private func scoreCard(for player: Player) -> some View {
        let isWinner = state.winner == player
        let quanCount = state.capturedQuan(for: player)
        let danCount = state.capturedDan(for: player)
        let debtOut = state.debtOwed(by: player)
        let debtIn = state.debtOwed(by: player.opponent)
        let finalScore = state.netScore(for: player, rules: rules)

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
            }

            Divider().overlay(FolkTheme.warmGold.opacity(0.5))

            VStack(spacing: 3) {
                detailRow("Quân Quan", "\(quanCount) × \(rules.quanValue)đ")
                detailRow("Quân Dân", "\(danCount) điểm")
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
        .padding(12)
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
