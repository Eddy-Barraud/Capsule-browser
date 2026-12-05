//
//  HomeBentoGridLayout.swift
//  isowebapps
//
//  Description:
//  Custom 2D adaptive SwiftUI `Layout` supporting 1-row capsule tiles and 2-row
//  Reading List / History cards that pack tightly into adjacent columns with
//  aligned row heights and zero dead vertical gaps.
//

import SwiftUI

/// Describes the resolved grid cell coordinates for a single item in `HomeBentoGridLayout`.
nonisolated struct BentoCellPlacement: Equatable, Sendable {
    let row: Int
    let col: Int
    let rowSpan: Int
}

/// Describes a resolved 2D masonry frame for a single item in `HomeBentoGridLayout`.
nonisolated struct BentoItemFrame: Equatable, Sendable {
    let col: Int
    let y: CGFloat
    let height: CGFloat
}

/// Input sizing metadata per item for `HomeBentoGridLayout.computeMasonryFrames`.
nonisolated struct BentoItemSizing: Equatable, Sendable {
    let rowSpan: Int
    let isCollapsed: Bool
    let usesNaturalHeight: Bool
    let measuredHeight: CGFloat
    let preferredColumn: Int?

    init(
        rowSpan: Int,
        isCollapsed: Bool,
        usesNaturalHeight: Bool,
        measuredHeight: CGFloat,
        preferredColumn: Int? = nil
    ) {
        self.rowSpan = rowSpan
        self.isCollapsed = isCollapsed
        self.usesNaturalHeight = usesNaturalHeight
        self.measuredHeight = measuredHeight
        self.preferredColumn = preferredColumn
    }
}

private struct BentoGridRowSpanKey: nonisolated LayoutValueKey {
    static let defaultValue: Int = 1
}

private struct BentoGridCollapsedKey: nonisolated LayoutValueKey {
    static let defaultValue: Bool = false
}

private struct BentoGridNaturalHeightKey: nonisolated LayoutValueKey {
    static let defaultValue: Bool = false
}

private struct BentoGridPreferredColumnKey: nonisolated LayoutValueKey {
    static let defaultValue: Int? = nil
}

extension View {
    /// Marks how many grid rows this item should span inside `HomeBentoGridLayout`.
    func bentoGridRowSpan(_ span: Int) -> some View {
        layoutValue(key: BentoGridRowSpanKey.self, value: max(1, span))
    }

    /// Marks whether this item is collapsed into a half-height ribbon inside `HomeBentoGridLayout`.
    func bentoGridCollapsed(_ isCollapsed: Bool) -> some View {
        layoutValue(key: BentoGridCollapsedKey.self, value: isCollapsed)
    }

    /// Marks whether this item should occupy its own measured natural height instead of a fixed row multiple.
    func bentoGridNaturalHeight(_ usesNaturalHeight: Bool) -> some View {
        layoutValue(key: BentoGridNaturalHeightKey.self, value: usesNaturalHeight)
    }

    /// Pins this item to a specific grid column when `columnCount > 1` so neighboring columns remain stable.
    func bentoGridPreferredColumn(_ column: Int?) -> some View {
        layoutValue(key: BentoGridPreferredColumnKey.self, value: column)
    }
}

/// Adaptive multi-column bento/masonry layout supporting half-height collapsed ribbons,
/// 2-row list cards, and variable-height expanded group cards with shortest-column packing.
struct HomeBentoGridLayout: Layout {
    struct CacheData {
        var measuredWidth: CGFloat = 0
        var columnCount: Int = 1
        var columnWidth: CGFloat = 360
        var unitRowHeight: CGFloat = 118
        var frames: [BentoItemFrame] = []
        var totalHeight: CGFloat = 0
    }

    var minColumnWidth: CGFloat?
    var horizontalSpacing: CGFloat
    var verticalSpacing: CGFloat
    var fallbackUnitRowHeight: CGFloat = 118

