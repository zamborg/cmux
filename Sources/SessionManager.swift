import Foundation
import SwiftUI
import Combine

/// SessionManager provides the 2D grouping layer on top of TabManager.
///
/// It groups TabManager's flat workspace list into Sessions, where each Session
/// is a work stream (like an iTerm2 window) containing multiple Workspaces
/// (like iTerm2 tabs within that window).
///
/// The SessionManager acts as the source of truth for session grouping and selection,
/// while TabManager remains the source of truth for workspace lifecycle and content.
@MainActor
final class SessionManager: ObservableObject {
    @Published var sessions: [Session] = []
    @Published var selectedSessionId: UUID?

    weak var tabManager: TabManager?
    private var cancellables = Set<AnyCancellable>()

    var selectedSession: Session? {
        sessions.first { $0.id == selectedSessionId }
    }

    /// The currently active workspace (selected workspace within the selected session).
    var activeWorkspace: Workspace? {
        guard let session = selectedSession,
              let workspaceId = session.selectedWorkspaceId,
              let tabManager else { return nil }
        return tabManager.tabs.first { $0.id == workspaceId }
    }

    /// All workspaces across all sessions, preserving session order then workspace order.
    var allWorkspaceIds: [UUID] {
        sessions.flatMap { $0.workspaceIds }
    }

    init() {}

    func configure(tabManager: TabManager) {
        self.tabManager = tabManager

        // Create initial session from existing workspaces if none exist
        if sessions.isEmpty && !tabManager.tabs.isEmpty {
            let session = Session(
                title: String(localized: "session.default.title", defaultValue: "Session"),
                workspaceIds: tabManager.tabs.map { $0.id },
                selectedWorkspaceId: tabManager.selectedTabId
            )
            sessions = [session]
            selectedSessionId = session.id
        }

        // Observe tabManager changes to keep sessions in sync
        tabManager.$tabs
            .sink { [weak self] tabs in
                self?.reconcileWorkspaces(tabs: tabs)
            }
            .store(in: &cancellables)
    }

    // MARK: - Session Lifecycle

    /// Create a new session with a fresh workspace.
    @discardableResult
    func addSession(
        title: String? = nil,
        workingDirectory: String? = nil,
        initialTerminalCommand: String? = nil,
        initialTerminalEnvironment: [String: String] = [:],
        eagerLoadTerminal: Bool = false,
        select: Bool = true
    ) -> Session {
        guard let tabManager else {
            let session = Session(title: title ?? String(localized: "session.default.title", defaultValue: "Session"))
            sessions.append(session)
            if select { selectedSessionId = session.id }
            return session
        }

        let workspace = tabManager.addWorkspace(
            workingDirectory: workingDirectory,
            initialTerminalCommand: initialTerminalCommand,
            initialTerminalEnvironment: initialTerminalEnvironment,
            select: false,
            eagerLoadTerminal: eagerLoadTerminal
        )
        let sessionTitle = title ?? String(
            localized: "session.numbered.title",
            defaultValue: "Session \(sessions.count + 1)"
        )
        let session = Session(
            title: sessionTitle,
            workspaceIds: [workspace.id],
            selectedWorkspaceId: workspace.id
        )
        sessions.append(session)

        if select {
            selectSession(session.id)
        }

        return session
    }

    /// Close a session and all its workspaces.
    func closeSession(_ sessionId: UUID) {
        guard let sessionIndex = sessions.firstIndex(where: { $0.id == sessionId }),
              let tabManager else { return }

        let session = sessions[sessionIndex]

        // Don't close the last session
        guard sessions.count > 1 else { return }

        // Close all workspaces in this session
        for workspaceId in session.workspaceIds {
            if let workspace = tabManager.tabs.first(where: { $0.id == workspaceId }) {
                tabManager.closeWorkspace(workspace)
            }
        }

        sessions.remove(at: sessionIndex)

        // Select adjacent session
        if selectedSessionId == sessionId {
            let newIndex = min(sessionIndex, sessions.count - 1)
            selectSession(sessions[newIndex].id)
        }
    }

