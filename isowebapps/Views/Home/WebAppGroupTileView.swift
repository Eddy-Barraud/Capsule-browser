import SwiftUI

struct WebAppGroupTileView: View {
    let group: WebAppGroup
    var resolvedItems: [WebAppItem]? = nil
    var isCollapsed: Bool = false
    var onToggleCollapse: () -> Void = {}
    let onStartApp: (WebAppItem) -> Void
    let onResumeApp: (WebAppItem) -> Void
    let onClearDataApp: (WebAppItem) -> Void
    let onDeleteApp: (WebAppItem) -> Void
    let onEditGroup: () -> Void
    let onDeleteGroup: () -> Void
    
    private var uniqueSortedItems: [WebAppItem] {
        if let resolvedItems {
            return resolvedItems
        }
        let source = group.items ?? []
        var seenIDs = Set<UUID>()
        var result: [WebAppItem] = []
        for app in source.sorted(by: { $0.displayOrder < $1.displayOrder }) {
            if !seenIDs.contains(app.id) {
                seenIDs.insert(app.id)
                result.append(app)
            }
        }
        return result
    }
    
    var body: some View {
        let items = uniqueSortedItems
        let cardCornerRadius: CGFloat = isCollapsed ? 16 : 32
        VStack(alignment: .leading, spacing: isCollapsed ? 0 : 12) {
            HStack(spacing: 12) {
                Button(action: onToggleCollapse) {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: isCollapsed ? 11 : 12, weight: .bold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(isCollapsed ? -90 : 0))
                            .frame(width: isCollapsed ? 24 : 28, height: isCollapsed ? 24 : 28)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(Circle())

                        Text(group.name)
                            .font(isCollapsed ? .system(size: 16, weight: .bold) : .title2.bold())
                            .lineLimit(1)

                        Text("\(items.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(Capsule())
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(isCollapsed ? "Expand Group" : "Collapse Group")
                .accessibilityLabel(isCollapsed ? "Expand \(group.name)" : "Collapse \(group.name)")

                Spacer()
                
                Button(action: onEditGroup) {
                    Image(systemName: "gearshape")
                        .font(.system(size: isCollapsed ? 14 : 16, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Group Settings")
                
                Button(role: .destructive, action: onDeleteGroup) {
                    Image(systemName: "trash")
                        .font(.system(size: isCollapsed ? 14 : 16, weight: .medium))
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
                .help("Delete Group")
            }
            .padding(.horizontal, isCollapsed ? 14 : 16)
            .padding(.top, isCollapsed ? 8 : 16)
            .padding(.bottom, isCollapsed ? 8 : 0)
            
            if !isCollapsed {
                if !items.isEmpty {
                    VStack(spacing: 16) {
                        ForEach(items) { app in
                            WebAppTileView(
                                app: app,
                                onStart: { onStartApp(app) },
                                onResume: { onResumeApp(app) },
                                onClearData: { onClearDataApp(app) },
                                onDelete: { onDeleteApp(app) }
                            )
                        }
                    }
                    .padding(16)
                } else {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "square.grid.2x2")
                                .font(.system(size: 24))
                                .foregroundStyle(.secondary)
                            Text("No capsules in this group yet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Button(action: onEditGroup) {
                                Label("Add Capsules", systemImage: "plus.circle")
                                    .font(.footnote.weight(.medium))
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 24)
                        Spacer()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: isCollapsed ? .infinity : nil, alignment: isCollapsed ? .leading : .topLeading)
        .background(
            RoundedRectangle(cornerRadius: cardCornerRadius)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cardCornerRadius)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius))
    }
}

