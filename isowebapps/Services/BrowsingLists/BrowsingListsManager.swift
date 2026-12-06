//
//  BrowsingListsManager.swift
//  isowebapps
//
//  Description:
//  Shared service, redirect-filtering history state machine (`MainFrameHistoryTracker`),
//  and URL launch target resolver powering both Reading List and Browsing History.
//

import Foundation
import SwiftData
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Resolved launch destination when tapping an item in Reading List or Browsing History.
nonisolated enum SavedURLLaunchTarget: Equatable, Sendable {
    case existingCapsule(appId: UUID, urlString: String)
    case ephemeralCapsule(name: String, urlString: String)
    case invalid
}

/// Pure, deterministic state machine that tracks URL-bar (`navigationState.currentURLString`)
/// changes for history recording, filtering pre-commit/provisional redirects and transient hops
/// while capturing both full-page navigations and SPA (`pushState`) URL changes.
nonisolated struct URLBarHistoryTracker: Sendable {
    enum Action: Equatable, Sendable {
        case idle
        case cancelPending
        case schedule(urlString: String)
        case updateRecordedTitle(entryId: UUID, urlString: String, newTitle: String)
    }

    let settleInterval: TimeInterval
    private(set) var pendingURLString: String? = nil
    private(set) var pendingScheduledAt: Date? = nil
    private(set) var lastRecordedNormalizedURL: String? = nil
    private(set) var lastRecordedEntryID: UUID? = nil
    private(set) var lastRecordedTitle: String = ""

    init(settleInterval: TimeInterval = 0.5) {
        self.settleInterval = settleInterval
    }

    mutating func evaluate(
        currentURLString: String,
        currentTitle: String,
        isHistoryEnabled: Bool,
        hasCommittedAnyLoad: Bool,
        isProvisionalNavigation: Bool,
        isReaderLoading: Bool,
        now: Date = Date()
    ) -> Action {
        guard isHistoryEnabled,
              hasCommittedAnyLoad,
              !isProvisionalNavigation,
              !isReaderLoading,
              BrowsingListsManager.isRecordableWebURL(currentURLString) else {
            if pendingURLString != nil {
                pendingURLString = nil
                pendingScheduledAt = nil
                return .cancelPending
            }
            return .idle
        }

        let norm = BrowsingListsManager.normalizedURLKey(currentURLString)
        let trimmedTitle = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        if norm == lastRecordedNormalizedURL {
            let hadPending = (pendingURLString != nil)
            pendingURLString = nil
            pendingScheduledAt = nil
            if let entryId = lastRecordedEntryID,
               !trimmedTitle.isEmpty,
               trimmedTitle != lastRecordedTitle {
                lastRecordedTitle = trimmedTitle
                return .updateRecordedTitle(entryId: entryId, urlString: currentURLString, newTitle: trimmedTitle)
            }
            return hadPending ? .cancelPending : .idle
        }

        if let pending = pendingURLString,
           BrowsingListsManager.normalizedURLKey(pending) == norm {
            pendingURLString = currentURLString
            return .idle
        }

        pendingURLString = currentURLString
        pendingScheduledAt = now
        return .schedule(urlString: currentURLString)
    }

    mutating func takeReadyCandidate(
        currentURLString: String,
        currentTitle: String,
        isHistoryEnabled: Bool,
        isProvisionalNavigation: Bool,
        isReaderLoading: Bool,
        now: Date = Date()
    ) -> (urlString: String, title: String)? {
        guard isHistoryEnabled,
              !isProvisionalNavigation,
              !isReaderLoading,
              let pending = pendingURLString,
              let scheduledAt = pendingScheduledAt,
              now.timeIntervalSince(scheduledAt) >= settleInterval else {
            return nil
        }

        let norm = BrowsingListsManager.normalizedURLKey(currentURLString)
        guard BrowsingListsManager.normalizedURLKey(pending) == norm,
              BrowsingListsManager.isRecordableWebURL(currentURLString) else {
            return nil
        }

        pendingURLString = nil
        pendingScheduledAt = nil
        let resolvedTitle = resolvedCandidateTitle(currentTitle: currentTitle)
        return (currentURLString, resolvedTitle)
    }

    mutating func markRecorded(urlString: String, entryID: UUID?, recordedTitle: String) {
        lastRecordedNormalizedURL = BrowsingListsManager.normalizedURLKey(urlString)
        lastRecordedEntryID = entryID
        let trimmed = recordedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            lastRecordedTitle = trimmed
        }
    }

    mutating func flushPendingOnClose(
        isHistoryEnabled: Bool,
        isProvisionalNavigation: Bool,
        isReaderLoading: Bool,
        currentTitle: String
    ) -> (urlString: String, title: String)? {
        guard let pending = pendingURLString else { return nil }
        pendingURLString = nil
        pendingScheduledAt = nil
        guard isHistoryEnabled,
              !isProvisionalNavigation,
              !isReaderLoading,
              BrowsingListsManager.isRecordableWebURL(pending) else {
            return nil
        }
        let norm = BrowsingListsManager.normalizedURLKey(pending)
        guard norm != lastRecordedNormalizedURL else { return nil }
        let resolvedTitle = resolvedCandidateTitle(currentTitle: currentTitle)
        return (pending, resolvedTitle)
    }

    private func resolvedCandidateTitle(currentTitle: String) -> String {
        let trimmed = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if lastRecordedNormalizedURL == nil || trimmed != lastRecordedTitle {
            return trimmed
        }
        return ""
    }
}

