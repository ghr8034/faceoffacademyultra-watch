import SwiftUI
import WatchConnectivity

@main
struct FOAWatchApp: App {
    @State private var viewModel = WatchDrillViewModel()
    @State private var sessionHandler: WatchSessionHandler?

    var body: some Scene {
        WindowGroup {
            WatchDrillView(viewModel: viewModel)
                .onAppear {
                    let handler = WatchSessionHandler(viewModel: viewModel)
                    handler.activate()
                    sessionHandler = handler
                }
        }
    }
}
