import SwiftUI

@main
struct BallLockApp: App {
    var body: some Scene {
        WindowGroup {
            GameScreen()
                .preferredColorScheme(.dark)
                .statusBarHidden()
        }
    }
}
