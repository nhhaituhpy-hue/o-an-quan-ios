import SwiftUI
#if os(iOS)
import UIKit
#endif

@main
struct OAnQuanApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(OrientationAppDelegate.self) private var appDelegate
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

#if os(iOS)
/// Khóa hướng hiển thị màn hình ngang (Landscape Left & Landscape Right) để bàn chơi Ô Ăn Quan luôn rộng thoáng tối ưu.
final class OrientationAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        .landscape
    }
}
#endif
