# Ô Ăn Quan — Game iOS Native (SwiftUI)

Ứng dụng game **Ô Ăn Quan** truyền thống Việt Nam xây dựng hoàn toàn bằng **Swift & SwiftUI native** cho iPhone và iPad (tối ưu màn hình ngang — Landscape).

## Tính năng nổi bật

- **Đồ họa dân gian mộc mạc:** Ảnh nền sân đình làng quê (`bg_menu`), nền sân gạch tàu & chiếu cói (`bg_courtyard`), bàn gỗ chạm khắc (`wood_texture`), viên sỏi cuội tự nhiên và quân Quan ngọc hổ phách nổi bật.
- **Hai chế độ chơi đầy đủ:**
  - **Chơi với Máy (AI):** 3 cấp độ *Tập sự* (Dễ), *Làng quê* (Trung bình), *Trạng nguyên* (Khó — thuật toán Minimax + cắt tỉa Alpha-Beta + Move Ordering).
  - **Chơi 2 Người:** Pass & Play trên cùng thiết bị màn hình ngang, hỗ trợ tùy chọn xoay giỏ Người chơi 2 cho hai người ngồi đối diện nhau.
- **Thao tác bốc bỏ & gom ăn trực quan:**
  - Hỗ trợ cả **chạm ô + chọn mũi tên Trái/Phải** lẫn **vuốt trực tiếp sang trái/phải ngay trên ô dân**.
  - Hoạt ảnh **nắm tay bốc sỏi**, **rải từng viên theo cung tròn**, **bốc nối tiếp (`Bốc tiếp!`)**, **gom ăn bay về giỏ tre**, **Ăn Quan**, **Ăn Kép / Liên Hoàn**, **Rải lại / Vay quân** và **Thu quân tàn cuộc**.
- **Âm thanh & Rung Haptic chân thực:** 11 file âm thanh `.wav` tiếng sỏi lách cách (3 cao độ luân phiên), gom quân, chiêng gỗ ăn Quan và giai điệu đàn tranh ngũ cung khi thắng/thua, kết hợp phản hồi rung iOS (`UIImpactFeedbackGenerator`).
- **Tiện ích & Tùy chỉnh luật chơi:** Gợi ý nước đi, Đi lại (Undo), Chỉnh tốc độ rải quân (`0.7x / 1x / 1.7x`), Cẩm nang luật chơi 4 phần, tùy chỉnh điểm Quan (`10` hoặc `5`) và bật/tắt luật *Cấm ăn Quan non*.

## Cách mở và chạy trên Xcode (macOS)

1. Mở trực tiếp file `OAnQuan.xcodeproj` bằng **Xcode 15 trở lên**.
2. Chọn target **OAnQuan** và chọn iPhone / iPad Simulator (hoặc thiết bị thật, thiết lập Team trong *Signing & Capabilities*).
3. Nhấn **Cmd + R** để chạy ứng dụng, hoặc **Cmd + U** để chạy bộ unit test `OAnQuanTests`.
4. *(Tùy chọn)* Dự án cũng kèm sẵn `project.yml` nếu bạn muốn tạo lại `.xcodeproj` bằng `xcodegen generate`.

## Cấu trúc thư mục

```text
OAnQuan/
├── App/               # OAnQuanApp (khóa Landscape), RootView
├── Core/
│   ├── Models/        # Player, Pit, BoardState, GameRules, GameMode, MoveStep
│   ├── Engine/        # GameEngine (luật Ô Ăn Quan chuẩn, bốc/rải/ăn/vay/thu quân)
│   └── AI/            # AIEngine (Alpha-Beta Minimax 3 độ khó + gợi ý nước đi)
├── Services/          # SoundManager, HapticManager, SettingsStore
├── ViewModels/        # GameViewModel (điều phối hoạt ảnh từng bước, Undo, AI)
├── Views/
│   ├── Theme/         # FolkTheme (màu sơn mài, gỗ, nút dân gian)
│   ├── Menu/          # MainMenuView
│   ├── Game/          # GameView, BoardView, PitView, StoneRenderers, AnimationOverlayView, PlayerBasketView, GameOverOverlayView
│   └── Sheets/        # RulesGuideView, SettingsView
└── Resources/
    ├── Assets.xcassets/  # AppIcon, bg_courtyard, bg_menu, wood_texture, AccentColor
    ├── Sounds/           # 11 file .wav âm thanh sỏi, gỗ & ngũ cung
    └── Info.plist
OAnQuanTests/
└── GameEngineTests.swift
```
