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

private struct BentoGridRowSpanKey: nonisolated LayoutValueKey {
    static let defaultValue: Int = 1
}

private struct BentoGridCollapsedKey: nonisolated LayoutValueKey {
    static let defaultValue: Bool = false
}

extension View {
    /// Marks how many grid rows this item should span inside `HomeBentoGridLayout`.
    func bentoGridRowSpan(_ span: Int) -> some View {
        layoutValue(key: BentoGridRowSpanKey.self, value: max(1, span))
    }

    /// Marks whether this item is collapsed into a compact ribbon inside `HomeBentoGridLayout`.
    func bentoGridCollapsed(_ isCollapsed: Bool) -> some View {
        layoutValue(key: BentoGridCollapsedKey.self, value: isCollapsed)
    }
}

/// Adaptive multi-column grid layout supporting multi-row bento cards (`bentoGridRowSpan(2)`).
struct HomeBentoGridLayout: Layout {
    struct CacheData {
        var measuredWidth: CGFloat = 0
        var columnCount: Int = 1
        var columnWidth: CGFloat = 360
        var unitRowHeight: CGFloat = 118
        var placements: [BentoCellPlacement] = []
        var totalRows: Int = 0
        var rowHeights: [CGFloat] = []
        var rowOrigins: [CGFloat] = []
        var totalHeight: CGFloat = 0
        var collapsedFlags: [Bool] = []
        var collapsedHeights: [CGFloat?] = []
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
        if cache.placements.count != subviews.count || abs(cache.measuredWidth - bounds.width) > 0.5 || cache.rowOrigins.count != cache.totalRows {
            updateCache(&cache, availableWidth: bounds.width, subviews: subviews)
        }

        for (index, subview) in subviews.enumerated() where index < cache.placements.count {
            let cell = cache.placements[index]
            let x = bounds.minX + CGFloat(cell.col) * (cache.columnWidth + horizontalSpacing)
            let y = bounds.minY + cache.rowOrigins[cell.row]
            if index < cache.collapsedFlags.count && cache.collapsedFlags[index] {
                let ribbonHeight = cache.collapsedHeights[index] ?? cache.rowHeights[cell.row]
                subview.place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: cache.columnWidth, height: ribbonHeight)
                )
            } else {
                let endRow = min(cache.rowHeights.count - 1, cell.row + cell.rowSpan - 1)
                let cellHeight = (cache.rowOrigins[endRow] + cache.rowHeights[endRow]) - cache.rowOrigins[cell.row]
                subview.place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: cache.columnWidth, height: cellHeight)
                )
            }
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

        var measuredMaxUnitHeight: CGFloat = 0
        var collapsedHeights: [CGFloat?] = Array(repeating: nil, count: subviews.count)
        for (index, subview) in subviews.enumerated() {
            if collapsedFlags[index] {
                let size = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil))
                collapsedHeights[index] = size.height
            } else if rowSpans[index] == 1 {
                let size = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil))
                measuredMaxUnitHeight = max(measuredMaxUnitHeight, size.height)
            }
        }
        let unitRowHeight = measuredMaxUnitHeight > 0 ? measuredMaxUnitHeight : fallbackUnitRowHeight
        let (placements, totalRows) = Self.computePlacements(rowSpans: rowSpans, columnCount: colCount)
        let rowMetrics = Self.computeRowMetrics(
            placements: placements,
            totalRows: totalRows,
            collapsedFlags: collapsedFlags,
            collapsedHeights: collapsedHeights,
            unitRowHeight: unitRowHeight,
            verticalSpacing: verticalSpacing
        )

        cache.measuredWidth = availableWidth
        cache.columnCount = colCount
        cache.columnWidth = colWidth
        cache.unitRowHeight = unitRowHeight
        cache.placements = placements
        cache.totalRows = totalRows
        cache.rowHeights = rowMetrics.rowHeights
        cache.rowOrigins = rowMetrics.rowOrigins
        cache.totalHeight = rowMetrics.totalHeight
        cache.collapsedFlags = collapsedFlags
        cache.collapsedHeights = collapsedHeights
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
