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

nonisolated enum HomeCardColumnStore {
    static let storageKey = "home_card_column_assignments_v1"

    static func decodeAll(_ raw: String) -> [Int: [String: Int]] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: [String: Int]].self, from: data) else {
            return [:]
        }
        var result: [Int: [String: Int]] = [:]
        for (colCountStr, map) in decoded {
            if let colCount = Int(colCountStr), colCount > 1 {
                result[colCount] = map
            }
        }
        return result
    }

    static func encodeAll(_ all: [Int: [String: Int]]) -> String {
        var keyed: [String: [String: Int]] = [:]
        for (colCount, map) in all where colCount > 1 && !map.isEmpty {
            keyed[String(colCount)] = map
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(keyed),
              let string = String(data: data, encoding: .utf8) else {
            return ""
        }
        return string
    }

    static func assignments(forColumnCount cols: Int, in raw: String) -> [String: Int] {
        guard cols > 1 else { return [:] }
        return decodeAll(raw)[cols] ?? [:]
    }

    static func updatingAssignments(
        _ assignments: [String: Int],
        forColumnCount cols: Int,
        in raw: String
    ) -> String {
        guard cols > 1 else { return raw }
        var all = decodeAll(raw)
        all[cols] = assignments
        return encodeAll(all)
    }

    static func removingItems(ids: Set<String>, from raw: String) -> String {
        guard !ids.isEmpty else { return raw }
        var all = decodeAll(raw)
        for colCount in all.keys {
            for id in ids {
                all[colCount]?.removeValue(forKey: id)
            }
        }
        return encodeAll(all)
    }

    static func inheritingColumn(
        fromSourceID sourceID: String,
        toTargetIDs targetIDs: [String],
        removingIDs: Set<String>,
        in raw: String
    ) -> String {
        var all = decodeAll(raw)
        let targetSet = Set(targetIDs)
        for (colCount, var map) in all {
            if let inheritedCol = map[sourceID] {
                for tid in targetIDs {
                    map[tid] = inheritedCol
                }
            }
            for rid in removingIDs where !targetSet.contains(rid) {
                map.removeValue(forKey: rid)
            }
            all[colCount] = map
        }
        return encodeAll(all)
    }
}

nonisolated enum HomeBoardReorderEngine {
    static func resolveColumns(
        innerWidth: CGFloat,
        minColumnWidth: CGFloat?,
        horizontalSpacing: CGFloat
    ) -> (columnCount: Int, columnWidth: CGFloat) {
        let cols: Int
        if let minCol = minColumnWidth {
            cols = max(1, Int((innerWidth + horizontalSpacing) / (minCol + horizontalSpacing)))
        } else {
            cols = 1
        }
        let colWidth = max(1, (innerWidth - CGFloat(max(0, cols - 1)) * horizontalSpacing) / CGFloat(cols))
        return (cols, colWidth)
    }

    static func targetColumn(
        locationX: CGFloat,
        horizontalPadding: CGFloat,
        columnCount: Int,
        columnWidth: CGFloat,
        horizontalSpacing: CGFloat
    ) -> Int {
        guard columnCount > 1 else { return 0 }
        let stride = max(1, columnWidth + horizontalSpacing)
        let localX = locationX - horizontalPadding + horizontalSpacing * 0.5
        let col = Int(floor(localX / stride))
        return min(columnCount - 1, max(0, col))
    }

    static func buildLanes(
        itemIDs: [String],
        frames: [BentoItemFrame],
        columnCount: Int
    ) -> [[String]] {
        let cols = max(1, columnCount)
        var buckets: [[(id: String, y: CGFloat, index: Int)]] = Array(repeating: [], count: cols)
        for (idx, itemID) in itemIDs.enumerated() where idx < frames.count {
            let frame = frames[idx]
            let col = min(cols - 1, max(0, frame.col))
            buckets[col].append((itemID, frame.y, idx))
        }
        return buckets.map { entries in
            entries.sorted {
                if abs($0.y - $1.y) > 0.5 { return $0.y < $1.y }
                return $0.index < $1.index
            }.map(\.id)
        }
    }

    static func computeReorderedLanes(
        lanes: [[String]],
        heightsByID: [String: CGFloat],
        draggingID: String,
        location: CGPoint,
        horizontalPadding: CGFloat,
        topPadding: CGFloat,
        columnWidth: CGFloat,
        horizontalSpacing: CGFloat,
        verticalSpacing: CGFloat,
        hysteresis: CGFloat = 4.0
    ) -> [[String]]? {
        guard !lanes.isEmpty else { return nil }
        var sourceCol: Int?
        var sourceSlot: Int?
        for (col, lane) in lanes.enumerated() {
            if let slot = lane.firstIndex(of: draggingID) {
                sourceCol = col
                sourceSlot = slot
                break
            }
        }
        guard let srcCol = sourceCol, let srcSlot = sourceSlot else { return nil }

        let destCol = targetColumn(
            locationX: location.x,
            horizontalPadding: horizontalPadding,
            columnCount: lanes.count,
            columnWidth: columnWidth,
            horizontalSpacing: horizontalSpacing
        )

        let dragHeight = max(44, heightsByID[draggingID] ?? 118)
        let otherItems = lanes[destCol].filter { $0 != draggingID }
        let sameColCurSlot: Int? = (destCol == srcCol) ? srcSlot : nil
        let localY = location.y - topPadding

        var insertSlot = otherItems.count
        var cursorY: CGFloat = 0
        for (idx, itemID) in otherItems.enumerated() {
            let itemHeight = max(44, heightsByID[itemID] ?? 118)
            let thresholdY: CGFloat
            if let curSlot = sameColCurSlot {
                if idx < curSlot {
                    thresholdY = (cursorY + itemHeight * 0.5) - hysteresis
                } else {
                    thresholdY = (cursorY + dragHeight + verticalSpacing + itemHeight * 0.5) + hysteresis
                }
            } else {
                thresholdY = cursorY + itemHeight * 0.5
            }
            if localY < thresholdY {
                insertSlot = idx
                break
            }
            cursorY += itemHeight + verticalSpacing
        }

        if destCol == srcCol && insertSlot == srcSlot {
            return nil
        }

        var updated = lanes
        updated[srcCol].remove(at: srcSlot)
        let boundedSlot = min(insertSlot, updated[destCol].count)
        updated[destCol].insert(draggingID, at: boundedSlot)
        return updated
    }

    static func flattenLanes(_ lanes: [[String]]) -> (columnByID: [String: Int], orderByID: [String: Int]) {
        let maxLen = lanes.map(\.count).max() ?? 0
        var columnByID: [String: Int] = [:]
        var orderByID: [String: Int] = [:]
        var orderCounter = 0
        for slot in 0..<maxLen {
            for (col, lane) in lanes.enumerated() where slot < lane.count {
                let id = lane[slot]
                columnByID[id] = col
                orderByID[id] = orderCounter
                orderCounter += 1
            }
        }
        return (columnByID, orderByID)
    }
}

