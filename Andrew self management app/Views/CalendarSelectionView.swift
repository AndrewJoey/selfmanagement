import SwiftUI
import SwiftData
import EventKit
import UIKit

struct CalendarSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @StateObject private var syncService = CalendarSyncService.shared
    
    @State private var showingPermissionAlert = false
    @State private var isSyncing = false
    @State private var selectedCalendarIds: Set<String> = []
    
    var body: some View {
        NavigationStack {
            List {
                if !syncService.isAuthorized {
                    permissionSection
                } else {
                    calendarListSection
                    syncStatusSection
                    syncButtonSection
                }
            }
            .navigationTitle("日历设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        saveAndDismiss()
                    }
                }
            }
            .onAppear {
                setupView()
            }
            .alert("需要日历权限", isPresented: $showingPermissionAlert) {
                Button("去设置") {
                    openSettings()
                }
                Button("取消", role: .cancel) {
                    dismiss()
                }
            } message: {
                Text("请在设置中开启日历权限以同步日程")
            }
        }
    }
    
    private var permissionSection: some View {
        Section {
            VStack(spacing: 16) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.system(size: 50))
                    .foregroundStyle(.orange)
                
                Text("需要日历访问权限")
                    .font(.headline)
                
                Text("请允许访问日历以同步您的日程")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                
                Button("请求权限") {
                    requestPermission()
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
    }
    
    private var calendarListSection: some View {
        Section {
            ForEach(syncService.calendars) { calendar in
                Button {
                    toggleCalendar(calendar.id)
                } label: {
                    HStack {
                        Circle()
                            .fill(Color(hex: calendar.color))
                            .frame(width: 12, height: 12)
                        
                        Text(calendar.title)
                            .foregroundStyle(.primary)
                        
                        Spacer()
                        
                        if selectedCalendarIds.contains(calendar.id) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.blue)
                        }
                    }
                }
            }
        } header: {
            Text("显示的日历")
        }
    }
    
    private var syncStatusSection: some View {
        Section {
            HStack {
                Text("上次同步")
                Spacer()
                if let lastSync = syncService.lastSyncTime {
                    Text(lastSync, style: .relative)
                        .foregroundStyle(.secondary)
                } else {
                    Text("从未同步")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
    
    private var syncButtonSection: some View {
        Section {
            Button {
                syncNow()
            } label: {
                HStack {
                    Spacer()
                    if isSyncing {
                        ProgressView()
                            .padding(.trailing, 8)
                    }
                    Text(isSyncing ? "同步中..." : "立即同步")
                        .fontWeight(.medium)
                    Spacer()
                }
            }
            .disabled(isSyncing)
        }
    }
    
    private func setupView() {
        syncService.fetchAllCalendars()
        selectedCalendarIds = Set(syncService.visibleCalendarIdentifiers)
    }
    
    private func toggleCalendar(_ id: String) {
        if selectedCalendarIds.contains(id) {
            selectedCalendarIds.remove(id)
        } else {
            selectedCalendarIds.insert(id)
        }
    }
    
    private func requestPermission() {
        Task {
            let granted = await syncService.requestAccess()
            if granted {
                syncService.fetchAllCalendars()
                selectedCalendarIds = Set(syncService.visibleCalendarIdentifiers)
            } else {
                showingPermissionAlert = true
            }
        }
    }
    
    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    private func saveAndDismiss() {
        syncService.visibleCalendarIdentifiers = Array(selectedCalendarIds)
        dismiss()
    }
    
    private func syncNow() {
        isSyncing = true
        
        let calendar = Calendar.current
        let now = Date()
        let startDate = calendar.date(byAdding: .month, value: -6, to: now) ?? now
        let endDate = calendar.date(byAdding: .month, value: 6, to: now) ?? now
        
        Task {
            await syncService.syncToLocalCache(
                modelContext: modelContext,
                from: startDate,
                to: endDate
            )
            await MainActor.run {
                isSyncing = false
            }
        }
    }
}
#Preview {
    CalendarSelectionView()
        .modelContainer(for: Schedule.self, inMemory: true)
}