    func makeCache(subviews: Subviews) -> CacheData {
        CacheData()
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) -> CGSize {
        let availableWidth = proposal.width ?? minColumnWidth ?? 360
        updateCache(&cache, availableWidth: availableWidth, subviews: subviews)
        return CGSize(width: availableWidth, height: cache.totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) {
        if cache.frames.count != subviews.count || abs(cache.measuredWidth - bounds.width) > 0.5 {
            updateCache(&cache, availableWidth: bounds.width, subviews: subviews)
        }

        for (index, subview) in subviews.enumerated() where index < cache.frames.count {
            let frame = cache.frames[index]
            let x = bounds.minX + CGFloat(frame.col) * (cache.columnWidth + horizontalSpacing)
            let y = bounds.minY + frame.y
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: cache.columnWidth, height: frame.height)
            )
        }
    }

    private func updateCache(_ cache: inout CacheData, availableWidth: CGFloat, subviews: Subviews) {
        let colCount: Int
        if let minCol = minColumnWidth {
            colCount = max(1, Int((availableWidth + horizontalSpacing) / (minCol + horizontalSpacing)))
        } else {
            colCount = 1
        }
        let colWidth = max(1, (availableWidth - CGFloat(max(0, colCount - 1)) * horizontalSpacing) / CGFloat(colCount))
        let rowSpans = subviews.map { max(1, $0[BentoGridRowSpanKey.self]) }
        let collapsedFlags = subviews.map { $0[BentoGridCollapsedKey.self] }
        let naturalHeightFlags = subviews.map { $0[BentoGridNaturalHeightKey.self] }
        let preferredColumns = subviews.map { $0[BentoGridPreferredColumnKey.self] }

        var measuredMaxUnitHeight: CGFloat = 0
        var measuredHeights: [CGFloat] = Array(repeating: 0, count: subviews.count)
        for (index, subview) in subviews.enumerated() {
            if collapsedFlags[index] || naturalHeightFlags[index] {
                measuredHeights[index] = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil)).height
            } else if rowSpans[index] == 1 {
                let size = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil))
                measuredMaxUnitHeight = max(measuredMaxUnitHeight, size.height)
            }
        }
        let unitRowHeight = measuredMaxUnitHeight > 0 ? measuredMaxUnitHeight : fallbackUnitRowHeight
        let itemSizings = (0..<subviews.count).map { index in
            BentoItemSizing(
                rowSpan: rowSpans[index],
                isCollapsed: collapsedFlags[index],
                usesNaturalHeight: naturalHeightFlags[index],
                measuredHeight: measuredHeights[index],
                preferredColumn: preferredColumns[index]
            )
        }
        let masonry = Self.computeMasonryFrames(
            items: itemSizings,
            columnCount: colCount,
            unitRowHeight: unitRowHeight,
            verticalSpacing: verticalSpacing
        )

        cache.measuredWidth = availableWidth
        cache.columnCount = colCount
        cache.columnWidth = colWidth
        cache.unitRowHeight = unitRowHeight
        cache.frames = masonry.frames
        cache.totalHeight = masonry.totalHeight
    }

    /// Returns the half-card ribbon height so two stacked collapsed ribbons plus one vertical gap
    /// equal one full `unitRowHeight`.
    nonisolated static func collapsedRibbonHeight(
        unitRowHeight: CGFloat,
        verticalSpacing: CGFloat
    ) -> CGFloat {
        max(44, (unitRowHeight - verticalSpacing) / 2.0)
    }

    /// Places items into columns using shortest-column masonry packing and stacks consecutive
    /// collapsed ribbons vertically in pairs so adjacent full-height cards stay aligned.
    nonisolated static func computeMasonryFrames(
        items: [BentoItemSizing],
        columnCount: Int,
        unitRowHeight: CGFloat,
        verticalSpacing: CGFloat
    ) -> (frames: [BentoItemFrame], totalHeight: CGFloat) {
        let cols = max(1, columnCount)
        var colY = Array(repeating: CGFloat(0), count: cols)
        var pendingHalfRibbonCol: Int? = nil
        let targetRibbon = collapsedRibbonHeight(unitRowHeight: unitRowHeight, verticalSpacing: verticalSpacing)

        var frames: [BentoItemFrame] = []
        frames.reserveCapacity(items.count)

        for item in items {
            let height: CGFloat
            if item.isCollapsed || item.usesNaturalHeight {
                height = max(targetRibbon, item.measuredHeight)
            } else {
                let span = max(1, item.rowSpan)
                height = CGFloat(span) * unitRowHeight + CGFloat(span - 1) * verticalSpacing
            }

            let chosenCol: Int
            if cols > 1, let pref = item.preferredColumn, pref >= 0 && pref < cols {
                chosenCol = pref
                pendingHalfRibbonCol = nil
            } else {
                var minCol = 0
                var bestY = colY[0]
                for c in 1..<cols where colY[c] < bestY - 0.5 {
                    bestY = colY[c]
                    minCol = c
                }

                if item.isCollapsed && cols > 1,
                   let pairCol = pendingHalfRibbonCol,
                   colY[pairCol] <= colY[minCol] + targetRibbon + verticalSpacing + 0.5 {
                    chosenCol = pairCol
                    pendingHalfRibbonCol = nil
                } else {
                    chosenCol = minCol
                    pendingHalfRibbonCol = (item.isCollapsed && cols > 1) ? minCol : nil
                }
            }

            let y = colY[chosenCol]
            frames.append(BentoItemFrame(col: chosenCol, y: y, height: height))
            colY[chosenCol] = y + height + verticalSpacing
        }

        let totalHeight = frames.isEmpty ? 0 : max(0, (colY.max() ?? 0) - verticalSpacing)
        return (frames, totalHeight)
    }

    /// Computes per-row heights and origins so rows containing only collapsed ribbon items shrink
    /// cleanly to ribbon height while rows containing expanded items keep `unitRowHeight`.
    nonisolated static func computeRowMetrics(
        placements: [BentoCellPlacement],
        totalRows: Int,
        collapsedFlags: [Bool],
        collapsedHeights: [CGFloat?],
        unitRowHeight: CGFloat,
        verticalSpacing: CGFloat
    ) -> (rowHeights: [CGFloat], rowOrigins: [CGFloat], totalHeight: CGFloat) {
        guard totalRows > 0 else {
            return ([], [], 0)
        }
        var rowHeights: [CGFloat] = Array(repeating: unitRowHeight, count: totalRows)
        for row in 0..<totalRows {
            var indicesInRow: [Int] = []
            for (index, placement) in placements.enumerated() {
                if row >= placement.row && row < placement.row + placement.rowSpan {
                    indicesInRow.append(index)
                }
            }
            if !indicesInRow.isEmpty && indicesInRow.allSatisfy({ idx in
                idx < collapsedFlags.count && collapsedFlags[idx]
            }) {
                let maxRibbonHeight = indicesInRow.reduce(CGFloat(0)) { currentMax, idx in
                    let candidate = (idx < collapsedHeights.count ? collapsedHeights[idx] : nil) ?? 54
                    return max(currentMax, candidate)
                }
                rowHeights[row] = max(44, maxRibbonHeight)
            } else {
                rowHeights[row] = unitRowHeight
            }
        }

        var rowOrigins: [CGFloat] = []
        rowOrigins.reserveCapacity(totalRows)
        var currentY: CGFloat = 0
        for row in 0..<totalRows {
            rowOrigins.append(currentY)
            currentY += rowHeights[row] + (row + 1 < totalRows ? verticalSpacing : 0)
        }
        let totalHeight = rowHeights.reduce(0, +) + CGFloat(max(0, totalRows - 1)) * verticalSpacing
        return (rowHeights, rowOrigins, totalHeight)
    }

    /// Computes compact 2D top-to-bottom, left-to-right grid placements where `rowSpan > 1` items
    /// occupy consecutive vertical slots in a single column while shorter items pack beside them.
    nonisolated static func computePlacements(
        rowSpans: [Int],
        columnCount: Int
    ) -> (placements: [BentoCellPlacement], totalRows: Int) {
        let cols = max(1, columnCount)
        var occupied: [[Bool]] = []
        var placements: [BentoCellPlacement] = []
        placements.reserveCapacity(rowSpans.count)
        var maxRowUsed = 0

        func ensureRows(_ count: Int) {
            while occupied.count < count {
                occupied.append(Array(repeating: false, count: cols))
            }
        }

        for rawSpan in rowSpans {
            let span = max(1, rawSpan)
            var row = 0
            var placed = false

            while !placed {
                ensureRows(row + span)
                for col in 0..<cols {
                    let fits = (0..<span).allSatisfy { offset in
                        !occupied[row + offset][col]
                    }
                    if fits {
                        for offset in 0..<span {
                            occupied[row + offset][col] = true
                        }
                        placements.append(BentoCellPlacement(row: row, col: col, rowSpan: span))
                        maxRowUsed = max(maxRowUsed, row + span)
                        placed = true
                        break
                    }
                }
                if !placed {
                    row += 1
                }
            }
        }

        return (placements, maxRowUsed)
    }
}
