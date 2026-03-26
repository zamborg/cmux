import Foundation
import SwiftUI

/// A Session represents a work stream (analogous to an iTerm2 window).
/// Each Session contains multiple Workspaces (analogous to iTerm2 tabs within a window).
/// Each Workspace contains split panes via its BonsplitController.
///
/// Hierarchy: Session → [Workspace] → [Split Panes with Panels]
@MainActor
final class Session: Identifiable, ObservableObject {
    let id: UUID
    @Published var title: String
    @Published var customTitle: String?
    @Published var customColor: String?
    @Published var isPinned: Bool = false
    @Published var workspaceIds: [UUID] = []
    @Published var selectedWorkspaceId: UUID?

    init(
        id: UUID = UUID(),
        title: String = String(localized: "session.default.title", defaultValue: "Session"),
        workspaceIds: [UUID] = [],
        selectedWorkspaceId: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.workspaceIds = workspaceIds
        self.selectedWorkspaceId = selectedWorkspaceId ?? workspaceIds.first
    }

    /// The display title for the sidebar, preferring customTitle over title.
    var displayTitle: String {
        let custom = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return custom.isEmpty ? title : custom
    }

    func addWorkspace(_ workspaceId: UUID) {
        guard !workspaceIds.contains(workspaceId) else { return }
        workspaceIds.append(workspaceId)
        if selectedWorkspaceId == nil {
            selectedWorkspaceId = workspaceId
        }
    }

    func removeWorkspace(_ workspaceId: UUID) {
        workspaceIds.removeAll { $0 == workspaceId }
        if selectedWorkspaceId == workspaceId {
            selectedWorkspaceId = workspaceIds.first
        }
    }

    func selectWorkspace(_ workspaceId: UUID) {
        guard workspaceIds.contains(workspaceId) else { return }
        selectedWorkspaceId = workspaceId
    }

    func selectNextWorkspace() {
        guard let current = selectedWorkspaceId,
              let idx = workspaceIds.firstIndex(of: current) else { return }
        let next = workspaceIds.index(after: idx)
        selectedWorkspaceId = next < workspaceIds.endIndex ? workspaceIds[next] : workspaceIds.first
    }

    func selectPreviousWorkspace() {
        guard let current = selectedWorkspaceId,
              let idx = workspaceIds.firstIndex(of: current) else { return }
        if idx > workspaceIds.startIndex {
            selectedWorkspaceId = workspaceIds[workspaceIds.index(before: idx)]
        } else {
            selectedWorkspaceId = workspaceIds.last
        }
    }

    var workspaceCount: Int { workspaceIds.count }

    func reorderWorkspace(_ workspaceId: UUID, toIndex: Int) {
        guard let fromIndex = workspaceIds.firstIndex(of: workspaceId),
              toIndex >= 0, toIndex < workspaceIds.count else { return }
        workspaceIds.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex)
    }
}

// MARK: - Session Snapshot for Persistence

struct SessionSnapshot: Codable {
    let id: UUID
    let title: String
    let customTitle: String?
    let customColor: String?
    let isPinned: Bool
    let workspaceIds: [UUID]
    let selectedWorkspaceId: UUID?
}

extension Session {
    func snapshot() -> SessionSnapshot {
        SessionSnapshot(
            id: id,
            title: title,
            customTitle: customTitle,
            customColor: customColor,
            isPinned: isPinned,
            workspaceIds: workspaceIds,
            selectedWorkspaceId: selectedWorkspaceId
        )
    }

    convenience init(from snapshot: SessionSnapshot) {
        self.init(
            id: snapshot.id,
            title: snapshot.title,
            workspaceIds: snapshot.workspaceIds,
            selectedWorkspaceId: snapshot.selectedWorkspaceId
        )
        self.customTitle = snapshot.customTitle
        self.customColor = snapshot.customColor
        self.isPinned = snapshot.isPinned
    }
}
