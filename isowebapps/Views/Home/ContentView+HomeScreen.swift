//
//  ContentView+HomeScreen.swift
//  isowebapps
//
//  Description:
//  Home Screen grid, empty state, and layout snapshot computation for `ContentView`.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#endif

private nonisolated struct HomeBoardWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private nonisolated struct HomeBoardItemHeightsKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct HomeScreenLayoutSnapshot {
    let uniqueGroups: [WebAppGroup]
    let itemsByGroupID: [UUID: [WebAppItem]]
    let standaloneApps: [WebAppItem]
    let homeGridItems: [HomeGridItem]
    let readingListEntries: [SavedURLEntry]
    let historyEntries: [SavedURLEntry]
    let capsulesByID: [UUID: WebAppItem]
}

extension ContentView {
    var isDragDropEnabled: Bool {
        #if os(macOS)
        return true
        #else
        return isReordering
        #endif
    }
    
    private var homeBentoLayout: HomeBentoGridLayout {
        #if os(macOS)
        HomeBentoGridLayout(minColumnWidth: 360, horizontalSpacing: 20, verticalSpacing: 16)
        #else
        HomeBentoGridLayout(minColumnWidth: nil, horizontalSpacing: 16, verticalSpacing: 14)
        #endif
    }

    private var collapsedGroupIDs: Set<UUID> {
        HomeCardCollapseStore.decodeIDs(collapsedGroupIDsRaw)
    }

