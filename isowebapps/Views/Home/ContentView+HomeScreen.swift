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

struct HomeScreenLayoutSnapshot {
    let uniqueGroups: [WebAppGroup]
    let itemsByGroupID: [UUID: [WebAppItem]]
    let standaloneApps: [WebAppItem]
    let standaloneGridItems: [HomeGridItem]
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
    
    private var standaloneBentoLayout: HomeBentoGridLayout {
        #if os(macOS)
        HomeBentoGridLayout(minColumnWidth: 360, horizontalSpacing: 24, verticalSpacing: 24)
        #else
        HomeBentoGridLayout(minColumnWidth: nil, horizontalSpacing: 20, verticalSpacing: 20)
        #endif
    }

    private var collapsedGroupIDs: Set<UUID> {
        HomeCardCollapseStore.decodeIDs(collapsedGroupIDsRaw)
    }

    private func toggleGroupCollapsed(_ groupID: UUID) {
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
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            switch kind {
            case .readingList: isReadingListCollapsed.toggle()
            case .history: isHistoryCollapsed.toggle()
            }
        }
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
        
        var rawGridItems = standaloneApps.map { HomeGridItem.app($0) }
        if isReadingListEnabled {
            rawGridItems.append(.urlList(.readingList))
        }
        if isHistoryEnabled {
            rawGridItems.append(.urlList(.history))
        }
        let standaloneGridItems = rawGridItems.sorted { lhs, rhs in
            let orderLHS: Int = switch lhs {
            case .app(let a): a.displayOrder
            case .group(let g): g.displayOrder
            case .urlList(.readingList): readingListDisplayOrder
            case .urlList(.history): historyDisplayOrder
            }
            let orderRHS: Int = switch rhs {
            case .app(let a): a.displayOrder
            case .group(let g): g.displayOrder
            case .urlList(.readingList): readingListDisplayOrder
            case .urlList(.history): historyDisplayOrder
            }
            return orderLHS < orderRHS
        }
        
        return HomeScreenLayoutSnapshot(
            uniqueGroups: uniqueGroups,
            itemsByGroupID: itemsByGroupID,
            standaloneApps: standaloneApps,
            standaloneGridItems: standaloneGridItems,
            readingListEntries: readingListEntries,
            historyEntries: historyEntries,
            capsulesByID: capsulesByID
        )
    }
    
    var homeScreenView: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    let snapshot = computeHomeLayoutSnapshot()
                    let uniqueGroups = snapshot.uniqueGroups
                    let standaloneGridItems = snapshot.standaloneGridItems
                    VStack(alignment: .leading, spacing: 24) {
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
                        } else if uniqueGroups.isEmpty && standaloneGridItems.isEmpty {
                            emptyStateView
                        } else {
                            VStack(alignment: .leading, spacing: 24) {
                                if !uniqueGroups.isEmpty {
                                    let groupItems = uniqueGroups.map { HomeGridItem.group($0) }
                                    LazyVGrid(columns: columns, spacing: 24) {
                                        ForEach(uniqueGroups) { group in
                                            let item = HomeGridItem.group(group)
                                            WebAppGroupTileView(
                                                group: group,
                                                resolvedItems: snapshot.itemsByGroupID[group.id] ?? [],
                                                isCollapsed: collapsedGroupIDs.contains(group.id),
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
                                            .reorderable(
                                                item: item,
                                                items: groupItems,
                                                isEnabled: isDragDropEnabled,
                                                draggingItem: $draggingItem,
                                                modelContext: modelContext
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
                                        }
                                    }
                                }
                                
                                if !standaloneGridItems.isEmpty {
                                    standaloneBentoLayout {
                                        ForEach(standaloneGridItems) { item in
                                            let isItemCollapsed: Bool = switch item {
                                            case .urlList(let kind): isURLListCollapsed(kind)
                                            case .app, .group: false
                                            }
                                            let rowSpan: Int = switch item {
                                            case .urlList: isItemCollapsed ? 1 : 2
                                            case .app, .group: 1
                                            }
                                            Group {
                                                switch item {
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
                                                        isReordering: isReordering,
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
                                                case .group:
                                                    EmptyView()
                                                }
                                            }
                                            .bentoGridRowSpan(rowSpan)
                                            .bentoGridCollapsed(isItemCollapsed)
                                            .reorderable(
                                                item: item,
                                                items: standaloneGridItems,
                                                isEnabled: isDragDropEnabled,
                                                draggingItem: $draggingItem,
                                                modelContext: modelContext
                                            )
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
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
