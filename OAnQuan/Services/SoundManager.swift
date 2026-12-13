import AVFoundation
import Foundation

/// Mức âm lượng nhạc nền dân gian.
enum MusicVolumeLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case low
    case medium
    case high

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .low: return "Nhỏ"
        case .medium: return "Vừa"
        case .high: return "Lớn"
        }
    }

    var gain: Float {
        switch self {
        case .low: return 0.16
        case .medium: return 0.28
        case .high: return 0.44
        }
    }
}

/// Quản lý toàn bộ 3 kênh âm thanh độc lập trên hàng đợi nền riêng (`com.oanquan.audio`)
/// giúp 0ms giật khung hình trên iPhone/iPad:
/// 1. SFX: Tiếng sỏi rải, bốc, gom ăn, chiêng đồng ăn Quan, đàn tranh ngũ cung.
/// 2. BGM: Nhạc nền hòa tấu dân gian lặp vòng mượt, tự hạ nhỏ (ducking) khi có lồng tiếng & tự tạm dừng khi ẩn app.
/// 3. Voice: Lồng tiếng Việt chuẩn giọng nữ miền Nam (`vi-VN-HoaiMyNeural`) khi ăn kép, ăn liên hoàn, ăn Quan và tổng kết!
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

    enum VoiceEvent: CaseIterable {
        case combo2
        case combo3
        case quanCapture
        case quanCombo
        case winRound
        case winMatch
        case draw
        case loseAI

        var fileCandidates: [String] {
            switch self {
            case .combo2: return ["voice_combo_2_a", "voice_combo_2_b"]
            case .combo3: return ["voice_combo_3_a", "voice_combo_3_b"]
            case .quanCapture: return ["voice_quan_a", "voice_quan_b"]
            case .quanCombo: return ["voice_quan_combo"]
            case .winRound: return ["voice_win_round_a", "voice_win_round_b"]
            case .winMatch: return ["voice_win_match"]
            case .draw: return ["voice_draw"]
            case .loseAI: return ["voice_lose_ai"]
            }
        }
    }

    private let audioQueue = DispatchQueue(label: "com.oanquan.audio", qos: .userInteractive)

    private var _isEnabled: Bool = true
    private var _isMusicEnabled: Bool = true
    private var _musicVolume: MusicVolumeLevel = .medium
    private var _isVoiceEnabled: Bool = true
    private var _isAppActive: Bool = true

    var isEnabled: Bool {
        get { audioQueue.sync { _isEnabled } }
        set { audioQueue.async { self._isEnabled = newValue } }
    }

    var isMusicEnabled: Bool {
        get { audioQueue.sync { _isMusicEnabled } }
        set {
            audioQueue.async { [weak self] in
                guard let self else { return }
                self._isMusicEnabled = newValue
                if newValue && self._isAppActive {
                    self.startBGMInternal()
                } else {
                    self.bgmPlayer?.pause()
                }
            }
        }
    }

    var musicVolume: MusicVolumeLevel {
        get { audioQueue.sync { _musicVolume } }
        set {
            audioQueue.async { [weak self] in
                guard let self else { return }
                self._musicVolume = newValue
                if self.duckRestoreWorkItem == nil {
                    self.bgmPlayer?.setVolume(newValue.gain, fadeDuration: 0.25)
                }
            }
        }
    }

    var isVoiceEnabled: Bool {
        get { audioQueue.sync { _isVoiceEnabled } }
        set {
            audioQueue.async { [weak self] in
                guard let self else { return }
                self._isVoiceEnabled = newValue
                if !newValue {
                    self.stopVoiceInternal()
                }
            }
        }
    }

    private var playerPools: [SoundEffect: [AVAudioPlayer]] = [:]
    private var poolIndices: [SoundEffect: Int] = [:]
    private var dropCycleIndex: Int = 0

    private var bgmPlayer: AVAudioPlayer?
    private var voicePlayers: [String: AVAudioPlayer] = [:]
    private var activeVoicePlayer: AVAudioPlayer?
    private var pendingVoiceWorkItem: DispatchWorkItem?
    private var duckRestoreWorkItem: DispatchWorkItem?
    private var voiceVariantCursor: [VoiceEvent: Int] = [:]

    private init() {
        audioQueue.async { [weak self] in
            self?.configureAudioSession()
            self?.preloadSounds()
            self?.preloadBGM()
            self?.preloadVoices()
        }
    }

    // MARK: - Setup & Preloading

    private func configureAudioSession() {
        #if os(iOS)
        do {
            // .ambient tôn trọng công tắc gạt im lặng (Silent Switch) chuẩn Apple App Store HIG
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

    private func preloadBGM() {
        let url = Bundle.main.url(forResource: "bgm_village", withExtension: "mp3")
            ?? Bundle.main.url(forResource: "bgm_village", withExtension: "m4a")
            ?? Bundle.main.url(forResource: "bgm_village", withExtension: "wav")
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = _musicVolume.gain
        player.prepareToPlay()
        bgmPlayer = player
        if _isMusicEnabled && _isAppActive {
            player.play()
        }
    }

    private func preloadVoices() {
        let allNames = Set(VoiceEvent.allCases.flatMap(\.fileCandidates))
        for name in allNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "mp3")
                    ?? Bundle.main.url(forResource: name, withExtension: "wav") else {
                continue
            }
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                voicePlayers[name] = player
            }
        }
    }

    // MARK: - BGM Lifecycle & Ducking

    func handleAppSceneActive(_ active: Bool) {
        audioQueue.async { [weak self] in
            guard let self else { return }
            self._isAppActive = active
            if active {
                if self._isMusicEnabled {
                    self.startBGMInternal()
                }
            } else {
                self.bgmPlayer?.pause()
                self.stopVoiceInternal()
            }
        }
    }

    private func startBGMInternal() {
        guard let player = bgmPlayer else { return }
        if !player.isPlaying {
            player.volume = _musicVolume.gain
            player.play()
        }
    }

    private func duckBGMInternal(duration: TimeInterval) {
        guard _isMusicEnabled, let player = bgmPlayer, player.isPlaying else { return }
        duckRestoreWorkItem?.cancel()

        let duckedGain = max(0.05, _musicVolume.gain * 0.28)
        player.setVolume(duckedGain, fadeDuration: 0.16)

        let restoreItem = DispatchWorkItem { [weak self] in
            guard let self, self._isMusicEnabled, let p = self.bgmPlayer else { return }
            self.duckRestoreWorkItem = nil
            p.setVolume(self._musicVolume.gain, fadeDuration: 0.55)
        }
        duckRestoreWorkItem = restoreItem
        audioQueue.asyncAfter(deadline: .now() + max(0.4, duration), execute: restoreItem)
    }

    // MARK: - SFX Playback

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

    // MARK: - Vietnamese Female Voice-Over Playback

    /// Phát câu lồng tiếng giọng nữ miền Nam (tự động hạ nhỏ nhạc nền & ngắt câu thoại cũ nếu bị chồng).
    func playVoice(_ event: VoiceEvent, delay: TimeInterval = 0, volume: Float = 0.96) {
        audioQueue.async { [weak self] in
            guard let self, self._isVoiceEnabled, self._isAppActive else { return }
            self.pendingVoiceWorkItem?.cancel()

            let work = DispatchWorkItem { [weak self] in
                guard let self, self._isVoiceEnabled, self._isAppActive else { return }
                let candidates = event.fileCandidates
                guard !candidates.isEmpty else { return }

                let cursor = self.voiceVariantCursor[event] ?? 0
                let chosenName = candidates[cursor % candidates.count]
                self.voiceVariantCursor[event] = (cursor + 1) % candidates.count

                guard let player = self.voicePlayers[chosenName] else { return }

                // Ngắt câu cũ đang nói dở để không bao giờ bị 2 giọng chồng lên nhau
                if let current = self.activeVoicePlayer, current.isPlaying {
                    current.stop()
                }
                self.activeVoicePlayer = player
                player.currentTime = 0
                player.volume = volume
                player.play()

                // Tự động hạ nhỏ nhạc nền êm ái trong đúng thời lượng câu thoại
                self.duckBGMInternal(duration: player.duration + 0.25)
            }

            self.pendingVoiceWorkItem = work
            if delay <= 0.001 {
                work.perform()
            } else {
                self.audioQueue.asyncAfter(deadline: .now() + delay, execute: work)
            }
        }
    }

    func stopVoice() {
        audioQueue.async { [weak self] in
            self?.stopVoiceInternal()
        }
    }

    private func stopVoiceInternal() {
        pendingVoiceWorkItem?.cancel()
        pendingVoiceWorkItem = nil
        activeVoicePlayer?.stop()
        activeVoicePlayer = nil
    }
}
