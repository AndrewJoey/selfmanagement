import SwiftUI
import SwiftData

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Project.createdAt, order: .reverse) private var projects: [Project]
    
    @State private var showingAddProject = false
    @State private var projectToEdit: Project?
    
    var body: some View {
        NavigationStack {
            List {
                    ForEach(projects) { project in
                        NavigationLink {
                            ProjectDetailView(project: project, onEdit: { projectToEdit = project })
                        } label: {
                            ProjectRowView(project: project)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                deleteProject(project)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button {
                                projectToEdit = project
                            } label: {
                                Label("编辑", systemImage: "pencil")
                            }
                        }
                    }
            }
            .listStyle(.plain)
            .navigationTitle("项目")
            .toolbar {
                ToolbarItem {
                    Button {
                        showingAddProject = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddProject) {
                AddProjectView()
            }
            .sheet(item: $projectToEdit) { project in
                EditProjectView(project: project)
            }
            .overlay {
                if projects.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "folder")
                            .font(.system(size: 60))
                            .foregroundStyle(.secondary)
                        Text("暂无项目")
                            .font(.headline)
                        Text("点击 + 创建项目")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    
    private func deleteProject(_ project: Project) {
        modelContext.delete(project)
        try? modelContext.save()
    }
}

struct ProjectRowView: View {
    let project: Project
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(project.name)
                    .font(.headline)
                Spacer()
                Text(project.status.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.2))
                    .foregroundStyle(statusColor)
                    .clipShape(Capsule())
            }
            
            if !project.projectDescription.isEmpty {
                Text(project.projectDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
    
    var statusColor: Color {
        switch project.status {
        case .active: return .blue
        case .completed: return .green
        case .onHold: return .orange
        }
    }
}

struct ProjectDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var allItems: [TodoItem]
    let project: Project
    var onEdit: (() -> Void)?
    
    var projectItems: [TodoItem] {
        allItems.filter { $0.projectId == project.id }
    }
    
    var completedCount: Int {
        projectItems.filter { $0.isCompleted }.count
    }
    
    var body: some View {
        List {
            Section("项目信息") {
                LabeledContent("名称", value: project.name)
                if !project.projectDescription.isEmpty {
                    LabeledContent("描述", value: project.projectDescription)
                }
                LabeledContent("状态", value: project.status.rawValue)
            }
            
            Section("任务进度") {
                HStack {
                    Text("完成 \(completedCount) / \(projectItems.count)")
                    Spacer()
                }
                ProgressView(value: Double(completedCount), total: Double(max(projectItems.count, 1)))
            }
            
            Section("相关任务") {
                if projectItems.isEmpty {
                    Text("暂无任务")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(projectItems) { item in
                        HStack {
                            Button {
                                item.isCompleted.toggle()
                            } label: {
                                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.isCompleted ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                            
                            Text(item.title)
                                .strikethrough(item.isCompleted)
                        }
                    }
                }
            }
        }
        .navigationTitle(project.name)
        .toolbar {
            if let onEdit = onEdit {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("编辑") {
                        onEdit()
                    }
                }
            }
        }
    }
}

#Preview {
    ProjectListView()
        .modelContainer(for: Project.self, inMemory: true)
}
