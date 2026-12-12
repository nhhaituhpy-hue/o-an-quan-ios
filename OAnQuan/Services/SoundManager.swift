import AVFoundation
import Foundation

/// Quản lý hiệu ứng âm thanh dân gian chạy trên hàng đợi riêng (off main thread)
/// để tuyệt đối không gây khựng khung hình (frame hitch) trên giao diện SwiftUI khi rải sỏi liên tục.
final class SoundManager: @unchecked Sendable {
    static let shared = SoundManager()

    enum SoundEffect: String, CaseIterable {
        case pickup = "stone_pickup"
        case drop1 = "stone_drop_1"
        case drop2 = "stone_drop_2"
        case drop3 = "stone_drop_3"
        case capture = "stone_capture"
        case captureCombo2 = "capture_combo_2"
        case captureCombo3 = "capture_combo_3"
        case quanCapture = "quan_capture"
        case quanComboCapture = "quan_combo_capture"
        case refill = "scatter_refill"
        case turnSwitch = "turn_switch"
        case uiTap = "ui_tap"
        case victory = "victory"
        case defeat = "defeat"
    }

    private let audioQueue = DispatchQueue(label: "com.oanquan.audio", qos: .userInteractive)
    private var _isEnabled: Bool = true

    var isEnabled: Bool {
        get { audioQueue.sync { _isEnabled } }
        set { audioQueue.async { self._isEnabled = newValue } }
    }

    private var playerPools: [SoundEffect: [AVAudioPlayer]] = [:]
    private var poolIndices: [SoundEffect: Int] = [:]
    private var dropCycleIndex: Int = 0

    private init() {
        audioQueue.async { [weak self] in
            self?.configureAudioSession()
            self?.preloadSounds()
        }
    }

    private func configureAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Không chặn gameplay nếu hệ thống chưa cho kích hoạt audio session
        }
        #endif
    }

    private func preloadSounds() {
        for effect in SoundEffect.allCases {
            guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav") else {
                continue
            }
            let poolSize = (effect == .drop1 || effect == .drop2 || effect == .drop3) ? 4 : 2
            var players: [AVAudioPlayer] = []
            for _ in 0..<poolSize {
                if let player = try? AVAudioPlayer(contentsOf: url) {
                    player.prepareToPlay()
                    players.append(player)
                }
            }
            if !players.isEmpty {
                playerPools[effect] = players
                poolIndices[effect] = 0
            }
        }
    }

    func play(_ effect: SoundEffect, volume: Float = 0.85) {
        audioQueue.async { [weak self] in
            guard let self, self._isEnabled,
                  let players = self.playerPools[effect], !players.isEmpty else { return }
            let idx = self.poolIndices[effect] ?? 0
            let player = players[idx % players.count]
            self.poolIndices[effect] = (idx + 1) % players.count

            player.currentTime = 0
            player.volume = volume
            player.play()
        }
    }

    /// Phát tiếng thả sỏi luân phiên 3 sắc thái cao độ hoàn toàn bất đồng bộ (0ms lag trên Main Thread).
    func playStoneDrop() {
        audioQueue.async { [weak self] in
            guard let self, self._isEnabled else { return }
            let drops: [SoundEffect] = [.drop1, .drop2, .drop3]
            let chosen = drops[self.dropCycleIndex % drops.count]
            self.dropCycleIndex += 1

            guard let players = self.playerPools[chosen], !players.isEmpty else { return }
            let idx = self.poolIndices[chosen] ?? 0
            let player = players[idx % players.count]
            self.poolIndices[chosen] = (idx + 1) % players.count

            player.currentTime = 0
            player.volume = 0.78
            player.play()
        }
    }

    /// Phát âm thanh ăn quân theo cấp độ leo thang: ăn thường, ăn kép ×2, ăn liên hoàn ×3+, ăn Ô Quan và ăn Quan liên hoàn!
    func playCapture(isQuan: Bool, comboIndex: Int) {
        if isQuan {
            if comboIndex >= 2 {
                play(.quanComboCapture, volume: 1.0)
            } else {
                play(.quanCapture, volume: 0.98)
            }
        } else if comboIndex >= 3 {
            play(.captureCombo3, volume: 0.96)
        } else if comboIndex == 2 {
            play(.captureCombo2, volume: 0.94)
        } else {
            play(.capture, volume: 0.88)
        }
    }
}
