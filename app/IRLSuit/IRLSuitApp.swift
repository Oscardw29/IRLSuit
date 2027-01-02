import IRLSuitCore
import SwiftUI

@main
struct IRLSuitApp: App {
    @State private var library = SessionLibrary()
    @Environment(\.scenePhase) private var scenePhase

    init() { Diary.shared.start() }

    var body: some Scene {
        WindowGroup {
            HomeView(library: library)
                .tint(.accentRed)
                .onChange(of: scenePhase, initial: true) { _, phase in Diary.shared.sceneChanged(isVisible: phase != .background) }
        }
    }
}
