import SwiftUI

/// Header view for a session in the sidebar.
/// Shows the session name and provides session-level actions.
struct SessionSidebarHeaderView: View {
    @ObservedObject var session: Session
    let isSelected: Bool
    let onSelect: () -> Void
    let onAddWorkspace: () -> Void
    let onClose: () -> Void
    let canClose: Bool

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 6) {
            // Session color indicator
            if let colorHex = session.customColor {
                Circle()
                    .fill(Color(hex: colorHex) ?? Color.accentColor)
                    .frame(width: 6, height: 6)
            } else {
                Circle()
                    .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.4))
                    .frame(width: 6, height: 6)
            }

            Text(session.displayTitle)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .textCase(.uppercase)
                .lineLimit(1)

            if session.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            if isHovering {
                // Add workspace button
                Button(action: onAddWorkspace) {
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help(String(localized: "session.header.add_workspace.tooltip", defaultValue: "New Tab in Session"))
            }

            // Workspace count badge
            Text("\(session.workspaceCount)")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.primary.opacity(0.06)))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(isSelected ? Color.accentColor.opacity(0.08) : (isHovering ? Color.primary.opacity(0.04) : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in isHovering = hovering }
        .contextMenu {
            Button(String(localized: "session.context.new_workspace", defaultValue: "New Tab")) {
                onAddWorkspace()
            }

            Button(String(localized: "session.context.rename", defaultValue: "Rename Session")) {
                // TODO: implement rename
            }

            Divider()

            Button(session.isPinned
                   ? String(localized: "session.context.unpin", defaultValue: "Unpin Session")
                   : String(localized: "session.context.pin", defaultValue: "Pin Session")
            ) {
                session.isPinned.toggle()
            }

            if canClose {
                Divider()
                Button(String(localized: "session.context.close", defaultValue: "Close Session"), role: .destructive) {
                    onClose()
                }
            }
        }
        .padding(.top, 6)
    }
}

// MARK: - Color from hex helper

private extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        guard hexSanitized.count == 6,
              let rgb = UInt64(hexSanitized, radix: 16) else {
            return nil
        }

        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}
