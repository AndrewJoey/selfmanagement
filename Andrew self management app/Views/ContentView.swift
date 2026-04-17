import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            TaskListView()
                .tabItem {
                    Label("任务", systemImage: "checkmark.circle")
                }
            
            ScheduleView()
                .tabItem {
                    Label("日程", systemImage: "calendar")
                }
            
            JournalView()
                .tabItem {
                    Label("日记", systemImage: "book.closed")
                }
            
            ProjectListView()
                .tabItem {
                    Label("项目", systemImage: "folder")
                }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [TodoItem.self, Schedule.self, JournalEntry.self, Project.self], inMemory: true)
}
