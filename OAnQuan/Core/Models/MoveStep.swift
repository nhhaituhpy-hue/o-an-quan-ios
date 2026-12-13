import Foundation

/// Từng bước chi tiết trong một lượt đi để tầng giao diện diễn hoạt mượt mà:
/// bốc quân -> rải từng viên -> bốc tiếp -> gom ăn (đơn/kép/ăn Quan) -> dừng lượt -> rải lại/vay quân -> thu quân tàn cuộc.
enum MoveStep: Equatable, Sendable {
    /// Bốc toàn bộ quân dân từ một ô lên tay để chuẩn bị rải.
    case pickup(
        player: Player,
        pitIndex: Int,
        stoneCount: Int,
        isRelay: Bool
    )

    /// Thả 1 viên dân từ tay xuống ô kế tiếp.
    case drop(
        player: Player,
        fromPitIndex: Int,
        toPitIndex: Int,
        remainingInHand: Int
    )

    /// Gặp ô trống + ô có quân kế tiếp -> Gom ăn toàn bộ quân ở ô đích về giỏ.
    case capture(
        player: Player,
        emptyPitIndex: Int,
        targetPitIndex: Int,
        capturedDan: Int,
        capturedQuan: Bool,
        pointsEarned: Int,
        comboIndex: Int
    )

    /// Dừng lượt (gặp ô Quan còn quân hoặc trống, gặp 2 ô trống liên tiếp, hoặc vướng luật cấm ăn Quan non).
    case stopTurn(
        player: Player,
        reason: StopReason,
        atPitIndex: Int
    )

    /// Hết quân dân trên sân trước lượt mới -> Rải lại 5 quân (có thể vay đối thủ).
    case refill(
        player: Player,
        fromOwnDan: Int,
        borrowedDan: Int,
        placedPits: [Int]
    )

    /// Hai ô Quan đều đã trống -> Thu quân tàn cuộc trên phần sân mỗi người.
    case endgameSweep(
        bottomRemainingDan: Int,
        topRemainingDan: Int,
        bottomPitIndices: [Int],
        topPitIndices: [Int]
    )
}

enum StopReason: Equatable, Sendable {
    case hitQuanPit
    case doubleEmpty
    case forbiddenEarlyQuan
    case noMoreCaptures
}

/// Kết quả đầy đủ của một lượt đi, bao gồm chuỗi bước hoạt ảnh và trạng thái bàn cờ sau lượt.
struct MoveExecutionResult: Equatable, Sendable {
    let move: GameMove
    let steps: [MoveStep]
    let finalState: BoardState
    let totalPointsCaptured: Int
    let capturedQuanCount: Int
}
