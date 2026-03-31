import SwiftUI
import Foundation
import AppKit

/// Horizontal tab bar that shows workspaces within the currently selected session.
/// This sits between the titlebar and the workspace content area, providing the
/// second dimension of the zmux 2D workspace model.
///
/// Visual hierarchy: Sidebar (sessions) → SessionTabBar (workspaces) → Split Panes
struct SessionTabBarView: View {
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme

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

    private var shouldShowTabBar: Bool {
        session != nil
    }

    var body: some View {
        if shouldShowTabBar {
            tabBarContent
        }
    }

    private var tabBarContent: some View {
        HStack(spacing: 10) {
            if let session {
                HStack(spacing: 6) {
                    Image(systemName: "rectangle.3.group")
                        .font(.system(size: 11, weight: .semibold))
                    Text(session.displayTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(sessionBadgeForegroundColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(sessionBadgeBackgroundColor)
                )
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(sessionBadgeBorderColor, lineWidth: 1)
                }
                .padding(.leading, 8)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(workspaces) { workspace in
                        SessionTabItemView(
                            workspace: workspace,
                            isSelected: workspace.id == selectedWorkspaceId,
                            colorScheme: colorScheme,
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
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(addButtonForegroundColor)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(addButtonBackgroundColor)
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(addButtonBorderColor, lineWidth: 1)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 8)
            .help(String(localized: "session.tabbar.new_workspace.tooltip", defaultValue: "New Tab"))
        }
        .frame(height: 40)
        .background(sessionTabBarBackground)
        .overlay {
            Rectangle()
                .fill(sessionTabBarTopHighlight)
                .frame(height: 1)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(sessionTabBarBorder)
                .frame(height: 1)
        }
    }

    private var sessionTabBarBackground: some View {
        Rectangle()
            .fill(sessionTabBarFill)
    }

    private var sessionTabBarFill: Color {
        cmuxChromeSurfaceColor(for: colorScheme)
    }

    private var sessionTabBarBorder: Color {
        cmuxChromeBorderColor(for: colorScheme)
    }

    private var sessionTabBarTopHighlight: Color {
        Color.white.opacity(colorScheme == .dark ? 0.06 : 0.18)
    }

    private var sessionBadgeBackgroundColor: Color {
        cmuxChromeAccentFillColor(for: colorScheme, emphasis: 1.2)
    }

    private var sessionBadgeBorderColor: Color {
        cmuxChromeAccentStrokeColor(for: colorScheme, emphasis: 1.25)
    }

    private var sessionBadgeForegroundColor: Color {
        cmuxChromePrimaryForegroundColor(for: colorScheme)
    }

    private var addButtonBackgroundColor: Color {
        cmuxChromeElevatedColor(for: colorScheme)
    }

    private var addButtonBorderColor: Color {
        cmuxChromeBorderColor(for: colorScheme, emphasis: 0.85)
    }

    private var addButtonForegroundColor: Color {
        cmuxChromePrimaryForegroundColor(for: colorScheme)
    }
}

/// Individual tab item within the session tab bar.
struct SessionTabItemView: View {
    @ObservedObject var workspace: Workspace
    let isSelected: Bool
    let colorScheme: ColorScheme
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
        .padding(.vertical, 6)
        .frame(minWidth: 60, maxWidth: 180)
        .foregroundStyle(isSelected ? .primary : .secondary)
        .background(tabBackground)
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(tabBorderColor, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
                promptRenameWorkspace()
            }
        }
    }

    private func promptRenameWorkspace() {
        let alert = NSAlert()
        alert.messageText = String(localized: "dialog.renameTab.title", defaultValue: "Rename Tab")
        alert.informativeText = String(localized: "dialog.renameTab.message", defaultValue: "Enter a custom name for this tab.")
        let input = NSTextField(string: workspace.customTitle ?? workspace.title)
        input.placeholderString = String(localized: "dialog.renameTab.placeholder", defaultValue: "Tab name")
        input.frame = NSRect(x: 0, y: 0, width: 320, height: 24)
        alert.accessoryView = input
        alert.addButton(withTitle: String(localized: "common.rename", defaultValue: "Rename"))
        alert.addButton(withTitle: String(localized: "common.cancel", defaultValue: "Cancel"))

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let trimmed = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        workspace.setCustomTitle(trimmed.isEmpty ? nil : trimmed)
    }

    @ViewBuilder
    private var tabBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(selectedFillColor)
        } else if isHovering {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hoverFillColor)
        }
    }

    private var selectedFillColor: Color {
        cmuxChromeAccentFillColor(for: colorScheme)
    }

    private var hoverFillColor: Color {
        cmuxChromeHoverFillColor(for: colorScheme)
    }

    private var tabBorderColor: Color {
        if isSelected {
            return cmuxChromeAccentStrokeColor(for: colorScheme, emphasis: 1.25)
        }
        return cmuxChromeBorderColor(for: colorScheme, emphasis: isHovering ? 0.65 : 0)
    }
}

