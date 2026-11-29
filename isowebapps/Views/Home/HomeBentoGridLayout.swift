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

extension View {
    /// Marks how many grid rows this item should span inside `HomeBentoGridLayout`.
    func bentoGridRowSpan(_ span: Int) -> some View {
        layoutValue(key: BentoGridRowSpanKey.self, value: max(1, span))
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
        let totalHeight: CGFloat = cache.totalRows > 0
            ? CGFloat(cache.totalRows) * cache.unitRowHeight + CGFloat(max(0, cache.totalRows - 1)) * verticalSpacing
            : 0
        return CGSize(width: availableWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) {
        if cache.placements.count != subviews.count || abs(cache.measuredWidth - bounds.width) > 0.5 {
            updateCache(&cache, availableWidth: bounds.width, subviews: subviews)
        }

        for (index, subview) in subviews.enumerated() where index < cache.placements.count {
            let cell = cache.placements[index]
            let x = bounds.minX + CGFloat(cell.col) * (cache.columnWidth + horizontalSpacing)
            let y = bounds.minY + CGFloat(cell.row) * (cache.unitRowHeight + verticalSpacing)
            let cellHeight = CGFloat(cell.rowSpan) * cache.unitRowHeight
                + CGFloat(max(0, cell.rowSpan - 1)) * verticalSpacing
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: cache.columnWidth, height: cellHeight)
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

        var measuredMaxUnitHeight: CGFloat = 0
        for (index, subview) in subviews.enumerated() where rowSpans[index] == 1 {
            let size = subview.sizeThatFits(ProposedViewSize(width: colWidth, height: nil))
            measuredMaxUnitHeight = max(measuredMaxUnitHeight, size.height)
        }
        let unitRowHeight = measuredMaxUnitHeight > 0 ? measuredMaxUnitHeight : fallbackUnitRowHeight
        let (placements, totalRows) = Self.computePlacements(rowSpans: rowSpans, columnCount: colCount)

        cache.measuredWidth = availableWidth
        cache.columnCount = colCount
        cache.columnWidth = colWidth
        cache.unitRowHeight = unitRowHeight
        cache.placements = placements
        cache.totalRows = totalRows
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
