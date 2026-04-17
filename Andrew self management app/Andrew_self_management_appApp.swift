import SwiftUI
import SwiftData

@main
struct Andrew_self_management_appApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [TodoItem.self, Schedule.self, JournalEntry.self, Project.self])
    }
}