/// Shared coordinator managing Reading List and Browsing History persistence, deduplication,
/// icon fetching/caching, and capsule reopening.
@MainActor
final class BrowsingListsManager {
    static let shared = BrowsingListsManager()
    nonisolated static let maxHistoryEntries = 1000
    private static let maxCachedIconHosts = 128

    private var cachedIconsByHost: [String: Data] = [:]
    private var failedIconHosts: Set<String> = []
    private var inFlightIconFetches: [String: Task<Data?, Never>] = [:]

    private init() {}

    func releaseInMemoryCaches() {
        cachedIconsByHost.removeAll(keepingCapacity: false)
        failedIconHosts.removeAll(keepingCapacity: false)
    }

    private func cacheIcon(_ data: Data, forHost host: String) {
        if cachedIconsByHost[host] == nil && cachedIconsByHost.count >= Self.maxCachedIconHosts {
            cachedIconsByHost.removeAll(keepingCapacity: false)
        }
        cachedIconsByHost[host] = data
    }

    // MARK: - Feature Flags

    nonisolated static var isReadingListEnabled: Bool {
        if UserDefaults.standard.object(forKey: SavedURLListKind.readingList.enabledStorageKey) == nil {
            return SavedURLListKind.readingList.defaultEnabled
        }
        return UserDefaults.standard.bool(forKey: SavedURLListKind.readingList.enabledStorageKey)
    }

    nonisolated static var isHistoryEnabled: Bool {
        if UserDefaults.standard.object(forKey: SavedURLListKind.history.enabledStorageKey) == nil {
            return SavedURLListKind.history.defaultEnabled
        }
        return UserDefaults.standard.bool(forKey: SavedURLListKind.history.enabledStorageKey)
    }

    nonisolated static func isEnabled(_ kind: SavedURLListKind) -> Bool {
        switch kind {
        case .readingList: return isReadingListEnabled
        case .history: return isHistoryEnabled
        }
    }

    // MARK: - URL Validation & Formatting

    nonisolated static func isKnownRedirectURL(_ url: URL) -> Bool {
        if ReaderHTMLUtilities.isKnownJSRedirectorURL(url) {
            return true
        }
        guard let host = url.host?.lowercased() else { return false }
        let redirectHosts: Set<String> = [
            "out.reddit.com",
            "t.co",
            "l.facebook.com",
            "lm.facebook.com",
            "lnkd.in"
        ]
        return redirectHosts.contains(host)
    }

    nonisolated static func isRecordableWebURL(_ urlString: String) -> Bool {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.lowercased() != "about:blank",
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host,
              !host.isEmpty else {
            return false
        }
        if ReaderHTMLUtilities.isRobotCheckURL(url) || isKnownRedirectURL(url) {
            return false
        }
        return true
    }

    nonisolated static func normalizedURLKey(_ urlString: String) -> String {
        CloudSyncManager.normalizedURL(urlString)
    }

    nonisolated static func formattedHistoryTimestamp(
        _ date: Date,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return "Today, " + date.formatted(date: .omitted, time: .shortened)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday, " + date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    nonisolated static func downsampleIconData(_ rawData: Data, maxPixelSize: CGFloat = 64) -> Data? {
        guard !rawData.isEmpty else { return nil }
        return IconImageCache.normalizedPNGData(from: rawData, maxPixelSize: maxPixelSize)
    }

    // MARK: - Capsule Reopening Resolution

    static func resolveLaunchTarget(
        for entry: SavedURLEntry,
        availableCapsules: [WebAppItem]
    ) -> SavedURLLaunchTarget {
        let trimmed = entry.urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed),
              let scheme = parsed.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = parsed.host,
              !host.isEmpty else {
            return .invalid
        }

        if let cid = entry.capsuleId,
           availableCapsules.contains(where: { $0.id == cid }) {
            return .existingCapsule(appId: cid, urlString: trimmed)
        }

