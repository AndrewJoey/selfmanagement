import SwiftUI
import SwiftData

struct AddProjectView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var name = ""
    @State private var projectDescription = ""
    @State private var status: ProjectStatus = .active
    @State private var hasDeadline = false
    @State private var deadline = Date()
    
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
            .navigationTitle("新项目")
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
        let newProject = Project(
            name: name,
            projectDescription: projectDescription,
            deadline: hasDeadline ? deadline : nil,
            status: status
        )
        
        modelContext.insert(newProject)
        
        do {
            try modelContext.save()
        } catch {
            print("保存项目失败: \(error)")
        }
        
        dismiss()
    }
}

#Preview {
    AddProjectView()
        .modelContainer(for: Project.self, inMemory: true)
}
