import SwiftUI
import Foundation

/// Horizontal tab bar that shows workspaces within the currently selected session.
/// This sits between the titlebar and the workspace content area, providing the
/// second dimension of the zmux 2D workspace model.
///
/// Visual hierarchy: Sidebar (sessions) → SessionTabBar (workspaces) → Split Panes
struct SessionTabBarView: View {
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var sessionManager: SessionManager

    let sessionId: UUID

    private var session: Session? {
        sessionManager.sessions.first { $0.id == sessionId }
    }

    private var workspaces: [Workspace] {
        guard let session else { return [] }
        return session.workspaceIds.compactMap { wsId in
            tabManager.tabs.first { $0.id == wsId }
        }
    }

    private var selectedWorkspaceId: UUID? {
        session?.selectedWorkspaceId
    }

    // Only show the tab bar when there are multiple workspaces in the session
    private var shouldShowTabBar: Bool {
        guard let session else { return false }
        return session.workspaceIds.count > 1
    }

    var body: some View {
        if shouldShowTabBar {
            tabBarContent
        }
    }

    private var tabBarContent: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 1) {
                    ForEach(workspaces) { workspace in
                        SessionTabItemView(
                            workspace: workspace,
                            isSelected: workspace.id == selectedWorkspaceId,
                            onSelect: {
                                sessionManager.selectWorkspaceInSession(sessionId, workspaceId: workspace.id)
                            },
                            onClose: {
                                sessionManager.closeWorkspaceInSession(sessionId, workspaceId: workspace.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 4)
            }

            Spacer()

            // New workspace button
            Button(action: {
                sessionManager.addWorkspaceToSession(sessionId, select: true)
            }) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)
            .help(String(localized: "session.tabbar.new_workspace.tooltip", defaultValue: "New Tab"))
        }
        .frame(height: 30)
        .background(sessionTabBarBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 0.5)
        }
    }

    private var sessionTabBarBackground: some View {
        // Use a slightly lighter/darker shade of the terminal background
        // to visually separate the tab bar from the content
        Color(nsColor: GhosttyBackgroundTheme.currentColor())
            .opacity(0.85)
            .background(.ultraThinMaterial)
    }
}

/// Individual tab item within the session tab bar.
struct SessionTabItemView: View {
    @ObservedObject var workspace: Workspace
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    @State private var isHovering = false

    private var tabTitle: String {
        let custom = workspace.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !custom.isEmpty { return custom }
        let title = workspace.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? String(localized: "session.tab.default_title", defaultValue: "Terminal") : title
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(tabTitle)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)
                .truncationMode(.tail)

            if isHovering || isSelected {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .frame(width: 14, height: 14)
                        .background(
                            Circle()
                                .fill(Color.primary.opacity(isHovering ? 0.1 : 0))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(minWidth: 60, maxWidth: 180)
        .foregroundStyle(isSelected ? .primary : .secondary)
        .background(tabBackground)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture(perform: onSelect)
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button(String(localized: "session.tab.context.close", defaultValue: "Close Tab")) {
                onClose()
            }
            Divider()
            Button(String(localized: "session.tab.context.rename", defaultValue: "Rename Tab")) {
                // TODO: implement rename
            }
        }
    }

    @ViewBuilder
    private var tabBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(0.12))
        } else if isHovering {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(0.06))
        }
    }
}

/// Sidebar item view for a Session (replaces the per-workspace TabItemView in the sidebar).
/// This is a simplified version showing the session name, workspace count, and active workspace.
struct SessionSidebarItemView: View {
    @ObservedObject var session: Session
    @EnvironmentObject var tabManager: TabManager
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovering = false

    private var activeWorkspaceTitle: String? {
        guard let wsId = session.selectedWorkspaceId,
              let ws = tabManager.tabs.first(where: { $0.id == wsId }) else { return nil }
        let custom = ws.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !custom.isEmpty { return custom }
        let title = ws.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(session.displayTitle)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .foregroundStyle(isSelected ? .primary : .secondary)

                Spacer()

                if session.workspaceCount > 1 {
                    Text("\(session.workspaceCount)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                }
            }

            if let subtitle = activeWorkspaceTitle {
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor.opacity(0.2) : (isHovering ? Color.primary.opacity(0.06) : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in isHovering = hovering }
        .contextMenu {
            Button(String(localized: "session.sidebar.context.new_workspace", defaultValue: "New Tab in Session")) {
                // Will be wired up by the parent
            }
            Divider()
            Button(String(localized: "session.sidebar.context.rename", defaultValue: "Rename Session")) {
                // TODO: implement rename
            }
            if !session.isPinned {
                Button(String(localized: "session.sidebar.context.close", defaultValue: "Close Session")) {
                    // Will be wired up by the parent
                }
            }
        }
    }
}
