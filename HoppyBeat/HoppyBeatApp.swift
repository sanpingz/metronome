import SwiftUI

@main
struct HoppyBeatApp: App {
    @State private var model = BeatModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onChange(of: scenePhase) { _, phase in
                    model.scenePhaseChanged(phase)
                }
                #if DEBUG
                .task {
                    // Lets screenshots and UI checks start mid-song: `-autoplay YES`.
                    if UserDefaults.standard.bool(forKey: "autoplay") { model.start() }
                }
                .onChange(of: model.clapsThisRun) { _, claps in
                    // Visitors come when they like, except with `-visitor Duck`: on the first clap.
                    let name = UserDefaults.standard.string(forKey: "visitor")
                    guard claps == 1, let visitor = Visitor.all.first(where: { $0.name == name }) else { return }
                    model.welcome(visitor)
                }
                #endif
        }
    }
}
