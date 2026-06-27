import SwiftUI

@main
struct MLXChatFoundationApp: App {
    @State private var viewModel = WorkbenchViewModel()

    var body: some Scene {
        WindowGroup {
            WorkbenchView(viewModel: viewModel)
        }
    }
}
