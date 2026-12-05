//
//  SavedURLListCardView.swift
//  isowebapps
//
//  Description:
//  Shared Home Screen card (`SavedURLListCardView`) and row (`SavedURLEntryRowView`)
//  reused for both Reading List and Browsing History.
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct SavedURLListCardView: View {
    let kind: SavedURLListKind
    let entries: [SavedURLEntry]
    let capsuleInfoForID: (UUID?) -> (name: String?, iconData: Data?)
    var isReordering: Bool = false
    var isCollapsed: Bool = false
    var onToggleCollapse: () -> Void = {}
    let onSelectEntry: (SavedURLEntry) -> Void
    let onDeleteEntry: (SavedURLEntry) -> Void
    let onRequestClearAll: () -> Void
    var onHeaderLongPress: (() -> Void)? = nil

    private var cardCornerRadius: CGFloat {
        isCollapsed ? 16 : 32
    }

    var body: some View {
        cardContainer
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

    @ViewBuilder
    private var cardContainer: some View {
        if isCollapsed {
            cardContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            cardContent
                .frame(maxWidth: .infinity, minHeight: 220, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: isCollapsed ? 0 : 12) {
            headerView

            if !isCollapsed {
                cardBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var headerView: some View {
        HStack(spacing: 10) {
            Button(action: onToggleCollapse) {
                HStack(spacing: 10) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: isCollapsed ? 11 : 12, weight: .bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isCollapsed ? -90 : 0))
                        .frame(width: isCollapsed ? 24 : 28, height: isCollapsed ? 24 : 28)
                        .background(Color.primary.opacity(0.08))
                        .clipShape(Circle())

                    Image(systemName: kind.iconName)
                        .font(.system(size: isCollapsed ? 15 : 18, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Text(kind.title)
                        .font(isCollapsed ? .system(size: 16, weight: .bold) : .title2.bold())
                        .lineLimit(1)

                    if !entries.isEmpty {
                        Text("\(entries.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(Capsule())
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isCollapsed ? "Expand \(kind.title)" : "Collapse \(kind.title)")
            .accessibilityLabel(isCollapsed ? "Expand \(kind.title)" : "Collapse \(kind.title)")

            Spacer()

            Button(role: .destructive, action: onRequestClearAll) {
                HStack(spacing: 4) {
                    Image(systemName: "trash")
                        .font(.system(size: isCollapsed ? 13 : 14, weight: .medium))
                    Text("Clear")
                        .font(.system(size: isCollapsed ? 12 : 13, weight: .medium))
                }
                .foregroundColor(entries.isEmpty ? .secondary.opacity(0.4) : .red)
            }
            .buttonStyle(.plain)
            .disabled(entries.isEmpty)
            .help("Clear all \(kind.title.lowercased()) items")
        }
        .padding(.horizontal, isCollapsed ? 14 : 16)
        .padding(.top, isCollapsed ? 8 : 16)
        .padding(.bottom, isCollapsed ? 8 : 0)
        .contentShape(Rectangle())
        #if os(iOS)
        .onLongPressGesture {
            onHeaderLongPress?()
        }
        #endif
    }

    @ViewBuilder
    private var cardBody: some View {
        if entries.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: kind.emptyStateIcon)
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                Text(kind.emptyStateTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(kind.emptyStateSubtitle)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 12)
        } else {
            List {
                ForEach(entries) { entry in
                    let info = capsuleInfoForID(entry.capsuleId)
                    SavedURLEntryRowView(
                        entry: entry,
                        showsTimestamp: kind.showsTimestamp,
                        removeActionTitle: kind.removeSingleActionTitle,
                        resolvedCapsuleName: info.name ?? entry.capsuleName,
                        fallbackCapsuleIconData: info.iconData,
                        onOpen: {
                            onSelectEntry(entry)
                        },
                        onDelete: {
                            onDeleteEntry(entry)
                        }
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            onDeleteEntry(entry)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 10)
            .padding(.bottom, 8)
            .allowsHitTesting(!isReordering)
        }
    }
}

struct SavedURLEntryRowView: View {
    @Environment(\.modelContext) private var modelContext
    let entry: SavedURLEntry
    let showsTimestamp: Bool
    let removeActionTitle: String
    let resolvedCapsuleName: String?
    let fallbackCapsuleIconData: Data?
    let onOpen: () -> Void
    let onDelete: () -> Void

    private var iconDataToRender: Data? {
        if let ownIcon = entry.iconData, !ownIcon.isEmpty {
            return ownIcon
        }
        if let fallbackCapsuleIconData,
           !fallbackCapsuleIconData.isEmpty,
           resolvedCapsuleName != nil {
            return fallbackCapsuleIconData
        }
        return nil
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                #if DEBUG
                print("[BrowsingLists] Row clicked (\(entry.listKind.rawValue)): id=\(entry.id), title='\(entry.displayTitle)', url='\(entry.urlString)', capsuleId=\(entry.capsuleId?.uuidString ?? "nil")")
                #endif
                onOpen()
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        if let platformImage = IconImageCache.image(for: entry.id, data: iconDataToRender) {
                            Image(platformImage: platformImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 28, height: 28)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        } else {
                            Image(systemName: "globe")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.blue)
                                .frame(width: 28, height: 28)
                                .background(Color.blue.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.displayTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        HStack(spacing: 5) {
                            Text(entry.displayURL)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            if let capsuleLabel = resolvedCapsuleName, !capsuleLabel.isEmpty {
                                Text("• \(capsuleLabel)")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                            }
                        }
                    }

                    Spacer(minLength: 6)

                    if showsTimestamp {
                        Text(BrowsingListsManager.formattedHistoryTimestamp(entry.createdAt))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(role: .destructive) {
                #if DEBUG
                print("[BrowsingLists] Delete cross clicked (\(entry.listKind.rawValue)): id=\(entry.id), url='\(entry.urlString)'")
                #endif
                onDelete()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.red)
                    .frame(width: 22, height: 22)
                    .background(Color.red.opacity(0.12))
                    .clipShape(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(removeActionTitle)
            .accessibilityLabel(removeActionTitle)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlassCard(cornerRadius: 16)
        .contextMenu {
            Button {
                #if DEBUG
                print("[BrowsingLists] Context menu Open clicked (\(entry.listKind.rawValue)): id=\(entry.id), url='\(entry.urlString)'")
                #endif
                onOpen()
            } label: {
                Label("Open URL", systemImage: "arrow.up.right.square")
            }

            Button {
                copyURLToPasteboard()
            } label: {
                Label("Copy URL", systemImage: "doc.on.doc")
            }

            Divider()

            Button(role: .destructive) {
                onDelete()
            } label: {
                Label(removeActionTitle, systemImage: "trash")
            }
        }
        .task(id: entry.id) {
            if entry.iconData == nil {
                await BrowsingListsManager.shared.backfillIconIfNeeded(for: entry, in: modelContext)
            }
        }
    }

    private func copyURLToPasteboard() {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(entry.urlString, forType: .string)
        #else
        UIPasteboard.general.string = entry.urlString
        #endif
    }
}
