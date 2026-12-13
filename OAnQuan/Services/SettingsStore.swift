import Combine
import Foundation

/// Lưu trữ cài đặt người dùng bền vững qua UserDefaults.
@MainActor
final class SettingsStore: ObservableObject {
    @Published var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: Keys.soundEnabled)
            SoundManager.shared.isEnabled = soundEnabled
        }
    }

    @Published var musicEnabled: Bool {
        didSet {
            UserDefaults.standard.set(musicEnabled, forKey: Keys.musicEnabled)
            SoundManager.shared.isMusicEnabled = musicEnabled
        }
    }

    @Published var musicVolume: MusicVolumeLevel {
        didSet {
            UserDefaults.standard.set(musicVolume.rawValue, forKey: Keys.musicVolume)
            SoundManager.shared.musicVolume = musicVolume
        }
    }

    @Published var voiceEnabled: Bool {
        didSet {
            UserDefaults.standard.set(voiceEnabled, forKey: Keys.voiceEnabled)
            SoundManager.shared.isVoiceEnabled = voiceEnabled
        }
    }

    @Published var hapticsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            HapticManager.shared.isEnabled = hapticsEnabled
        }
    }

    @Published var animationSpeed: AnimationSpeed {
        didSet {
            UserDefaults.standard.set(animationSpeed.rawValue, forKey: Keys.animationSpeed)
        }
    }

    @Published var showMovePreview: Bool {
        didSet {
            UserDefaults.standard.set(showMovePreview, forKey: Keys.showMovePreview)
        }
    }

    /// Chế độ xoay nhãn/giỏ của Người chơi 2 khi chơi 2 người đối diện nhau trên cùng thiết bị.
    @Published var faceToFaceRotation: Bool {
        didSet {
            UserDefaults.standard.set(faceToFaceRotation, forKey: Keys.faceToFaceRotation)
        }
    }

    @Published var rules: GameRules {
        didSet {
            if let data = try? JSONEncoder().encode(rules) {
                UserDefaults.standard.set(data, forKey: Keys.rules)
            }
        }
    }

    @Published var selectedDifficulty: AIDifficulty {
        didSet {
            UserDefaults.standard.set(selectedDifficulty.rawValue, forKey: Keys.selectedDifficulty)
        }
    }

    /// Tên tùy chỉnh của Người chơi 1, Người chơi 2 (chế độ 2 người) và tên bạn (chế độ đấu máy).
    @Published var player1Name: String {
        didSet {
            UserDefaults.standard.set(player1Name, forKey: Keys.player1Name)
        }
    }

    @Published var player2Name: String {
        didSet {
            UserDefaults.standard.set(player2Name, forKey: Keys.player2Name)
        }
    }

    @Published var soloPlayerName: String {
        didSet {
            UserDefaults.standard.set(soloPlayerName, forKey: Keys.soloPlayerName)
        }
    }

    private enum Keys {
        static let soundEnabled = "oanquan.soundEnabled"
        static let musicEnabled = "oanquan.musicEnabled"
        static let musicVolume = "oanquan.musicVolume"
        static let voiceEnabled = "oanquan.voiceEnabled"
        static let hapticsEnabled = "oanquan.hapticsEnabled"
        static let animationSpeed = "oanquan.animationSpeed"
        static let showMovePreview = "oanquan.showMovePreview"
        static let faceToFaceRotation = "oanquan.faceToFaceRotation"
        static let rules = "oanquan.rules.v3"
        static let selectedDifficulty = "oanquan.selectedDifficulty"
        static let player1Name = "oanquan.player1Name"
        static let player2Name = "oanquan.player2Name"
        static let soloPlayerName = "oanquan.soloPlayerName"
    }

    init() {
        let defaults = UserDefaults.standard
        let sound = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        let music = defaults.object(forKey: Keys.musicEnabled) as? Bool ?? true
        let musicVolRaw = defaults.string(forKey: Keys.musicVolume) ?? MusicVolumeLevel.medium.rawValue
        let voice = defaults.object(forKey: Keys.voiceEnabled) as? Bool ?? true
        let haptics = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        let speedRaw = defaults.string(forKey: Keys.animationSpeed) ?? AnimationSpeed.normal.rawValue
        let preview = defaults.object(forKey: Keys.showMovePreview) as? Bool ?? true
        let faceToFace = defaults.object(forKey: Keys.faceToFaceRotation) as? Bool ?? false
        let diffRaw = defaults.string(forKey: Keys.selectedDifficulty) ?? AIDifficulty.medium.rawValue
        let p1Name = defaults.string(forKey: Keys.player1Name) ?? "Người chơi 1"
        let p2Name = defaults.string(forKey: Keys.player2Name) ?? "Người chơi 2"
        let soloName = defaults.string(forKey: Keys.soloPlayerName) ?? "Bạn"

        var loadedRules = GameRules.standard
        if let data = defaults.data(forKey: Keys.rules),
           let decoded = try? JSONDecoder().decode(GameRules.self, from: data) {
            loadedRules = decoded
        }

        let loadedMusicVol = MusicVolumeLevel(rawValue: musicVolRaw) ?? .medium

        self.soundEnabled = sound
        self.musicEnabled = music
        self.musicVolume = loadedMusicVol
        self.voiceEnabled = voice
        self.hapticsEnabled = haptics
        self.animationSpeed = AnimationSpeed(rawValue: speedRaw) ?? .normal
        self.showMovePreview = preview
        self.faceToFaceRotation = faceToFace
        self.rules = loadedRules
        self.selectedDifficulty = AIDifficulty(rawValue: diffRaw) ?? .medium
        self.player1Name = p1Name
        self.player2Name = p2Name
        self.soloPlayerName = soloName

        SoundManager.shared.isEnabled = sound
        SoundManager.shared.musicVolume = loadedMusicVol
        SoundManager.shared.isMusicEnabled = music
        SoundManager.shared.isVoiceEnabled = voice
        HapticManager.shared.isEnabled = haptics
    }

    func resolvedName(for player: Player, mode: GameMode) -> String {
        switch (player, mode) {
        case (.bottom, .vsAI):
            let trimmed = soloPlayerName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Bạn" : trimmed
        case (.top, .vsAI(let diff)):
            return "Máy (\(diff.shortName))"
        case (.bottom, .twoPlayers):
            let trimmed = player1Name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Người chơi 1" : trimmed
        case (.top, .twoPlayers):
            let trimmed = player2Name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Người chơi 2" : trimmed
        }
    }

    func updateCustomName(_ newName: String, for player: Player, mode: GameMode) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        switch (player, mode) {
        case (.bottom, .vsAI):
            soloPlayerName = trimmed.isEmpty ? "Bạn" : trimmed
        case (.bottom, .twoPlayers):
            player1Name = trimmed.isEmpty ? "Người chơi 1" : trimmed
        case (.top, .twoPlayers):
            player2Name = trimmed.isEmpty ? "Người chơi 2" : trimmed
        case (.top, .vsAI):
            break
        }
    }

    func resetDefaults() {
        soundEnabled = true
        musicEnabled = true
        musicVolume = .medium
        voiceEnabled = true
        hapticsEnabled = true
        animationSpeed = .normal
        showMovePreview = true
        faceToFaceRotation = false
        rules = .standard
        player1Name = "Người chơi 1"
        player2Name = "Người chơi 2"
        soloPlayerName = "Bạn"
    }
}
