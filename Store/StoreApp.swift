import SwiftUI

@main
struct StoreApp: App {
    var body: some Scene {
        Window("DNS Refresh", id: "dns") {
            Dashboard()
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
