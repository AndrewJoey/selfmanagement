import SwiftUI
import SwiftData

struct EditProjectView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var project: Project
    
    @State private var name: String
    @State private var projectDescription: String
    @State private var status: ProjectStatus
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    
    init(project: Project) {
        self.project = project
        _name = State(initialValue: project.name)
        _projectDescription = State(initialValue: project.projectDescription)
        _status = State(initialValue: project.status)
        _hasDeadline = State(initialValue: project.deadline != nil)
        _deadline = State(initialValue: project.deadline ?? Date())
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("项目信息") {
                    TextField("项目名称", text: $name)
                    
                    TextField("描述（可选）", text: $projectDescription, axis: .vertical)
                        .lineLimit(3...6)
                }
                
                Section("状态") {
                    Picker("状态", selection: $status) {
                        ForEach(ProjectStatus.allCases, id: \.self) { status in
                            Text(status.rawValue).tag(status)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                
                Section("截止日期") {
                    Toggle("设置截止日期", isOn: $hasDeadline)
                    
                    if hasDeadline {
                        DatePicker("截止日期", selection: $deadline, displayedComponents: [.date])
                    }
                }
            }
            .navigationTitle("编辑项目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveProject()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
    
    private func saveProject() {
        project.name = name
        project.projectDescription = projectDescription
        project.status = status
        project.deadline = hasDeadline ? deadline : nil
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Project.self, configurations: config)
    let project = Project(name: "Test Project", projectDescription: "Description", status: .active)
    container.mainContext.insert(project)
    
    return EditProjectView(project: project)
        .modelContainer(container)
}
