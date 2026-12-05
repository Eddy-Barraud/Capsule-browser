//
//  SavedURLEntry.swift
//  isowebapps
//
//  Description:
//  Shared SwiftData persistence model (`SavedURLEntry`) and list discriminator
//  (`SavedURLListKind`) backing both the Reading List and Browsing History features.
//

import Foundation
import SwiftData

/// Discriminates between Reading List and Browsing History entries stored in `SavedURLEntry`.
enum SavedURLListKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case readingList = "readingList"
    case history = "history"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .readingList: return "Reading List"
        case .history: return "History"
        }
    }

    var iconName: String {
        switch self {
        case .readingList: return "eyeglasses"
        case .history: return "clock.arrow.circlepath"
        }
    }

    var emptyStateIcon: String {
        switch self {
        case .readingList: return "eyeglasses"
        case .history: return "clock"
        }
    }

    var emptyStateTitle: String {
        switch self {
        case .readingList: return "Reading List is Empty"
        case .history: return "No Browsing History"
        }
    }

    var emptyStateSubtitle: String {
        switch self {
        case .readingList:
            return "Tap the Reading List button in any capsule's bottom bar to save a page for later."
        case .history:
            return "Pages you visit in capsules will appear here chronologically with timestamps."
        }
    }

    var clearConfirmationTitle: String {
        switch self {
        case .readingList: return "Clear Reading List?"
        case .history: return "Clear Browsing History?"
        }
    }

    var clearConfirmationMessage: String {
        switch self {
        case .readingList:
            return "This will permanently remove all saved URLs from your Reading List."
        case .history:
            return "This will permanently remove all browsing history entries."
        }
    }

    var clearDestructiveActionTitle: String {
        switch self {
        case .readingList: return "Clear Reading List"
        case .history: return "Clear History"
        }
    }

    var removeSingleActionTitle: String {
        switch self {
        case .readingList: return "Remove from Reading List"
        case .history: return "Delete from History"
        }
    }

    nonisolated var enabledStorageKey: String {
        switch self {
        case .readingList: return "reading_list_enabled"
        case .history: return "browsing_history_enabled"
        }
    }

    nonisolated var defaultEnabled: Bool {
        switch self {
        case .readingList: return true
        case .history: return false
        }
    }

    nonisolated var displayOrderStorageKey: String {
        switch self {
        case .readingList: return "reading_list_card_display_order"
        case .history: return "history_card_display_order"
        }
    }

    nonisolated var defaultDisplayOrder: Int {
        switch self {
        case .readingList: return 10_000
        case .history: return 10_001
        }
    }

    nonisolated var collapsedStorageKey: String {
        switch self {
        case .readingList: return "reading_list_card_collapsed"
        case .history: return "history_card_collapsed"
        }
    }

    var showsTimestamp: Bool {
        switch self {
        case .readingList: return false
        case .history: return true
        }
    }
}

/// Shared CloudKit-compatible SwiftData model representing an entry in either the Reading List or Browsing History.
@Model
final class SavedURLEntry {
    var id: UUID = UUID()
    var kindRaw: String = "readingList"
    var urlString: String = "https://"
    var title: String = ""
    var capsuleId: UUID? = nil
    var capsuleName: String? = nil
    var iconData: Data? = nil
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        kind: SavedURLListKind = .readingList,
        urlString: String = "https://",
        title: String = "",
        capsuleId: UUID? = nil,
        capsuleName: String? = nil,
        iconData: Data? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.urlString = urlString
        self.title = title
        self.capsuleId = capsuleId
        self.capsuleName = capsuleName
        self.iconData = iconData
        self.createdAt = createdAt
    }

    var listKind: SavedURLListKind {
        get { SavedURLListKind(rawValue: kindRaw) ?? .readingList }
        set { kindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return WebAppNamingHelper.domainName(from: urlString) ?? urlString
    }

    var displayURL: String {
        guard let parsed = URL(string: urlString), let host = parsed.host, !host.isEmpty else {
            return urlString
        }
        let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let path = parsed.path
        if path.isEmpty || path == "/" {
            return cleanHost
        }
        return cleanHost + path
    }
}