struct HomeBoardDropDelegate: DropDelegate {
    let items: [HomeGridItem]
    let itemSizings: [BentoItemSizing]
    let heightsByID: [String: CGFloat]
    let boardWidth: CGFloat
    let minColumnWidth: CGFloat?
    let horizontalPadding: CGFloat
    let topPadding: CGFloat
    let horizontalSpacing: CGFloat
    let verticalSpacing: CGFloat
    let unitRowHeight: CGFloat
    @Binding var draggingItem: HomeGridItem?
    @Binding var columnAssignmentsRaw: String
    var modelContext: ModelContext

    func dropEntered(info: DropInfo) {
        updateDropPosition(at: info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        updateDropPosition(at: info.location)
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        updateDropPosition(at: info.location)
        draggingItem = nil
        if modelContext.hasChanges {
            try? modelContext.save()
        }
        return true
    }

    private func updateDropPosition(at location: CGPoint) {
        guard boardWidth > 0, let dragging = draggingItem else { return }
        let innerWidth = max(1, boardWidth - 2 * horizontalPadding)
        let (colCount, colWidth) = HomeBoardReorderEngine.resolveColumns(
            innerWidth: innerWidth,
            minColumnWidth: minColumnWidth,
            horizontalSpacing: horizontalSpacing
        )
        let frames = HomeBentoGridLayout.computeMasonryFrames(
            items: itemSizings,
            columnCount: colCount,
            unitRowHeight: unitRowHeight,
            verticalSpacing: verticalSpacing
        ).frames
        let lanes = HomeBoardReorderEngine.buildLanes(
            itemIDs: items.map(\.id),
            frames: frames,
            columnCount: colCount
        )
        guard let updatedLanes = HomeBoardReorderEngine.computeReorderedLanes(
            lanes: lanes,
            heightsByID: heightsByID,
            draggingID: dragging.id,
            location: location,
            horizontalPadding: horizontalPadding,
            topPadding: topPadding,
            columnWidth: colWidth,
            horizontalSpacing: horizontalSpacing,
            verticalSpacing: verticalSpacing
        ) else {
            return
        }

        let flattened = HomeBoardReorderEngine.flattenLanes(updatedLanes)
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            if colCount > 1 {
                columnAssignmentsRaw = HomeCardColumnStore.updatingAssignments(
                    flattened.columnByID,
                    forColumnCount: colCount,
                    in: columnAssignmentsRaw
                )
            }
            for homeItem in items {
                if let newOrder = flattened.orderByID[homeItem.id] {
                    var mutable = homeItem
                    mutable.displayOrder = newOrder
                }
            }
        }
    }
}

