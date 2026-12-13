import SwiftUI

/// Điều hướng gốc giữa Màn hình chính và Bàn chơi Ô Ăn Quan,
/// đồng thời quản lý vòng đời nhạc nền dân gian (`scenePhase`) chuẩn iOS.
struct RootView: View {
    @StateObject private var settings = SettingsStore()
    @State private var activeMode: GameMode? = nil
    @Environment(\.scenePhase) private var scenePhase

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
        .onAppear {
            SoundManager.shared.handleAppSceneActive(true)
        }
        .onChange(of: scenePhase) { phase in
            SoundManager.shared.handleAppSceneActive(phase == .active)
        }
    }
}