/// Sidebar item view for a Session (replaces the per-workspace TabItemView in the sidebar).
/// This is a simplified version showing the session name, workspace count, and active workspace.
struct SessionSidebarItemView: View {
    @ObservedObject var session: Session
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    let isSelected: Bool
    let onSelect: () -> Void
    let onAddWorkspace: () -> Void
    let onClose: () -> Void
    let canClose: Bool
    let unreadCount: Int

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
                if unreadCount > 0 {
                    ZStack {
                        Circle()
                            .fill(Color.accentColor)
                        Text("\(min(unreadCount, 99))")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 16, height: 16)
                }

                    Text(session.displayTitle)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .lineLimit(1)
                    .foregroundStyle(isSelected ? sessionPrimaryForegroundColor : sessionSecondaryForegroundColor)

                Spacer()

                if isHovering {
                    Button(action: onAddWorkspace) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "session.header.add_workspace.tooltip", defaultValue: "New Tab in Session"))
                }

                if session.workspaceCount > 1 {
                    Text("\(session.workspaceCount)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(sessionSecondaryForegroundColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(countBadgeBackgroundColor))
                }
            }

            if let subtitle = activeWorkspaceTitle {
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(sessionSecondaryForegroundColor)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(sessionBackgroundColor)
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(selectionStripColor)
                .frame(width: 3)
                .padding(.vertical, 8)
                .opacity(isSelected ? 1 : 0)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(sessionBorderColor, lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in isHovering = hovering }
        .contextMenu {
            Button(String(localized: "session.sidebar.context.new_workspace", defaultValue: "New Tab in Session")) {
                onAddWorkspace()
            }
            Divider()
            Button(String(localized: "session.sidebar.context.rename", defaultValue: "Rename Session")) {
                promptRenameSession()
            }
            if canClose {
                Button(String(localized: "session.sidebar.context.close", defaultValue: "Close Session")) {
                    onClose()
                }
            }
        }
    }

    private func promptRenameSession() {
        let alert = NSAlert()
        alert.messageText = String(localized: "dialog.renameSession.title", defaultValue: "Rename Session")
        alert.informativeText = String(localized: "dialog.renameSession.message", defaultValue: "Enter a custom name for this session.")
        let input = NSTextField(string: session.customTitle ?? session.title)
        input.placeholderString = String(localized: "dialog.renameSession.placeholder", defaultValue: "Session name")
        input.frame = NSRect(x: 0, y: 0, width: 320, height: 24)
        alert.accessoryView = input
        alert.addButton(withTitle: String(localized: "common.rename", defaultValue: "Rename"))
        alert.addButton(withTitle: String(localized: "common.cancel", defaultValue: "Cancel"))

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let trimmed = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        sessionManager.setSessionTitle(session.id, title: trimmed)
    }

    private var sessionBackgroundColor: Color {
        if isSelected {
            return cmuxChromeAccentFillColor(for: colorScheme)
        }
        if isHovering {
            return cmuxChromeHoverFillColor(for: colorScheme)
        }
        return Color.clear
    }

    private var sessionBorderColor: Color {
        if isSelected {
            return cmuxChromeAccentStrokeColor(for: colorScheme)
        }
        return cmuxChromeBorderColor(for: colorScheme, emphasis: isHovering ? 0.55 : 0)
    }

    private var selectionStripColor: Color {
        Color(nsColor: cmuxAccentNSColor(for: colorScheme))
    }

    private var countBadgeBackgroundColor: Color {
        cmuxChromeHoverFillColor(for: colorScheme)
    }

    private var sessionPrimaryForegroundColor: Color {
        cmuxChromePrimaryForegroundColor(for: colorScheme)
    }

    private var sessionSecondaryForegroundColor: Color {
        cmuxChromeSecondaryForegroundColor(for: colorScheme)
    }
}
