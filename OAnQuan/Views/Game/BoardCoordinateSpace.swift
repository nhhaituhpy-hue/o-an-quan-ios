import SwiftUI

/// Không gian tọa độ chung của bàn chơi để các hoạt ảnh bốc, rải và gom quân bay chính xác tuyệt đối.
enum GameTableCoordinate {
    static let spaceName = "GameTableSpace"
}

enum BoardAnchorKey: Hashable {
    case pit(Int)
    case bottomBasket
    case topBasket
}

struct BoardAnchorPreferenceKey: PreferenceKey {
    static var defaultValue: [BoardAnchorKey: CGPoint] = [:]

    static func reduce(value: inout [BoardAnchorKey: CGPoint], nextValue: () -> [BoardAnchorKey: CGPoint]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func reportBoardAnchor(_ key: BoardAnchorKey) -> some View {
        background(
            GeometryReader { proxy in
                let frame = proxy.frame(in: .named(GameTableCoordinate.spaceName))
                Color.clear.preference(
                    key: BoardAnchorPreferenceKey.self,
                    value: [key: CGPoint(x: frame.midX, y: frame.midY)]
                )
            }
        )
    }
}
