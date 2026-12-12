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

    private enum Keys {
        static let soundEnabled = "oanquan.soundEnabled"
        static let hapticsEnabled = "oanquan.hapticsEnabled"
        static let animationSpeed = "oanquan.animationSpeed"
        static let showMovePreview = "oanquan.showMovePreview"
        static let faceToFaceRotation = "oanquan.faceToFaceRotation"
        static let rules = "oanquan.rules.v3"
        static let selectedDifficulty = "oanquan.selectedDifficulty"
    }

    init() {
        let defaults = UserDefaults.standard
        let sound = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        let haptics = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        let speedRaw = defaults.string(forKey: Keys.animationSpeed) ?? AnimationSpeed.normal.rawValue
        let preview = defaults.object(forKey: Keys.showMovePreview) as? Bool ?? true
        let faceToFace = defaults.object(forKey: Keys.faceToFaceRotation) as? Bool ?? false
        let diffRaw = defaults.string(forKey: Keys.selectedDifficulty) ?? AIDifficulty.medium.rawValue

        var loadedRules = GameRules.standard
        if let data = defaults.data(forKey: Keys.rules),
           let decoded = try? JSONDecoder().decode(GameRules.self, from: data) {
            loadedRules = decoded
        }

        self.soundEnabled = sound
        self.hapticsEnabled = haptics
        self.animationSpeed = AnimationSpeed(rawValue: speedRaw) ?? .normal
        self.showMovePreview = preview
        self.faceToFaceRotation = faceToFace
        self.rules = loadedRules
        self.selectedDifficulty = AIDifficulty(rawValue: diffRaw) ?? .medium

        SoundManager.shared.isEnabled = sound
        HapticManager.shared.isEnabled = haptics
    }

    func resetDefaults() {
        soundEnabled = true
        hapticsEnabled = true
        animationSpeed = .normal
        showMovePreview = true
        faceToFaceRotation = false
        rules = .standard
    }
}
