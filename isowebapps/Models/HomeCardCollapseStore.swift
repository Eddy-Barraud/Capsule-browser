//
//  HomeCardCollapseStore.swift
//  isowebapps
//
//  Description:
//  Per-device persistence helpers for collapsed Home Screen capsule group IDs.
//

import Foundation

nonisolated enum HomeCardCollapseStore {
    static let collapsedGroupIDsKey = "home_collapsed_group_ids"

    static func decodeIDs(_ raw: String) -> Set<UUID> {
        guard !raw.isEmpty else { return [] }
        var result = Set<UUID>()
        for token in raw.split(separator: ",") {
            let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
            if let uuid = UUID(uuidString: trimmed) {
                result.insert(uuid)
            }
        }
        return result
    }

    static func encodeIDs(_ ids: Set<UUID>) -> String {
        ids.map(\.uuidString)
            .sorted()
            .joined(separator: ",")
    }

    static func isCollapsed(id: UUID, in raw: String) -> Bool {
        decodeIDs(raw).contains(id)
    }

    static func toggle(id: UUID, in raw: String) -> String {
        var ids = decodeIDs(raw)
        if ids.contains(id) {
            ids.remove(id)
        } else {
            ids.insert(id)
        }
        return encodeIDs(ids)
    }

    static func remove(id: UUID, from raw: String) -> String {
        var ids = decodeIDs(raw)
        guard ids.remove(id) != nil else { return raw }
        return encodeIDs(ids)
    }
}
