import SwiftUI

@main
struct PryanikQuestApp: App {
    @StateObject private var model = QuestModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
    }
}
