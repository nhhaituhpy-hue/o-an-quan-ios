# Hướng Dẫn Chuẩn Bị Nộp App Lên Apple App Store (Gói $99/năm)

Tài liệu này tổng hợp toàn bộ các hạng mục kỹ thuật đã kiểm tra đạt chuẩn Apple App Store Review Guidelines cùng các bước nộp ứng dụng lên App Store Connect sau khi bạn đăng ký Apple Developer Program ($99/năm).

---

## 1. Các tiêu chuẩn kỹ thuật App Store đã đạt sẵn trong mã nguồn

- **Privacy Manifest (`PrivacyInfo.xcprivacy`) — Bắt buộc từ 05/2024:** Đã tích hợp [PrivacyInfo.xcprivacy](OAnQuan/Resources/PrivacyInfo.xcprivacy) khai báo rõ `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, và Required Reason API `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`).
- **App Icon chuẩn ITMS-90717:** `AppIcon.png` kích thước `1024×1024`, định dạng **24-bit RGB không có kênh trong suốt (`hasAlpha = no`)**, được kiểm tra tự động trong CI.
- **Export Compliance (`ITSAppUsesNonExemptEncryption = false`):** Đã khai báo trong `Info.plist`, không bị khựng bước hỏi mã hóa khi upload TestFlight / App Store.
- **iPad Fullscreen & Orientation (`UIRequiresFullScreen = true`):** Đã cấu hình khóa ngang (`LandscapeLeft` & `LandscapeRight`) đúng chuẩn cho cả iPhone & iPad, tránh lỗi `ITMS-90474` về iPad Multitasking.
- **An toàn bộ nhớ & trải nghiệm:** Không có force-unwrap (`!`) gây crash, đầy đủ hộp thoại in-game (không dùng alert hệ thống lạc tông), giao diện tự thích ứng từ iPhone SE (667×375) đến iPad Pro 13", tương thích iOS 16.0+.
- **Chính sách quyền riêng tư công khai:** Đã tạo sẵn [PRIVACY_POLICY.md](PRIVACY_POLICY.md) song ngữ Việt – Anh.

---

## 2. Bộ thông tin điền sẵn cho App Store Connect

- **App Name (Tên ứng dụng):** `Ô Ăn Quan - Cờ Dân Gian` *(tối đa 30 ký tự)*
- **Subtitle (Phụ đề):** `Bốc rải sỏi, ăn Quan, bán ruộng` *(tối đa 30 ký tự)*
- **Bundle ID gợi ý:** Đổi `com.oanquan.game` thành tên miền riêng của bạn trước khi tạo App ID (ví dụ: `vn.nhhai.oanquan` trong `project.yml` và `OAnQuan.xcodeproj`).
- **Primary Category:** `Games` → Subcategory: `Board` (và phụ: `Family`)
- **Age Rating:** `4+` (trả lời `None` cho tất cả mục nội dung nhạy cảm)
- **Privacy Policy URL:** `https://github.com/nhhaituhpy-hue/o-an-quan-ios/blob/main/PRIVACY_POLICY.md`
- **Support URL:** `https://github.com/nhhaituhpy-hue/o-an-quan-ios/issues`
- **App Privacy (Nhãn quyền riêng tư):** Chọn **"No, we do not collect data from this app"**
- **Keywords (tối đa 100 ký tự):** `ô ăn quan,o an quan,trò chơi dân gian,cờ dân gian,bán ruộng,board game,mancala,vietnam,2 người`
- **Description (Mô tả):**
  > Trải nghiệm trò chơi dân gian **Ô Ăn Quan** (Ô Ruộng) truyền thống Việt Nam ngay trên iPhone và iPad với giao diện mộc mạc ấm cúng trên nền chiếu cói, sân gạch tàu và bàn gỗ chạm khắc.
  >
  > **Tính năng nổi bật:**
  > - **Chơi với Máy (AI 3 cấp độ):** Tập sự, Làng quê và Trạng nguyên với thuật toán tính nước thông minh.
  > - **Chơi 2 Người trên cùng thiết bị:** Đặt tên tùy chỉnh, hỗ trợ chế độ xoay bảng cho 2 người ngồi đối diện.
  > - **Thao tác tự nhiên như thật:** Chạm chọn mũi tên hoặc vuốt trực tiếp sang trái/phải để bốc rải từng viên sỏi, ăn kép, ăn Quan pháo sáng rực rỡ.
  > - **Luật chơi chuẩn dân gian:** Đầy đủ luật hết 2 ô Quan thu ruộng, vay quân khi hết dân, và chế độ **Cầm / Bán ruộng – Chuộc ruộng** kịch tính qua nhiều ván.
  > - **100% Ngoại tuyến:** Không quảng cáo, không thu thập dữ liệu, an toàn cho cả gia đình.

---

## 3. Các việc cần làm sau khi mua gói Apple Developer ($99/năm)

1. **Tạo App ID & ứng dụng trên App Store Connect:**
   - Vào [developer.apple.com](https://developer.apple.com) → **Certificates, Identifiers & Profiles** → đăng ký Bundle ID duy nhất (ví dụ `vn.nhhai.oanquan`).
   - Vào [appstoreconnect.apple.com](https://appstoreconnect.apple.com) → **My Apps → New App** chọn Bundle ID vừa tạo.
2. **Cập nhật Bundle ID trong dự án:**
   - Sửa `PRODUCT_BUNDLE_IDENTIFIER` trong `project.yml` (và `OAnQuan.xcodeproj`) cho khớp với Bundle ID vừa đăng ký.
3. **Chụp ảnh màn hình (Screenshots) chuẩn App Store (màn hình ngang Landscape):**
   - Bắt buộc tối thiểu 1 bộ ảnh cho **iPhone 6.9"** (2868×1320 hoặc 2796×1290) và **iPad 13"** (2752×2064 hoặc 2732×2048).
   - Nên chụp 4–5 ảnh: Màn hình chính sân đình, Bàn cờ đang chọn chiều rải, Hiệu ứng Ăn Quan / Gom sỏi, Ván 2 có cờ Bán ruộng, và Bảng tổng kết sắc phong.
4. **Ký số & Upload lên TestFlight / App Store (có thể làm trên Windows 100% qua GitHub Actions!):**
   - Nếu không có máy Mac, bạn vẫn có thể tạo **App Store Connect API Key (`.p8`)** + **Apple Distribution Certificate (`.p12`)** + **App Store Provisioning Profile (`.mobileprovision`)**, nạp vào GitHub Secrets và dùng workflow GitHub Actions macOS để `xcodebuild archive` + `xcrun altool` / `App Store Connect API` đẩy thẳng lên TestFlight & App Store!
   - Hoặc nếu mượn máy Mac / thuê Mac Cloud: mở `OAnQuan.xcodeproj`, chọn **Team**, chọn **Any iOS Device** → **Product → Archive → Distribute App → App Store Connect**.
5. **Gửi duyệt (Submit for Review):**
   - Chọn bản build từ TestFlight, điền thông tin mục 2, bấm **Add for Review** (thời gian duyệt của Apple thường từ 12–48 giờ).