    /// Select a session and activate its selected workspace.
    func selectSession(_ sessionId: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionId }),
              let tabManager else { return }

        selectedSessionId = sessionId

        // Activate the session's selected workspace in TabManager
        if let workspaceId = session.selectedWorkspaceId {
            tabManager.selectedTabId = workspaceId
        }
    }

    func selectNextSession() {
        guard let currentId = selectedSessionId,
              let idx = sessions.firstIndex(where: { $0.id == currentId }) else { return }
        let next = sessions.index(after: idx)
        let nextSession = next < sessions.endIndex ? sessions[next] : sessions.first!
        selectSession(nextSession.id)
    }

    func selectPreviousSession() {
        guard let currentId = selectedSessionId,
              let idx = sessions.firstIndex(where: { $0.id == currentId }) else { return }
        if idx > sessions.startIndex {
            selectSession(sessions[sessions.index(before: idx)].id)
        } else {
            selectSession(sessions.last!.id)
        }
    }

    // MARK: - Workspace Lifecycle within Sessions

    /// Add a new workspace to a specific session.
    @discardableResult
    func addWorkspaceToSession(
        _ sessionId: UUID,
        workingDirectory: String? = nil,
        initialTerminalCommand: String? = nil,
        initialTerminalEnvironment: [String: String] = [:],
        select: Bool = true,
        eagerLoadTerminal: Bool = false
    ) -> Workspace? {
        guard let session = sessions.first(where: { $0.id == sessionId }),
              let tabManager else { return nil }

        let workspace = tabManager.addWorkspace(
            workingDirectory: workingDirectory,
            initialTerminalCommand: initialTerminalCommand,
            initialTerminalEnvironment: initialTerminalEnvironment,
            select: false,
            eagerLoadTerminal: eagerLoadTerminal
        )
        session.addWorkspace(workspace.id)

        if select {
            selectWorkspaceInSession(sessionId, workspaceId: workspace.id)
        }

        return workspace
    }

    /// Add a new workspace to the currently selected session.
    @discardableResult
    func addWorkspaceToCurrentSession(
        workingDirectory: String? = nil,
        initialTerminalCommand: String? = nil,
        initialTerminalEnvironment: [String: String] = [:],
        select: Bool = true,
        eagerLoadTerminal: Bool = false
    ) -> Workspace? {
        if let sessionId = selectedSessionId {
            return addWorkspaceToSession(
                sessionId,
                workingDirectory: workingDirectory,
                initialTerminalCommand: initialTerminalCommand,
                initialTerminalEnvironment: initialTerminalEnvironment,
                select: select,
                eagerLoadTerminal: eagerLoadTerminal
            )
        }

        if let fallbackSessionId = sessions.first?.id {
            selectedSessionId = fallbackSessionId
            return addWorkspaceToSession(
                fallbackSessionId,
                workingDirectory: workingDirectory,
                initialTerminalCommand: initialTerminalCommand,
                initialTerminalEnvironment: initialTerminalEnvironment,
                select: select,
                eagerLoadTerminal: eagerLoadTerminal
            )
        }

        let session = addSession(
            workingDirectory: workingDirectory,
            initialTerminalCommand: initialTerminalCommand,
            initialTerminalEnvironment: initialTerminalEnvironment,
            eagerLoadTerminal: eagerLoadTerminal,
            select: select
        )
        guard let workspaceId = session.selectedWorkspaceId,
              let tabManager else { return nil }
        return tabManager.tabs.first { $0.id == workspaceId }
    }

    /// Select a workspace within a session and make it the active workspace.
    func selectWorkspaceInSession(_ sessionId: UUID, workspaceId: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionId }),
              let tabManager else { return }

        session.selectWorkspace(workspaceId)
        selectedSessionId = sessionId
        tabManager.selectedTabId = workspaceId
    }

    /// Close a workspace within a session.
    func closeWorkspaceInSession(_ sessionId: UUID, workspaceId: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionId }),
              let tabManager else { return }

        // If this is the last workspace in the session, close the session
        if session.workspaceIds.count <= 1 {
            if sessions.count > 1 {
                closeSession(sessionId)
            }
            return
        }

        // Select another workspace before closing
        if session.selectedWorkspaceId == workspaceId {
            session.selectNextWorkspace()
            if let newId = session.selectedWorkspaceId {
                tabManager.selectedTabId = newId
            }
        }

        session.removeWorkspace(workspaceId)
        if let workspace = tabManager.tabs.first(where: { $0.id == workspaceId }) {
            tabManager.closeWorkspace(workspace)
        }
    }

    /// Navigate to next workspace within the current session.
    func selectNextWorkspaceInCurrentSession() {
        guard let session = selectedSession, let tabManager else { return }
        session.selectNextWorkspace()
        if let workspaceId = session.selectedWorkspaceId {
            tabManager.selectedTabId = workspaceId
        }
    }

    /// Navigate to previous workspace within the current session.
    func selectPreviousWorkspaceInCurrentSession() {
        guard let session = selectedSession, let tabManager else { return }
        session.selectPreviousWorkspace()
        if let workspaceId = session.selectedWorkspaceId {
            tabManager.selectedTabId = workspaceId
        }
    }

    // MARK: - Session Metadata

    func setSessionTitle(_ sessionId: UUID, title: String) {
        guard let session = sessions.first(where: { $0.id == sessionId }) else { return }
        session.customTitle = title.isEmpty ? nil : title
    }

    func setSessionColor(_ sessionId: UUID, color: String?) {
        guard let session = sessions.first(where: { $0.id == sessionId }) else { return }
        session.customColor = color
    }

    func toggleSessionPin(_ sessionId: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionId }) else { return }
        session.isPinned.toggle()
    }

    func reorderSession(_ sessionId: UUID, toIndex: Int) {
        guard let fromIndex = sessions.firstIndex(where: { $0.id == sessionId }),
              toIndex >= 0, toIndex < sessions.count else { return }
        sessions.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex)
    }

    // MARK: - Session for Workspace Lookup

    /// Find which session contains a given workspace.
    func session(containingWorkspace workspaceId: UUID) -> Session? {
        sessions.first { $0.workspaceIds.contains(workspaceId) }
    }

    // MARK: - Reconciliation

    /// Keep sessions in sync when TabManager's workspace list changes.
    /// Removes workspace IDs that no longer exist in TabManager.
    private func reconcileWorkspaces(tabs: [Workspace]) {
        let existingIds = Set(tabs.map { $0.id })
        let trackedIds = Set(allWorkspaceIds)

        // Remove workspace IDs that no longer exist
        for session in sessions {
            let before = session.workspaceIds.count
            session.workspaceIds.removeAll { !existingIds.contains($0) }
            if session.workspaceIds.count != before {
                if let selectedId = session.selectedWorkspaceId, !existingIds.contains(selectedId) {
                    session.selectedWorkspaceId = session.workspaceIds.first
                }
            }
        }

        // Remove empty sessions (unless it's the last one)
        while sessions.count > 1 {
            if let emptyIndex = sessions.firstIndex(where: { $0.workspaceIds.isEmpty }) {
                let emptyId = sessions[emptyIndex].id
                sessions.remove(at: emptyIndex)
                if selectedSessionId == emptyId {
                    selectedSessionId = sessions.first?.id
                }
            } else {
                break
            }
        }

        // Any new workspaces not tracked by any session get added to the selected session
        let newIds = existingIds.subtracting(trackedIds)
        if !newIds.isEmpty, let session = selectedSession {
            for tab in tabs where newIds.contains(tab.id) {
                session.addWorkspace(tab.id)
            }
        }

        // Ensure selected session's workspace selection is synced with TabManager
        if let tabManager, let selectedId = tabManager.selectedTabId {
            if let owningSession = session(containingWorkspace: selectedId) {
                if selectedSessionId != owningSession.id {
                    selectedSessionId = owningSession.id
                }
                owningSession.selectedWorkspaceId = selectedId
            }
        }
    }

    // MARK: - Persistence

    struct ManagerSnapshot: Codable {
        let sessions: [SessionSnapshot]
        let selectedSessionId: UUID?
    }

    func managerSnapshot() -> ManagerSnapshot {
        ManagerSnapshot(
            sessions: sessions.map { $0.snapshot() },
            selectedSessionId: selectedSessionId
        )
    }

    func restoreFromSnapshot(_ snapshot: ManagerSnapshot) {
        sessions = snapshot.sessions.map { Session(from: $0) }
        selectedSessionId = snapshot.selectedSessionId ?? sessions.first?.id
    }
}
