import IRLSuitCore
import SwiftUI

@main
struct IRLSuitApp: App {
    @State private var library = SessionLibrary()

    var body: some Scene {
        WindowGroup {
            HomeView(library: library)
                .tint(.accentRed)
        }
    }
}
