import SwiftUI

/// Điều hướng gốc giữa Màn hình chính và Bàn chơi Ô Ăn Quan.
struct RootView: View {
    @StateObject private var settings = SettingsStore()
    @State private var activeMode: GameMode? = nil

    var body: some View {
        ZStack {
            if let mode = activeMode {
                GameView(mode: mode, settings: settings) {
                    withAnimation(.easeInOut(duration: 0.28)) {
                        activeMode = nil
                    }
                }
                .id(mode)
                .transition(.opacity)
            } else {
                MainMenuView(settings: settings) { selectedMode in
                    withAnimation(.easeInOut(duration: 0.28)) {
                        activeMode = selectedMode
                    }
                }
                .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
    }
}