    private func toggleGroupCollapsed(_ groupID: UUID) {
        materializeCurrentColumnsIfNeeded(for: computeHomeLayoutSnapshot())
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            collapsedGroupIDsRaw = HomeCardCollapseStore.toggle(id: groupID, in: collapsedGroupIDsRaw)
        }
    }

    private func isURLListCollapsed(_ kind: SavedURLListKind) -> Bool {
        switch kind {
        case .readingList: return isReadingListCollapsed
        case .history: return isHistoryCollapsed
        }
    }

    private func toggleURLListCollapsed(_ kind: SavedURLListKind) {
        materializeCurrentColumnsIfNeeded(for: computeHomeLayoutSnapshot())
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            switch kind {
            case .readingList: isReadingListCollapsed.toggle()
            case .history: isHistoryCollapsed.toggle()
            }
        }
    }

    private func currentBoardMetrics() -> (minColumnWidth: CGFloat?, hSpacing: CGFloat, vSpacing: CGFloat, hPadding: CGFloat, topPadding: CGFloat) {
        #if os(macOS)
        return (360, 20, 16, 20, 16)
        #else
        return (nil, 16, 14, 20, 16)
        #endif
    }

    private func buildItemSizings(
        snapshot: HomeScreenLayoutSnapshot,
        columnAssignments: [String: Int],
        metrics: (minColumnWidth: CGFloat?, hSpacing: CGFloat, vSpacing: CGFloat, hPadding: CGFloat, topPadding: CGFloat)
    ) -> (sizings: [BentoItemSizing], resolvedHeights: [String: CGFloat], unitRowHeight: CGFloat) {
        var measuredUnitHeight: CGFloat = 0
        for item in snapshot.homeGridItems {
            if case .app = item, let h = homeItemHeightsByID[item.id], h > 0 {
                measuredUnitHeight = max(measuredUnitHeight, h)
            }
        }
        let unitRowHeight = measuredUnitHeight > 0 ? measuredUnitHeight : 118
        let halfHeight = HomeBentoGridLayout.collapsedRibbonHeight(unitRowHeight: unitRowHeight, verticalSpacing: metrics.vSpacing)

        var resolvedHeights: [String: CGFloat] = [:]
        var sizings: [BentoItemSizing] = []
        sizings.reserveCapacity(snapshot.homeGridItems.count)

        for item in snapshot.homeGridItems {
            let isCollapsed: Bool
            let usesNaturalHeight: Bool
            let rowSpan: Int
            let fallbackHeight: CGFloat

            switch item {
            case .group(let group):
                isCollapsed = collapsedGroupIDs.contains(group.id)
                usesNaturalHeight = !isCollapsed
                rowSpan = 1
                if isCollapsed {
                    fallbackHeight = halfHeight
                } else {
                    let count = (snapshot.itemsByGroupID[group.id] ?? []).count
                    fallbackHeight = CGFloat(max(1, count)) * (unitRowHeight + 16) + 64
                }
            case .urlList(let kind):
                isCollapsed = isURLListCollapsed(kind)
                usesNaturalHeight = false
                rowSpan = isCollapsed ? 1 : 2
                fallbackHeight = isCollapsed ? halfHeight : (2 * unitRowHeight + metrics.vSpacing)
            case .app:
                isCollapsed = false
                usesNaturalHeight = false
                rowSpan = 1
                fallbackHeight = unitRowHeight
            }

            let height = homeItemHeightsByID[item.id] ?? fallbackHeight
            resolvedHeights[item.id] = height
            sizings.append(
                BentoItemSizing(
                    rowSpan: rowSpan,
                    isCollapsed: isCollapsed,
                    usesNaturalHeight: usesNaturalHeight,
                    measuredHeight: height,
                    preferredColumn: columnAssignments[item.id]
                )
            )
        }
        return (sizings, resolvedHeights, unitRowHeight)
    }

    private func materializeCurrentColumnsIfNeeded(for snapshot: HomeScreenLayoutSnapshot) {
        guard homeBoardWidth > 0, !snapshot.homeGridItems.isEmpty else { return }
        let metrics = currentBoardMetrics()
        let innerWidth = max(1, homeBoardWidth - 2 * metrics.hPadding)
        let (colCount, _) = HomeBoardReorderEngine.resolveColumns(
            innerWidth: innerWidth,
            minColumnWidth: metrics.minColumnWidth,
            horizontalSpacing: metrics.hSpacing
        )
        guard colCount > 1 else { return }
        let currentAssignments = HomeCardColumnStore.assignments(forColumnCount: colCount, in: columnAssignmentsRaw)
        let itemIDs = snapshot.homeGridItems.map(\.id)
        let allAssigned = itemIDs.allSatisfy { id in
            if let c = currentAssignments[id] { return c >= 0 && c < colCount }
            return false
        }
        if allAssigned && currentAssignments.count == itemIDs.count {
            return
        }

        let built = buildItemSizings(snapshot: snapshot, columnAssignments: currentAssignments, metrics: metrics)
        let frames = HomeBentoGridLayout.computeMasonryFrames(
            items: built.sizings,
            columnCount: colCount,
            unitRowHeight: built.unitRowHeight,
            verticalSpacing: metrics.vSpacing
        ).frames
        var mapped: [String: Int] = [:]
        for (idx, itemID) in itemIDs.enumerated() where idx < frames.count {
            mapped[itemID] = frames[idx].col
        }
        columnAssignmentsRaw = HomeCardColumnStore.updatingAssignments(
            mapped,
            forColumnCount: colCount,
            in: columnAssignmentsRaw
        )
    }
    
    /// Computes deduplicated groups, per-group items, and standalone apps in a single linear pass.
    func computeHomeLayoutSnapshot() -> HomeScreenLayoutSnapshot {
        let sortedByRichness = webAppGroups.sorted {
            let count0 = ($0.items ?? []).count
            let count1 = ($1.items ?? []).count
            if count0 != count1 { return count0 > count1 }
            return $0.createdAt < $1.createdAt
        }
        var seenGroupIDs = Set<UUID>()
        var seenGroupNames = Set<String>()
        var keptGroupObjects = Set<ObjectIdentifier>()
        var canonicalGroupIDByNormName: [String: UUID] = [:]
        for group in sortedByRichness {
            let normName = CloudSyncManager.normalizedName(group.name)
            if !seenGroupIDs.contains(group.id) && (normName.isEmpty || !seenGroupNames.contains(normName)) {
                seenGroupIDs.insert(group.id)
                if !normName.isEmpty {
                    seenGroupNames.insert(normName)
                    canonicalGroupIDByNormName[normName] = group.id
                }
                keptGroupObjects.insert(ObjectIdentifier(group))
            }
        }
        let uniqueGroups = webAppGroups.filter { keptGroupObjects.contains(ObjectIdentifier($0)) }
        
        var groupedAppIDs = Set<UUID>()
        var groupedAppNames = Set<String>()
        var bucketsByGroupID: [UUID: [WebAppItem]] = [:]
        var rawStandalone: [WebAppItem] = []
        
        for app in webApps {
            if let g = app.group {
                groupedAppIDs.insert(app.id)
                let normApp = CloudSyncManager.normalizedName(app.name)
                if !normApp.isEmpty { groupedAppNames.insert(normApp) }
                let normGroup = CloudSyncManager.normalizedName(g.name)
                let targetGroupID = seenGroupIDs.contains(g.id) ? g.id : (canonicalGroupIDByNormName[normGroup] ?? g.id)
                bucketsByGroupID[targetGroupID, default: []].append(app)
            } else {
                rawStandalone.append(app)
            }
        }
        
        var itemsByGroupID: [UUID: [WebAppItem]] = [:]
        for (groupID, bucket) in bucketsByGroupID {
            var seenIDs = Set<UUID>()
            var seenNames = Set<String>()
            var deduped: [WebAppItem] = []
            for app in bucket.sorted(by: { $0.displayOrder < $1.displayOrder }) {
                let norm = CloudSyncManager.normalizedName(app.name)
                if !seenIDs.contains(app.id) && (norm.isEmpty || !seenNames.contains(norm)) {
                    seenIDs.insert(app.id)
                    if !norm.isEmpty { seenNames.insert(norm) }
                    deduped.append(app)
                }
            }
            itemsByGroupID[groupID] = deduped
        }
        
        var seenStandaloneIDs = Set<UUID>()
        var seenStandaloneNames = Set<String>()
        var standaloneApps: [WebAppItem] = []
        for app in rawStandalone {
            let norm = CloudSyncManager.normalizedName(app.name)
            guard !groupedAppIDs.contains(app.id),
                  (norm.isEmpty || !groupedAppNames.contains(norm)),
                  !seenStandaloneIDs.contains(app.id),
                  (norm.isEmpty || !seenStandaloneNames.contains(norm)) else {
                continue
            }
            seenStandaloneIDs.insert(app.id)
            if !norm.isEmpty { seenStandaloneNames.insert(norm) }
            standaloneApps.append(app)
        }
        
        var capsulesByID: [UUID: WebAppItem] = [:]
        for app in webApps where capsulesByID[app.id] == nil {
            capsulesByID[app.id] = app
        }
        
        var readingListEntries: [SavedURLEntry] = []
        var seenReadingKeys = Set<String>()
        var historyEntries: [SavedURLEntry] = []
        for entry in savedURLEntries {
            switch entry.listKind {
            case .readingList:
                let key = BrowsingListsManager.normalizedURLKey(entry.urlString)
                if !key.isEmpty, seenReadingKeys.insert(key).inserted {
                    readingListEntries.append(entry)
                }
            case .history:
                historyEntries.append(entry)
            }
        }
        
        var rawGridItems: [HomeGridItem] = uniqueGroups.map { HomeGridItem.group($0) } + standaloneApps.map { HomeGridItem.app($0) }
        if isReadingListEnabled {
            rawGridItems.append(.urlList(.readingList))
        }
        if isHistoryEnabled {
            rawGridItems.append(.urlList(.history))
        }
        let homeGridItems = HomeGridItem.sortUnified(
            rawGridItems,
            readingListOrder: readingListDisplayOrder,
            historyOrder: historyDisplayOrder
        )
        
        return HomeScreenLayoutSnapshot(
            uniqueGroups: uniqueGroups,
            itemsByGroupID: itemsByGroupID,
            standaloneApps: standaloneApps,
            homeGridItems: homeGridItems,
            readingListEntries: readingListEntries,
            historyEntries: historyEntries,
            capsulesByID: capsulesByID
        )
    }

    func migrateUnifiedHomeOrderIfNeeded() {
        let snapshot = computeHomeLayoutSnapshot()
        let didMigrate = HomeGridItem.migrateLegacyOrderIfNeeded(
            groups: snapshot.uniqueGroups,
            standaloneApps: snapshot.standaloneApps,
            isReadingListEnabled: isReadingListEnabled,
            isHistoryEnabled: isHistoryEnabled,
            readingListOrder: readingListDisplayOrder,
            historyOrder: historyDisplayOrder
        )
        if didMigrate {
            try? modelContext.save()
        }
    }
    
    var homeScreenView: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    let snapshot = computeHomeLayoutSnapshot()
                    let homeGridItems = snapshot.homeGridItems
                    VStack(alignment: .leading, spacing: 16) {
                        if isInitializing && webApps.isEmpty && webAppGroups.isEmpty {
                            VStack(spacing: 24) {
                                Spacer(minLength: 120)
                                ProgressView()
                                    .scaleEffect(1.5)
                                Text("Loading your capsules...")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                        } else if homeGridItems.isEmpty {
                            emptyStateView
                        } else {
                            let boardMetrics = currentBoardMetrics()
                            let innerWidth = max(1, homeBoardWidth - 2 * boardMetrics.hPadding)
                            let colCount = homeBoardWidth > 0 ? HomeBoardReorderEngine.resolveColumns(
                                innerWidth: innerWidth,
                                minColumnWidth: boardMetrics.minColumnWidth,
                                horizontalSpacing: boardMetrics.hSpacing
                            ).columnCount : 1
                            let columnAssignments = HomeCardColumnStore.assignments(forColumnCount: colCount, in: columnAssignmentsRaw)
                            let sizingBundle = buildItemSizings(
                                snapshot: snapshot,
                                columnAssignments: columnAssignments,
                                metrics: boardMetrics
                            )
                            let boardBase = homeBentoLayout {
                                ForEach(homeGridItems) { item in
                                    let isItemCollapsed: Bool = switch item {
                                    case .group(let group): collapsedGroupIDs.contains(group.id)
                                    case .urlList(let kind): isURLListCollapsed(kind)
                                    case .app: false
                                    }
                                    let usesNaturalHeight: Bool = switch item {
                                    case .group: !isItemCollapsed
                                    case .app, .urlList: false
                                    }
                                    let rowSpan: Int = switch item {
                                    case .urlList: isItemCollapsed ? 1 : 2
                                    case .app, .group: 1
                                    }
                                    Group {
                                        switch item {
                                        case .group(let group):
                                            WebAppGroupTileView(
                                                group: group,
                                                resolvedItems: snapshot.itemsByGroupID[group.id] ?? [],
                                                isCollapsed: isItemCollapsed,
                                                onToggleCollapse: {
                                                    toggleGroupCollapsed(group.id)
                                                },
                                                onStartApp: { app in
                                                    openCapsule(app, clearLastOpenedURL: true)
                                                },
                                                onResumeApp: { app in
                                                    openCapsule(app, clearLastOpenedURL: false)
                                                },
                                                onClearDataApp: { app in
                                                    itemToClearData = app
                                                    isShowingClearConfirmation = true
                                                },
                                                onDeleteApp: { app in
                                                    itemToDelete = app
                                                    isShowingDeleteConfirmation = true
                                                },
                                                onEditGroup: {
                                                    groupToEdit = group
                                                },
                                                onDeleteGroup: {
                                                    groupToDelete = group
                                                    isShowingDeleteGroupConfirmation = true
                                                }
                                            )
                                            #if os(iOS)
                                            .onLongPressGesture {
                                                let impact = UIImpactFeedbackGenerator(style: .medium)
                                                impact.impactOccurred()
                                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                    isReordering = true
                                                }
                                            }
                                            #endif
                                        case .app(let app):
                                            WebAppTileView(
                                                app: app,
                                                onStart: {
                                                    openCapsule(app, clearLastOpenedURL: true)
                                                },
                                                onResume: {
                                                    openCapsule(app, clearLastOpenedURL: false)
                                                },
                                                onClearData: {
                                                    itemToClearData = app
                                                    isShowingClearConfirmation = true
                                                },
                                                onDelete: {
                                                    itemToDelete = app
                                                    isShowingDeleteConfirmation = true
                                                }
                                            )
                                            #if os(iOS)
                                            .onLongPressGesture {
                                                let impact = UIImpactFeedbackGenerator(style: .medium)
                                                impact.impactOccurred()
                                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                    isReordering = true
                                                }
                                            }
                                            #endif
                                        case .urlList(let kind):
                                            SavedURLListCardView(
                                                kind: kind,
                                                entries: kind == .readingList ? snapshot.readingListEntries : snapshot.historyEntries,
                                                capsuleInfoForID: { capsuleID in
                                                    guard let capsuleID, let capsule = snapshot.capsulesByID[capsuleID] else {
                                                        return (nil, nil)
                                                    }
                                                    return (capsule.name, capsule.iconData)
                                                },
                                                isReordering: isReordering || draggingItem != nil,
                                                isCollapsed: isItemCollapsed,
                                                onToggleCollapse: {
                                                    toggleURLListCollapsed(kind)
                                                },
                                                onSelectEntry: { entry in
                                                    openSavedURLEntry(entry)
                                                },
                                                onDeleteEntry: { entry in
                                                    withAnimation {
                                                        BrowsingListsManager.shared.removeEntry(entry, in: modelContext)
                                                    }
                                                },
                                                onRequestClearAll: {
                                                    urlListKindToClear = kind
                                                    isShowingClearURLListConfirmation = true
                                                },
                                                onHeaderLongPress: {
                                                    #if os(iOS)
                                                    let impact = UIImpactFeedbackGenerator(style: .medium)
                                                    impact.impactOccurred()
                                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                        isReordering = true
                                                    }
                                                    #endif
                                                }
                                            )
                                        }
                                    }
                                    .bentoGridRowSpan(rowSpan)
                                    .bentoGridCollapsed(isItemCollapsed)
                                    .bentoGridNaturalHeight(usesNaturalHeight)
                                    .bentoGridPreferredColumn(columnAssignments[item.id])
                                    .opacity(draggingItem?.id == item.id ? 0.55 : 1.0)
                                    .background(
                                        GeometryReader { proxy in
                                            Color.clear.preference(key: HomeBoardItemHeightsKey.self, value: [item.id: proxy.size.height])
                                        }
                                    )
                                    .draggableHomeItem(
                                        item: item,
                                        isEnabled: isDragDropEnabled,
                                        draggingItem: $draggingItem
                                    )
                                }
                            }
                            .padding(.horizontal, boardMetrics.hPadding)
                            .padding(.top, boardMetrics.topPadding)
                            .padding(.bottom, 24)
                            .contentShape(Rectangle())
                            .background(
                                GeometryReader { proxy in
                                    Color.clear.preference(key: HomeBoardWidthKey.self, value: proxy.size.width)
                                }
                            )
                            .onPreferenceChange(HomeBoardWidthKey.self) { newWidth in
                                if newWidth > 0 && abs(homeBoardWidth - newWidth) > 0.5 {
                                    homeBoardWidth = newWidth
                                }
                            }
                            .onPreferenceChange(HomeBoardItemHeightsKey.self) { newHeights in
                                let changed = newHeights.count != homeItemHeightsByID.count || newHeights.contains { key, val in
                                    abs((homeItemHeightsByID[key] ?? -1) - val) > 0.5
                                }
                                if changed {
                                    homeItemHeightsByID = newHeights
                                }
                            }

                            if isDragDropEnabled {
                                boardBase.onDrop(
                                    of: [.plainText],
                                    delegate: HomeBoardDropDelegate(
                                        items: homeGridItems,
                                        itemSizings: sizingBundle.sizings,
                                        heightsByID: sizingBundle.resolvedHeights,
                                        boardWidth: homeBoardWidth,
                                        minColumnWidth: boardMetrics.minColumnWidth,
                                        horizontalPadding: boardMetrics.hPadding,
                                        topPadding: boardMetrics.topPadding,
                                        horizontalSpacing: boardMetrics.hSpacing,
                                        verticalSpacing: boardMetrics.vSpacing,
                                        unitRowHeight: sizingBundle.unitRowHeight,
                                        draggingItem: $draggingItem,
                                        columnAssignmentsRaw: $columnAssignmentsRaw,
                                        modelContext: modelContext
                                    )
                                )
                            } else {
                                boardBase
                            }
                        }
                    }
                    .padding(.bottom, 140)
                }
                #if DEBUG
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear {
                                lastLoggedContainerSize = proxy.size
                                logHomeLayoutMetrics(containerSize: proxy.size, reason: "initial appear")
                            }
                            .onChange(of: proxy.size) { _, newSize in
                                if abs(newSize.width - lastLoggedContainerSize.width) >= 1 || abs(newSize.height - lastLoggedContainerSize.height) >= 1 {
                                    lastLoggedContainerSize = newSize
                                    logHomeLayoutMetrics(containerSize: newSize, reason: "window resized", includeSnapshotCounts: false)
                                }
                            }
                    }
                )
                #endif
                .scrollDismissesKeyboard(.interactively)
                .onDrop(of: [.plainText], isTargeted: nil) { _ in
                    self.draggingItem = nil
                    return false
                }
                
                HomeSearchBarView(
                    defaultSearchEngineDisplayName: defaultSearchEngine.displayName,
                    onSubmitInput: { query in
                        performQuickSearch(query)
                    }
                )
            }
            .navigationTitle("Capsule Browser")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    #if os(iOS)
                    if isReordering {
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                isReordering = false
                            }
                        } label: {
                            Text("Done")
                                .fontWeight(.bold)
                        }
                    }
                    #endif
                    
                    #if os(macOS)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            windowPresentationMode = windowPresentationMode.next
                            MainWindowTracker.shared.mainWindow?.tabbingMode = (windowPresentationMode == .tabs) ? .preferred : .disallowed
                        }
                    } label: {
                        Image(systemName: windowPresentationMode.iconName)
                            .font(.system(size: 15, weight: .semibold))
                            .padding(8)
                    }
                    .buttonStyle(.plain)
                    .help(windowPresentationMode.tooltip)
                    #endif
                    
                    Button {
                        cloudSyncManager.isSettingsSheetPresented = true
                    } label: {
                        Image(systemName: "gearshape.2.fill")
                            .font(.system(size: 15, weight: .semibold))
                            #if os(macOS)
                            .padding(8)
                            #endif
                    }
                    .buttonStyle(.plain)
                    .help("General Settings & Content Blocker")
                    
                    Menu {
                        Button {
                            isShowingAddSheet = true
                        } label: {
                            Label("New Capsule", systemImage: "plus.rectangle.on.rectangle")
                        }
                        Button {
                            isShowingAddGroupSheet = true
                        } label: {
                            Label("Create a Group", systemImage: "folder.badge.plus")
                        }
                        #if os(iOS)
                        Divider()
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                isReordering.toggle()
                            }
                        } label: {
                            Label(isReordering ? "Done Reordering" : "Reorder Capsules", systemImage: isReordering ? "checkmark" : "arrow.up.arrow.down")
                        }
                        #endif
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            #if os(macOS)
                            .padding(8)
                            #endif
                    }
                    .buttonStyle(.plain)
                    .help("Add Options")
                }
            }
            .background(
                LinearGradient(
                    colors: [
                        Color.blue.opacity(0.12),
                        Color.purple.opacity(0.08),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            #if os(macOS)
            .background(
                WindowAccessor(
                    onWindowSync: { window in
                        MainWindowTracker.shared.registerCapsuleWindow(window)
                    },
                    onWindow: { window in
                        MainWindowTracker.shared.registerCapsuleWindow(window)
                        if hostingWindowBox.window !== window {
                            hostingWindowBox.window = window
                        }
                        guard !hasConfiguredMainWindow else {
                            if selectedWebApp == nil {
                                if window.title != "Capsule Browser" {
                                    window.title = "Capsule Browser"
                                }
                                if window.tab.title != "Capsule Browser" {
                                    window.tab.title = "Capsule Browser"
                                }
                            }
                            return
                        }
                        hasConfiguredMainWindow = true
                        let tracker = MainWindowTracker.shared
                        let currentMain = tracker.mainWindow
                        if currentMain == nil || currentMain === window || !(currentMain?.isVisible ?? false) || tracker.isReopeningFromDock {
                            tracker.mainWindow = window
                            tracker.registerCapsuleWindow(window)
                            window.delegate = tracker
                            tracker.applySavedSizeIfNeeded(to: window)
                            tracker.persistWindowSize(from: window)
                        } else if currentMain !== window {
                            window.delegate = nil
                            window.close()
                            return
                        }
                        window.tabbingIdentifier = "CapsuleBrowserWindow"
                        window.tabbingMode = (windowPresentationMode == .tabs) ? .preferred : .disallowed
                        if selectedWebApp == nil {
                            if window.title != "Capsule Browser" {
                                window.title = "Capsule Browser"
                            }
                            if window.tab.title != "Capsule Browser" {
                                window.tab.title = "Capsule Browser"
                            }
                        }
                    }
                )
            )
            #endif
        }
    }
    
    var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 80)
            
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.system(size: 56))
                .foregroundStyle(.blue.gradient)
                .padding(24)
                .liquidGlassCard(cornerRadius: 28)
            
            Text("No Capsules Yet")
                .font(.title3.bold())
            
            Text("Save your favorite websites to browse in isolated capsules with tracker protection and uBlock Origin ad-blocking.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            
            Button {
                isShowingAddSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                    Text("New Capsule")
                }
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .liquidGlassButton(cornerRadius: 14)
            .buttonStyle(.plain)
            .padding(.top, 8)
            
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
