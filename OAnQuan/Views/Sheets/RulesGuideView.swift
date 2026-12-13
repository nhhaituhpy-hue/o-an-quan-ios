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
            tip: "Nếu ô kế tiếp là ô Quan (dù còn quân hay đã trống) thì không được bốc rải tiếp hoặc nhảy qua ăn, mà phải dừng lượt."
        ),
        (
            title: "3. Gom Ăn & Ăn Liên Hoàn",
            icon: "sparkles",
            bullets: [
                "Sau viên cuối cùng, nếu ô kế tiếp là 1 ô dân trống và ô tiếp theo nữa có quân (dân hoặc cả ô Quan), bạn được gom ăn toàn bộ quân ở ô đó về giỏ!",
                "Nếu sau ô vừa ăn lại tiếp tục gặp 1 ô dân trống + 1 ô có quân theo đúng chiều rải, bạn được Ăn Kép / Ăn Liên Hoàn nhiều ô trong cùng 1 lượt!",
                "Nếu gặp 2 ô trống liên tiếp hoặc gặp ô Quan trống, lượt đi dừng lại."
            ],
            tip: "Mẹo hay: Để ý tạo các khoảng trống xen kẽ để mở chuỗi ăn kép và săn trọn ô Quan!"
        ),
        (
            title: "4. Hết Quan thu ruộng & Cầm / Bán ruộng",
            icon: "crown.fill",
            bullets: [
                "Hết Quan kết thúc ván: Khi cả 2 ô Quan đều trống sạch (hết cả 2 quân Quan lớn lẫn mọi quân dân lẻ trong 2 ô Quan), ván kết thúc và ruộng của ai người nấy thu về giỏ!",
                "Rải lại & Vay quân trong ván: Đến lượt mà tất cả các ô ruộng của mình đều trống, phải lấy đủ số dân bằng số ô ruộng mình đang có (mặc định 5 dân) đặt mỗi ô 1 viên. Thiếu thì vay đối phương và trả lại khi tính điểm.",
                "Cầm / Bán ruộng & Chuộc ruộng sang ván sau: Tổng bàn là 70đ nên mốc hòa vốn luôn cố định là 35đ (nửa bàn). Ai thắng ván (> 35đ) luôn được mua thêm / chuộc lại ruộng (cứ mỗi 5đ hơn mốc 35 lấy 1 ô, phần lẻ < 5đ đối thủ ghi nợ sang ván sau; ưu tiên trả lại ô đã mua trước). Ô đổi chủ có cờ + viền nổi bật, chủ mới bốc rải & thu quân trực tiếp!",
                "Thắng / Thua chung cuộc: Ai để mất sạch toàn bộ các ô ruộng đang có (còn 0/10 ô) sẽ thua chung cuộc!"
            ],
            tip: "Ô ruộng đã đổi chủ sẽ có viền nổi bật và nhãn chủ mới (Ruộng Bạn / Ruộng P1 / Ruộng P2) ngay góc ô."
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
        .preferredColorScheme(.light)
    }
}
