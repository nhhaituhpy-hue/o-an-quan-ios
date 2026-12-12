import SwiftUI

/// Bàn cờ Ô Ăn Quan gỗ chạm khắc nguyên khối gồm 2 ô Quan bán nguyệt hai đầu và 10 ô Dân chia 2 hàng ở giữa.
struct BoardView: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        GeometryReader { geo in
            let boardWidth = geo.size.width
            let boardHeight = geo.size.height
            let framePadding = max(10, min(16, boardHeight * 0.065))
            let innerSpacing = max(7, min(12, boardHeight * 0.045))
            let quanWidth = max(68, min(126, (boardWidth - framePadding * 2) * 0.145))

            ZStack {
                // Khung gỗ vân mít/gụ có bề mặt texture và viền vàng đồng truyền thống
                RoundedRectangle(cornerRadius: min(34, boardHeight * 0.17), style: .continuous)
                    .fill(FolkTheme.darkWood)
                    .overlay(
                        Image("wood_texture")
                            .resizable()
                            .scaledToFill()
                            .opacity(0.88)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: min(34, boardHeight * 0.17), style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.08),
                                        Color.clear,
                                        Color.black.opacity(0.32)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: min(34, boardHeight * 0.17), style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: min(34, boardHeight * 0.17), style: .continuous)
                            .strokeBorder(FolkTheme.goldBorderGradient, lineWidth: 2.5)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: min(30, boardHeight * 0.15), style: .continuous)
                            .strokeBorder(FolkTheme.warmGold.opacity(0.32), lineWidth: 1.0)
                            .padding(5)
                    )
                    .drawingGroup()
                    .shadow(color: Color.black.opacity(0.50), radius: 12, x: 0, y: 8)

                // Bố cục 12 ô chuẩn Ô Ăn Quan: [Quan Trái 11] | [Hàng trên 10..6 / Hàng dưới 0..4] | [Quan Phải 5]
                HStack(spacing: innerSpacing) {
                    // Ô Quan Trái (index 11)
                    QuanPitView(
                        pit: viewModel.boardState.pits[Pit.leftQuanIndex],
                        isLeftSide: true,
                        isActiveStep: viewModel.activePitIndex == Pit.leftQuanIndex,
                        isImpactStep: viewModel.impactPitIndex == Pit.leftQuanIndex,
                        isEmptyHighlight: viewModel.highlightedEmptyPitIndex == Pit.leftQuanIndex,
                        isCaptureHighlight: viewModel.highlightedCapturePitIndex == Pit.leftQuanIndex,
                        isPreviewStep: viewModel.previewPitIndices.contains(Pit.leftQuanIndex),
                        rules: viewModel.rules
                    )
                    .frame(width: quanWidth)

                    // 10 Ô Dân chia 2 hàng (Hàng trên: 10, 9, 8, 7, 6 | Hàng dưới: 0, 1, 2, 3, 4)
                    VStack(spacing: innerSpacing) {
                        danRow(indices: Player.top.visualDanPitIndices)
                        // Đường chỉ vàng phân ranh hai bên sân chơi
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.clear, FolkTheme.warmGold.opacity(0.45), Color.clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(height: 1.2)
                            .padding(.horizontal, 6)
                        danRow(indices: Player.bottom.visualDanPitIndices)
                    }

                    // Ô Quan Phải (index 5)
                    QuanPitView(
                        pit: viewModel.boardState.pits[Pit.rightQuanIndex],
                        isLeftSide: false,
                        isActiveStep: viewModel.activePitIndex == Pit.rightQuanIndex,
                        isImpactStep: viewModel.impactPitIndex == Pit.rightQuanIndex,
                        isEmptyHighlight: viewModel.highlightedEmptyPitIndex == Pit.rightQuanIndex,
                        isCaptureHighlight: viewModel.highlightedCapturePitIndex == Pit.rightQuanIndex,
                        isPreviewStep: viewModel.previewPitIndices.contains(Pit.rightQuanIndex),
                        rules: viewModel.rules
                    )
                    .frame(width: quanWidth)
                }
                .padding(framePadding)
            }
        }
    }

    private func danRow(indices: [Int]) -> some View {
        HStack(spacing: 8) {
            ForEach(indices, id: \.self) { idx in
                let pit = viewModel.boardState.pits[idx]
                let isOwnedByActiveHuman = viewModel.canSelectPit(idx)
                let isSelected = viewModel.selectedPitIndex == idx
                let hintDir = (viewModel.hintMove?.pitIndex == idx) ? viewModel.hintMove?.direction : nil

                let soldTag: String? = pit.isSoldToOpponent
                    ? pit.owner.map { viewModel.shortOwnerTag(for: $0) }
                    : nil

                DanPitView(
                    pit: pit,
                    isOwnedByActiveHuman: isOwnedByActiveHuman,
                    isSelected: isSelected,
                    isActiveStep: viewModel.activePitIndex == idx,
                    isImpactStep: viewModel.impactPitIndex == idx,
                    isEmptyHighlight: viewModel.highlightedEmptyPitIndex == idx,
                    isCaptureHighlight: viewModel.highlightedCapturePitIndex == idx,
                    isPreviewStep: viewModel.previewPitIndices.contains(idx),
                    soldOwnerTag: soldTag,
                    hintDirection: hintDir,
                    onTap: {
                        viewModel.tapPit(idx)
                    },
                    onChooseDirection: { dir in
                        viewModel.commitMove(pitIndex: idx, direction: dir)
                    },
                    onHoverSwipeDirection: { dir in
                        viewModel.hoveredSwipeDirection = dir
                    }
                )
                .zIndex(isSelected ? 10 : 1)
            }
        }
    }
}
