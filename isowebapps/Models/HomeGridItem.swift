//
//  HomeGridItem.swift
//  isowebapps
//

import SwiftUI
import SwiftData

enum HomeGridItem: Identifiable, Hashable {
    case app(WebAppItem)
    case group(WebAppGroup)
    case urlList(SavedURLListKind)
    
    var id: String {
        switch self {
        case .app(let a): return "app-\(a.id.uuidString)"
        case .group(let g): return "group-\(g.id.uuidString)"
        case .urlList(let kind): return "urllist-\(kind.rawValue)"
        }
    }
    
    var displayOrder: Int {
        get {
            switch self {
            case .app(let a): return a.displayOrder
            case .group(let g): return g.displayOrder
            case .urlList(let kind):
                if UserDefaults.standard.object(forKey: kind.displayOrderStorageKey) != nil {
                    return UserDefaults.standard.integer(forKey: kind.displayOrderStorageKey)
                }
                return kind.defaultDisplayOrder
            }
        }
        set {
            switch self {
            case .app(let a): a.displayOrder = newValue
            case .group(let g): g.displayOrder = newValue
            case .urlList(let kind):
                UserDefaults.standard.set(newValue, forKey: kind.displayOrderStorageKey)
            }
        }
    }
    
    static let unifiedOrderMigrationKey = "unified_home_grid_order_migrated_v1"

    private var kindTieBreakRank: Int {
        switch self {
        case .group: return 0
        case .app: return 1
        case .urlList(.readingList): return 2
        case .urlList(.history): return 3
        }
    }

    private var tieBreakCreatedAt: Date {
        switch self {
        case .group(let g): return g.createdAt
        case .app(let a): return a.createdAt
        case .urlList: return .distantFuture
        }
    }

    func resolvedDisplayOrder(readingListOrder: Int, historyOrder: Int) -> Int {
        switch self {
        case .app(let a): return a.displayOrder
        case .group(let g): return g.displayOrder
        case .urlList(.readingList): return readingListOrder
        case .urlList(.history): return historyOrder
        }
    }

    /// Sorts groups, standalone capsules, and browsing list cards in one unified Home Screen order.
    static func sortUnified(
        _ items: [HomeGridItem],
        readingListOrder: Int,
        historyOrder: Int
    ) -> [HomeGridItem] {
        items.sorted { lhs, rhs in
            let orderLHS = lhs.resolvedDisplayOrder(readingListOrder: readingListOrder, historyOrder: historyOrder)
            let orderRHS = rhs.resolvedDisplayOrder(readingListOrder: readingListOrder, historyOrder: historyOrder)
            if orderLHS != orderRHS { return orderLHS < orderRHS }
            if lhs.kindTieBreakRank != rhs.kindTieBreakRank { return lhs.kindTieBreakRank < rhs.kindTieBreakRank }
            if lhs.tieBreakCreatedAt != rhs.tieBreakCreatedAt { return lhs.tieBreakCreatedAt < rhs.tieBreakCreatedAt }
            return lhs.id < rhs.id
        }
    }

    /// Migrates legacy separate group + standalone `displayOrder` sequences once so existing
    /// layouts keep groups at the top initially while allowing arbitrary reordering afterward.
    @discardableResult
    static func migrateLegacyOrderIfNeeded(
        groups: [WebAppGroup],
        standaloneApps: [WebAppItem],
        isReadingListEnabled: Bool,
        isHistoryEnabled: Bool,
        readingListOrder: Int,
        historyOrder: Int,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if defaults.bool(forKey: unifiedOrderMigrationKey) {
            return false
        }
        guard !groups.isEmpty || !standaloneApps.isEmpty else {
            return false
        }
        if groups.isEmpty {
            defaults.set(true, forKey: unifiedOrderMigrationKey)
            return false
        }

        let sortedGroups = groups.sorted { lhs, rhs in
            if lhs.displayOrder != rhs.displayOrder { return lhs.displayOrder < rhs.displayOrder }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        var lowerSection: [HomeGridItem] = standaloneApps.map { .app($0) }
        if isReadingListEnabled {
            lowerSection.append(.urlList(.readingList))
        }
        if isHistoryEnabled {
            lowerSection.append(.urlList(.history))
        }
        let sortedLower = sortUnified(
            lowerSection,
            readingListOrder: readingListOrder,
            historyOrder: historyOrder
        )

        let combined = sortedGroups.map { HomeGridItem.group($0) } + sortedLower
        for (index, item) in combined.enumerated() {
            switch item {
            case .group(let group):
                group.displayOrder = index
            case .app(let app):
                app.displayOrder = index
            case .urlList(let kind):
                defaults.set(index, forKey: kind.displayOrderStorageKey)
            }
        }
        defaults.set(true, forKey: unifiedOrderMigrationKey)
        return true
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: HomeGridItem, rhs: HomeGridItem) -> Bool {
        lhs.id == rhs.id
    }
}

struct HomeItemDropDelegate: DropDelegate {
    let item: HomeGridItem
    let items: [HomeGridItem]
    @Binding var draggingItem: HomeGridItem?
    var modelContext: ModelContext
    
    func dropEntered(info: DropInfo) {
        guard let draggingItem = draggingItem, draggingItem.id != item.id else { return }
        
        guard let fromIndex = items.firstIndex(where: { $0.id == draggingItem.id }),
              let toIndex = items.firstIndex(where: { $0.id == item.id }) else { return }
        
        if fromIndex != toIndex {
            withAnimation(.default) {
                var sortedItems = items
                let movedItem = sortedItems.remove(at: fromIndex)
                sortedItems.insert(movedItem, at: toIndex)
                
                for (index, homeItem) in sortedItems.enumerated() {
                    var mutableItem = homeItem
                    mutableItem.displayOrder = index
                }
            }
        }
    }
    
    func performDrop(info: DropInfo) -> Bool {
        self.draggingItem = nil
        if modelContext.hasChanges {
            try? modelContext.save()
        }
        return true
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }
}

