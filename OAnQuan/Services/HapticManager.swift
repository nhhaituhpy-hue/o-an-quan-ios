import Foundation
#if os(iOS)
import UIKit
#endif

/// Phản hồi rung (Haptics) tinh tế cho từng thao tác bốc sỏi, rải sỏi, gom ăn và ăn Quan.
@MainActor
final class HapticManager {
    static let shared = HapticManager()

    var isEnabled: Bool = true

    #if os(iOS)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionFeedback = UISelectionFeedbackGenerator()
    private let notificationFeedback = UINotificationFeedbackGenerator()
    #endif

    private init() {
        prepare()
    }

    func prepare() {
        #if os(iOS)
        lightImpact.prepare()
        mediumImpact.prepare()
        selectionFeedback.prepare()
        #endif
    }

    func tap() {
        guard isEnabled else { return }
        #if os(iOS)
        selectionFeedback.selectionChanged()
        #endif
    }

    func pickup() {
        guard isEnabled else { return }
        #if os(iOS)
        mediumImpact.impactOccurred(intensity: 0.75)
        #endif
    }

    func stoneDrop() {
        guard isEnabled else { return }
        #if os(iOS)
        lightImpact.impactOccurred(intensity: 0.55)
        #endif
    }

    func capture(isQuan: Bool) {
        guard isEnabled else { return }
        #if os(iOS)
        if isQuan {
            notificationFeedback.notificationOccurred(.success)
            heavyImpact.impactOccurred(intensity: 1.0)
        } else {
            mediumImpact.impactOccurred(intensity: 0.9)
        }
        #endif
    }

    func refill() {
        guard isEnabled else { return }
        #if os(iOS)
        notificationFeedback.notificationOccurred(.warning)
        #endif
    }

    func gameOver(won: Bool) {
        guard isEnabled else { return }
        #if os(iOS)
        notificationFeedback.notificationOccurred(won ? .success : .error)
        #endif
    }
}
