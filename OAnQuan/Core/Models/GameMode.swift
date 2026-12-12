import Foundation

/// Độ khó của máy (AI).
enum AIDifficulty: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case easy
    case medium
    case hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: return "Tập sự"
        case .medium: return "Làng quê"
        case .hard: return "Trạng nguyên"
        }
    }

    var shortName: String { title }

    var subtitle: String {
        switch self {
        case .easy: return "Nhẹ nhàng, phù hợp làm quen luật chơi"
        case .medium: return "Tính toán chiến thuật cân bằng, thú vị"
        case .hard: return "Đọc sâu nhiều nước, săn Quan sắc bén"
        }
    }

    var searchDepth: Int {
        switch self {
        case .easy: return 1
        case .medium: return 3
        case .hard: return 5
        }
    }

    var iconName: String {
        switch self {
        case .easy: return "leaf.fill"
        case .medium: return "flame.fill"
        case .hard: return "crown.fill"
        }
    }
}

/// Chế độ chơi.
enum GameMode: Codable, Equatable, Hashable, Sendable {
    case vsAI(AIDifficulty)
    case twoPlayers

    var isVsAI: Bool {
        if case .vsAI = self { return true }
        return false
    }

    var title: String {
        switch self {
        case .vsAI(let difficulty):
            return "Đấu Máy • \(difficulty.title)"
        case .twoPlayers:
            return "Chơi 2 Người"
        }
    }
}
