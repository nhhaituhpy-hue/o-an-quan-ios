import SwiftUI

/// Cẩm nang luật chơi Ô Ăn Quan truyền thống Việt Nam trình bày rõ ràng theo 4 phần trực quan.
struct RulesGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 0

    private let pages: [(title: String, icon: String, bullets: [String], tip: String)] = [
        (
            title: "1. Bàn chơi & Xếp quân",
            icon: "square.grid.3x2.fill",
            bullets: [
                "Bàn cờ gồm 10 ô dân (mỗi người sở hữu 5 ô phía mình) và 2 ô Quan hình bán nguyệt ở hai đầu.",
                "Khởi đầu ván đấu, mỗi ô dân có 5 quân dân (sỏi nhỏ), mỗi ô Quan đặt 1 quân Quan lớn.",
                "Theo luật chuẩn phổ biến, 1 quân Quan quy đổi bằng 10 điểm dân (có thể chỉnh thành 5 điểm trong Cài đặt)."
            ],
            tip: "Hai ô Quan là mục tiêu quan trọng nhất, nhưng đừng quên tích lũy quân dân ở các ô giữa!"
        ),
        (
            title: "2. Thao tác Bốc & Rải quân",
            icon: "hand.draw.fill",
            bullets: [
                "Đến lượt, chọn 1 ô dân bất kỳ bên sân mình có quân. Bạn có thể chạm ô rồi bấm mũi tên Trái/Phải, hoặc vuốt trực tiếp sang trái/phải ngay trên ô để rải luôn!",
                "Rải lần lượt từng viên sỏi vào các ô kế tiếp theo chiều đã chọn (đi qua cả 2 ô Quan).",
                "Sau khi thả viên cuối cùng, nếu ô ngay kế tiếp là ô dân có quân thì tiếp tục bốc ô đó để rải nối tiếp!"
            ],
            tip: "Nếu ô kế tiếp là ô Quan đang có quân thì không được bốc rải tiếp mà phải dừng lượt."
        ),
        (
            title: "3. Gom Ăn & Ăn Liên Hoàn",
            icon: "sparkles",
            bullets: [
                "Sau viên cuối cùng, nếu ô kế tiếp là 1 ô trống và ô tiếp theo nữa có quân (dân hoặc cả ô Quan), bạn được gom ăn toàn bộ quân ở ô đó về giỏ!",
                "Nếu sau ô vừa ăn lại tiếp tục gặp 1 ô trống + 1 ô có quân theo đúng chiều rải, bạn được Ăn Kép / Ăn Liên Hoàn nhiều ô trong cùng 1 lượt!",
                "Nếu gặp 2 ô trống liên tiếp, lượt đi dừng lại."
            ],
            tip: "Mẹo hay: Để ý tạo các khoảng trống xen kẽ để mở chuỗi ăn kép và săn trọn ô Quan!"
        ),
        (
            title: "4. Hết Quan thu ruộng & Vay quân sang ván sau",
            icon: "crown.fill",
            bullets: [
                "Hết Quan kết thúc ván: Khi cả 2 ô Quan đều trống sạch (hết cả 2 quân Quan lớn lẫn mọi quân dân lẻ trong 2 ô Quan), ván chơi kết thúc ngay! Quân dân còn lại trên 5 ô ruộng nhà ai thì nhà nấy thu về giỏ (Hết quan, tàn dân, thu quân).",
                "Rải lại & Vay quân trong ván: Đến lượt mà 5 ô ruộng nhà mình đều trống, phải lấy 5 dân từ giỏ đặt mỗi ô 1 viên. Nếu không đủ thì mượn đối thủ và cuối ván trừ nợ trả lại.",
                "Vay quân khi chơi tiếp sang ván sau: Mỗi nhà cần 25 quân dân (5 ô × 5 viên) để bày ruộng cho ván mới. Nếu tổng điểm ván trước dưới 25, bạn sẽ vay phần thiếu (25 − điểm) của đối thủ sang ván sau và phải trả lại khi tính điểm cuối ván sau!"
            ],
            tip: "Trong Cài đặt, bạn có thể đổi điểm Quan (10 hoặc 5), bật Cấm ăn Quan non, hoặc chọn đợi 2 ô Quan trống sạch cả quân dân."
        )
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                FolkTheme.parchmentGradient.ignoresSafeArea()

                VStack(spacing: 14) {
                    // Thanh chọn mục
                    HStack(spacing: 8) {
                        ForEach(0..<pages.count, id: \.self) { idx in
                            Button {
                                SoundManager.shared.play(.uiTap, volume: 0.5)
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedTab = idx
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: pages[idx].icon)
                                        .font(.system(size: 11, weight: .bold))
                                    Text("Phần \(idx + 1)")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .foregroundStyle(selectedTab == idx ? FolkTheme.brightGold : FolkTheme.inkBrown)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule()
                                        .fill(selectedTab == idx ? FolkTheme.lacquerRed : FolkTheme.parchmentDark.opacity(0.65))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)

                    // Nội dung phần đang chọn
                    let page = pages[selectedTab]
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                Image(systemName: page.icon)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(FolkTheme.lacquerRed)
                                Text(page.title)
                                    .font(.system(size: 20, weight: .black, design: .serif))
                                    .foregroundStyle(FolkTheme.inkBrown)
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(page.bullets.enumerated()), id: \.offset) { _, line in
                                    HStack(alignment: .top, spacing: 8) {
                                        Circle()
                                            .fill(FolkTheme.lacquerRed)
                                            .frame(width: 6, height: 6)
                                            .padding(.top, 6)
                                        Text(line)
                                            .font(.system(size: 14, weight: .regular))
                                            .foregroundStyle(FolkTheme.inkBrown)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }

                            // Hộp mẹo chơi
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "lightbulb.fill")
                                    .foregroundStyle(FolkTheme.warmGold)
                                Text(page.tip)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(FolkTheme.parchment)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(FolkTheme.darkWood.opacity(0.9))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(FolkTheme.warmGold.opacity(0.7), lineWidth: 1)
                                    )
                            )
                        }
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.white.opacity(0.55))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(FolkTheme.warmGold.opacity(0.55), lineWidth: 1.2)
                                )
                        )
                        .padding(.horizontal, 20)
                    }

                    // Nút điều hướng Trước / Sau
                    HStack {
                        Button {
                            withAnimation { selectedTab = max(0, selectedTab - 1) }
                        } label: {
                            Label("Trước", systemImage: "chevron.left")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(selectedTab > 0 ? FolkTheme.parchment : FolkTheme.parchment.opacity(0.4))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                        }
                        .disabled(selectedTab == 0)
                        .buttonStyle(FolkActionButtonStyle(variant: .secondaryWood))

                        Spacer()

                        if selectedTab < pages.count - 1 {
                            Button {
                                withAnimation { selectedTab += 1 }
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Tiếp theo")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FolkTheme.brightGold)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                        } else {
                            Button {
                                dismiss()
                            } label: {
                                Text("Đã hiểu, vào chơi!")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FolkTheme.brightGold)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(FolkActionButtonStyle(variant: .primaryRed))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                }
            }
            .navigationTitle("Luật Chơi Ô Ăn Quan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(FolkTheme.lacquerRed)
                }
            }
        }
    }
}