        let resolvedName = host.isEmpty ? "Web Capsule" : host
        return .ephemeralCapsule(name: resolvedName, urlString: trimmed)
    }

    // MARK: - Shared Persistence Operations

    func containsReadingListURL(_ urlString: String, in entries: [SavedURLEntry]) -> Bool {
        let targetKey = Self.normalizedURLKey(urlString)
        guard !targetKey.isEmpty else { return false }
        return entries.contains { entry in
            entry.listKind == .readingList && Self.normalizedURLKey(entry.urlString) == targetKey
        }
    }

    @discardableResult
    func addEntry(
        kind: SavedURLListKind,
        urlString: String,
        title: String?,
        appItem: WebAppItem?,
        in context: ModelContext,
        visitedAt: Date = Date(),
        fetchFaviconIfMissing: Bool = true
    ) -> SavedURLEntry? {
        guard Self.isEnabled(kind) else { return nil }
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isRecordableWebURL(trimmedURL) else {
            #if DEBUG
            print("[\(kind == .history ? "History" : "ReadingList")] Skipped non-recordable URL: '\(trimmedURL)'")
            #endif
            return nil
        }

        let persistedCapsuleId: UUID? = (appItem?.modelContext != nil) ? appItem?.id : nil
        let persistedCapsuleName: String? = (appItem?.modelContext != nil) ? appItem?.name : nil
        let cleanTitle: String = {
            let candidate = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !candidate.isEmpty {
                return candidate
            }
            return WebAppNamingHelper.domainName(from: trimmedURL) ?? trimmedURL
        }()

        let immediateIcon = cachedIcon(for: trimmedURL, appItem: appItem, in: context)
        let normKey = Self.normalizedURLKey(trimmedURL)
        let kindRaw = kind.rawValue

        if kind == .readingList {
            let descriptor = FetchDescriptor<SavedURLEntry>(
                predicate: #Predicate { $0.kindRaw == kindRaw },
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            let existing = (try? context.fetch(descriptor)) ?? []
            if let match = existing.first(where: { Self.normalizedURLKey($0.urlString) == normKey }) {
                match.urlString = trimmedURL
                match.title = cleanTitle
                match.capsuleId = persistedCapsuleId
                match.capsuleName = persistedCapsuleName
                match.createdAt = visitedAt
                if match.iconData == nil, let immediateIcon {
                    match.iconData = immediateIcon
                }
                try? context.save()
                #if DEBUG
                print("[ReadingList] Updated existing entry in storage: id=\(match.id), title='\(cleanTitle)', url='\(trimmedURL)', capsuleId=\(persistedCapsuleId?.uuidString ?? "nil")")
                #endif
                if fetchFaviconIfMissing && match.iconData == nil {
                    Task { @MainActor [weak self] in
                        await self?.backfillIconIfNeeded(for: match, in: context)
                    }
                }
                return match
            }
        } else {
            let descriptor = FetchDescriptor<SavedURLEntry>(
                predicate: #Predicate { $0.kindRaw == kindRaw },
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            let existing = (try? context.fetch(descriptor)) ?? []
            if let latest = existing.first,
               latest.capsuleId == persistedCapsuleId,
               Self.normalizedURLKey(latest.urlString) == normKey,
               abs(visitedAt.timeIntervalSince(latest.createdAt)) <= 30.0 {
                latest.createdAt = visitedAt
                latest.title = cleanTitle
                if latest.iconData == nil, let immediateIcon {
                    latest.iconData = immediateIcon
                }
                try? context.save()
                #if DEBUG
                print("[History] Updated recent entry in storage: id=\(latest.id), title='\(cleanTitle)', url='\(trimmedURL)', capsule='\(persistedCapsuleName ?? "ephemeral")' (id=\(persistedCapsuleId?.uuidString ?? "nil"))")
                #endif
                return latest
            }
        }

        let entry = SavedURLEntry(
            kind: kind,
            urlString: trimmedURL,
            title: cleanTitle,
            capsuleId: persistedCapsuleId,
            capsuleName: persistedCapsuleName,
            iconData: immediateIcon,
            createdAt: visitedAt
        )
        context.insert(entry)

        if kind == .history {
            pruneExcessHistoryEntries(in: context)
        }
        try? context.save()
        #if DEBUG
        print("[\(kind == .history ? "History" : "ReadingList")] Added entry to storage: id=\(entry.id), title='\(cleanTitle)', url='\(trimmedURL)', capsule='\(persistedCapsuleName ?? "ephemeral")' (id=\(persistedCapsuleId?.uuidString ?? "nil"))")
        #endif

        if fetchFaviconIfMissing && entry.iconData == nil {
            Task { @MainActor [weak self] in
                await self?.backfillIconIfNeeded(for: entry, in: context)
            }
        }
        return entry
    }

    func updateEntryTitleIfMatching(
        entryId: UUID,
        expectedURLString: String,
        newTitle: String,
        in context: ModelContext
    ) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let descriptor = FetchDescriptor<SavedURLEntry>(
            predicate: #Predicate { $0.id == entryId }
        )
        guard let entry = (try? context.fetch(descriptor))?.first else { return }
        let expectedNorm = Self.normalizedURLKey(expectedURLString)
        guard Self.normalizedURLKey(entry.urlString) == expectedNorm,
              entry.title != trimmed else {
            return
        }
        entry.title = trimmed
        try? context.save()
        #if DEBUG
        print("[History] Updated entry title in storage: id=\(entry.id), title='\(trimmed)', url='\(entry.urlString)'")
        #endif
    }

    func removeEntry(_ entry: SavedURLEntry, in context: ModelContext) {
        context.delete(entry)
        try? context.save()
    }

    func clearAll(kind: SavedURLListKind, in context: ModelContext) {
        let targetKindRaw = kind.rawValue
        let descriptor = FetchDescriptor<SavedURLEntry>(
            predicate: #Predicate { $0.kindRaw == targetKindRaw }
        )
        if let entries = try? context.fetch(descriptor) {
            for entry in entries {
                context.delete(entry)
            }
            try? context.save()
        }
    }

    // MARK: - Icon Lookup & Async Backfill

    private func pruneExcessHistoryEntries(in context: ModelContext) {
        let historyRaw = SavedURLListKind.history.rawValue
        let descriptor = FetchDescriptor<SavedURLEntry>(
            predicate: #Predicate { $0.kindRaw == historyRaw },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        guard let allHistory = try? context.fetch(descriptor),
              allHistory.count > Self.maxHistoryEntries else {
            return
        }
        for stale in allHistory.dropFirst(Self.maxHistoryEntries) {
            context.delete(stale)
        }
    }

    private func cachedIcon(for urlString: String, appItem: WebAppItem?, in context: ModelContext) -> Data? {
        let host = URL(string: urlString)?.host?.lowercased()
        if let host, let cached = cachedIconsByHost[host] {
            return cached
        }
        if let appItem,
           let appIconData = appItem.iconData,
           let targetDomain = WebAppNamingHelper.domainName(from: urlString),
           let appDomain = WebAppNamingHelper.domainName(from: appItem.urlString),
           targetDomain == appDomain {
            let downsampled = Self.downsampleIconData(appIconData) ?? appIconData
            if let host {
                cacheIcon(downsampled, forHost: host)
            }
            return downsampled
        }
        if let host {
            let entries = (try? context.fetch(FetchDescriptor<SavedURLEntry>())) ?? []
            if let existingWithIcon = entries.first(where: {
                $0.iconData != nil && URL(string: $0.urlString)?.host?.lowercased() == host
            }), let icon = existingWithIcon.iconData {
                cacheIcon(icon, forHost: host)
                return icon
            }
        }
        return nil
    }

    func backfillIconIfNeeded(for entry: SavedURLEntry, in context: ModelContext) async {
        guard entry.iconData == nil,
              let url = URL(string: entry.urlString),
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return
        }

        if let cached = cachedIconsByHost[host] {
            if entry.modelContext != nil && entry.iconData == nil {
                entry.iconData = cached
                try? context.save()
            }
            return
        }

        if failedIconHosts.contains(host) {
            return
        }

        let fetchTask: Task<Data?, Never>
        if let existingTask = inFlightIconFetches[host] {
            fetchTask = existingTask
        } else {
            let task = Task<Data?, Never> {
                guard let raw = await FaviconFetcher.fetchIcon(for: url) else { return nil }
                return Self.downsampleIconData(raw)
            }
            inFlightIconFetches[host] = task
            fetchTask = task
        }

        let resolvedIcon = await fetchTask.value
        inFlightIconFetches.removeValue(forKey: host)

        guard !Task.isCancelled else { return }

        guard let resolvedIcon else {
            if failedIconHosts.count >= 256 {
                failedIconHosts.removeAll(keepingCapacity: false)
            }
            failedIconHosts.insert(host)
            return
        }
        cacheIcon(resolvedIcon, forHost: host)

        let allEntries = (try? context.fetch(FetchDescriptor<SavedURLEntry>())) ?? []
        var didUpdate = false
        for candidate in allEntries where candidate.iconData == nil {
            if URL(string: candidate.urlString)?.host?.lowercased() == host {
                candidate.iconData = resolvedIcon
                didUpdate = true
            }
        }
        if entry.modelContext != nil && entry.iconData == nil {
            entry.iconData = resolvedIcon
            didUpdate = true
        }
        if didUpdate {
            try? context.save()
        }
    }
}
