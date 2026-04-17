import SwiftUI
import SwiftData

struct TaskListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var items: [TodoItem]
    
    @State private var showingAddTask = false
    @State private var selectedItemForEdit: TodoItem?
    @State private var selectedTask: TodoItem?
    @State private var filterOption: FilterOption = .all
    
    enum FilterOption: String, CaseIterable {
        case all = "全部"
        case active = "进行中"
        case completed = "已完成"
    }
    
    var filteredItems: [TodoItem] {
        switch filterOption {
        case .all: return items
        case .active: return items.filter { !$0.isCompleted }
        case .completed: return items.filter { $0.isCompleted }
        }
    }
    
    var body: some View {
        NavigationStack {
            VStack {
                Picker("筛选", selection: $filterOption) {
                    ForEach(FilterOption.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                
                if filteredItems.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 60))
                            .foregroundStyle(.secondary)
                        Text("暂无任务")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Text("点击右上角 + 添加新任务")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(filteredItems) { item in
                            TodoItemRowView(item: item, onTap: { selectedTask = item })
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        deleteItem(item)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        item.isCompleted.toggle()
                                    } label: {
                                        Label(item.isCompleted ? "未完成" : "完成", systemImage: item.isCompleted ? "circle" : "checkmark.circle")
                                    }
                                    .tint(item.isCompleted ? .orange : .green)
                                }
                                .contextMenu {
                                    Button {
                                        selectedItemForEdit = item
                                    } label: {
                                        Label("编辑", systemImage: "pencil")
                                    }
                                }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("任务")
            .toolbar {
                Button {
                    showingAddTask = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingAddTask) {
                AddTaskView()
            }
            .sheet(item: $selectedTask) { task in
                TaskDetailView(task: task, onEdit: { selectedItemForEdit = task })
            }
            .sheet(item: $selectedItemForEdit) { item in
                EditTaskView(item: item)
            }
        }
    }
    
    private func deleteItem(_ item: TodoItem) {
        modelContext.delete(item)
        try? modelContext.save()
    }
}

struct TodoItemRowView: View {
    @Bindable var item: TodoItem
    var onTap: (() -> Void)?
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                item.isCompleted.toggle()
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.headline)
                    .strikethrough(item.isCompleted)
                    .foregroundStyle(item.isCompleted ? .secondary : .primary)
                
                if !item.itemDescription.isEmpty {
                    Text(item.itemDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                
                HStack(spacing: 8) {
                    priorityBadge
                    
                    if let dueDate = item.dueDate {
                        dueDateBadge(dueDate)
                    }
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
    }
    
    var priorityBadge: some View {
        Text(item.priority.rawValue)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(priorityColor.opacity(0.2))
            .foregroundStyle(priorityColor)
            .clipShape(Capsule())
    }
    
    var priorityColor: Color {
        switch item.priority {
        case .high: return .red
        case .medium: return .orange
        case .low: return .green
        }
    }
    
    func dueDateBadge(_ date: Date) -> some View {
        Text(DateFormatter.slashMonthDay.string(from: date))
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color.blue.opacity(0.2))
            .foregroundStyle(.blue)
            .clipShape(Capsule())
    }
}

#Preview {
    TaskListView()
        .modelContainer(for: TodoItem.self, inMemory: true)
}
