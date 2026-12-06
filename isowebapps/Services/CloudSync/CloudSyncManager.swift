//
//  CloudSyncManager.swift
//  isowebapps
//
//  Created on 17/10/2026.
//
//  Description:
//  Manages optional iCloud (CloudKit) synchronization for SwiftData models (`WebAppItem`
//  and `WebAppGroup`). Defaults to local-only storage (`cloudKitDatabase: .none`) and
//  orchestrates data migration when toggling iCloud sync on or off.
//

import Foundation
import SwiftUI
import SwiftData
import CoreData
import CloudKit
import Combine

@MainActor
public final class CloudSyncManager: ObservableObject {
    public static let shared = CloudSyncManager()
    public nonisolated static let storageKey = "iCloudSyncEnabled"
    public nonisolated static let cloudKitContainerIdentifier = "iCloud.fr.trevalim.isowebapps"
    
    @Published public private(set) var isICloudSyncEnabled: Bool
    @Published public private(set) var activeContainer: ModelContainer
    @Published public private(set) var containerRefreshID: UUID = UUID()
    @Published public var isSyncingWithCloud: Bool = false
    @Published public var syncStatusError: String? = nil
    @Published public var lastSuccessfulSyncDate: Date? = nil
    @Published public var isSettingsSheetPresented: Bool = false
    @Published public var schemaInitStatusMessage: String? = nil
    @Published public private(set) var isResettingICloudData: Bool = false
    @Published public private(set) var isRepairingICloudData: Bool = false
    @Published public private(set) var resetStatusMessage: String? = nil
    @Published public var hasCorruptedCloudRelationshipError: Bool = false
    
    /// Sequential queue of same-name capsule conflicts presented one at a time.
    @Published public var pendingConflicts: [CapsuleSyncConflict] = []
    @Published public var totalConflictsInBatch: Int = 0
    @Published public var resolvedConflictsInBatch: Int = 0
    
    public var currentConflict: CapsuleSyncConflict? {
        pendingConflicts.first
    }
    
    var localContainerInstance: ModelContainer?
    var cloudContainerInstance: ModelContainer?
    var retiredContainers: [ModelContainer] = []
    var remoteChangeObserver: NSObjectProtocol?
    var cloudKitEventObserver: NSObjectProtocol?
    var remoteChangeDebounceTask: Task<Void, Never>?
    var activeCloudKitEventIDs: Set<UUID> = []
    var isPerformingInitialMerge: Bool = false
    var isManualSyncInFlight: Bool = false
    var isVerifyingAccountStatus: Bool = false
    var lastAccountVerificationDate: Date?
    var lastAppDidBecomeActiveDate: Date?
    nonisolated(unsafe) var syncIndicatorShowTask: Task<Void, Never>?
    nonisolated(unsafe) var syncIndicatorHideTask: Task<Void, Never>?
    var hasCompletedInitialCloudImport: Bool = false
    var lastKnownStoreSignature: Int?
    
    let accountVerificationCooldown: TimeInterval = 30.0
    let appActiveRefreshCooldown: TimeInterval = 5.0
    let passiveSyncShowDelayNanos: UInt64 = 400_000_000
    let passiveSyncHideDelayNanos: UInt64 = 600_000_000
    
    private nonisolated static let pendingCloudStoreResetKey = "pendingCloudStoreFileReset"
    private nonisolated static let didMigrateLegacyDefaultStoreKey = "didMigrateLegacyDefaultStore"
    private nonisolated static let cloudStoreGenerationKey = "cloudStoreGeneration"
    private nonisolated static let staleCloudStorePathsKey = "staleCloudStorePaths"
    
    /// Tracks capsules uploaded in the current activation session so late CloudKit imports with matching names also trigger conflict resolution.
    var uploadedSessionCapsules: [UUID: CapsuleSnapshot] = [:]
    
    private static let appSchema = Schema([
        WebAppItem.self,
        WebAppGroup.self,
        SavedURLEntry.self,
    ])
    
    private static var localStoreURL: URL {
        ensureApplicationSupportDirectory()
        return URL.applicationSupportDirectory.appending(path: "LocalStore.store")
    }
    
    private static var cloudStoreURL: URL {
        ensureApplicationSupportDirectory()
        let generation = UserDefaults.standard.integer(forKey: cloudStoreGenerationKey)
        let filename = generation > 0 ? "CloudStore-v\(generation).store" : "CloudStore.store"
        return URL.applicationSupportDirectory.appending(path: filename)
    }
    
    private static func ensureApplicationSupportDirectory() {
        try? FileManager.default.createDirectory(
            at: URL.applicationSupportDirectory,
            withIntermediateDirectories: true
        )
    }
    
    private init() {
        Self.cleanupStaleCloudStoreFilesOnLaunch()
        let enabled = UserDefaults.standard.object(forKey: Self.storageKey) as? Bool ?? false
        self.isICloudSyncEnabled = enabled
        
        if enabled {
            let (container, errorMessage) = Self.makeCloudContainer()
            self.syncStatusError = errorMessage
            if errorMessage == nil {
                self.cloudContainerInstance = container
            } else {
                self.localContainerInstance = container
            }
            self.activeContainer = container
        } else {
            let container = Self.makeLocalContainer()
            self.localContainerInstance = container
            self.activeContainer = container
        }
        
        deduplicateStore(in: self.activeContainer.mainContext)
        self.lastKnownStoreSignature = Self.computeStoreSignature(in: self.activeContainer.mainContext)
        setupRemoteChangeObserver()
        setupCloudKitEventObserver()
        
        if enabled {
            self.lastAppDidBecomeActiveDate = Date()
            Task { @MainActor [weak self] in
                await self?.verifyICloudAccountStatus(force: false)
            }
        }
    }
    
    deinit {
        if let observer = remoteChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let eventObserver = cloudKitEventObserver {
            NotificationCenter.default.removeObserver(eventObserver)
        }
        remoteChangeDebounceTask?.cancel()
        syncIndicatorShowTask?.cancel()
        syncIndicatorHideTask?.cancel()
    }

    func releaseInMemoryCaches() {
        uploadedSessionCapsules.removeAll(keepingCapacity: false)
    }
    
    // MARK: - Container Factories
    
    private static func makeLocalContainer() -> ModelContainer {
        let config = ModelConfiguration(
            "LocalStore",
            schema: appSchema,
            url: localStoreURL,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: appSchema, configurations: [config])
        } catch {
            fatalError("Could not create Local ModelContainer: \(error)")
        }
    }
    
    private static func makeCloudContainer() -> (container: ModelContainer, errorMessage: String?) {
        deleteCloudStoreFilesIfNeeded()
        migrateLegacyDefaultStoreIfNeeded()
        
        let config = ModelConfiguration(
            "CloudStore",
            schema: appSchema,
            url: cloudStoreURL,
            cloudKitDatabase: .private(cloudKitContainerIdentifier)
        )
        do {
            let container = try ModelContainer(for: appSchema, configurations: [config])
            return (container, nil)
        } catch {
            let message = "iCloud Sync could not connect to \(cloudKitContainerIdentifier): \(error.localizedDescription)"
            #if DEBUG
            print("[CloudSyncManager] \(message)")
            #endif
            return (makeLocalContainer(), message)
        }
    }
    
    private static func cleanupStaleCloudStoreFilesOnLaunch() {
        let fm = FileManager.default
        if let stalePaths = UserDefaults.standard.stringArray(forKey: staleCloudStorePathsKey), !stalePaths.isEmpty {
            for basePath in stalePaths {
                for suffix in ["", "-wal", "-shm"] {
                    let fileURL = URL(filePath: basePath + suffix)
                    if fm.fileExists(atPath: fileURL.path(percentEncoded: false)) {
                        try? fm.removeItem(at: fileURL)
                    }
                }
            }
            UserDefaults.standard.removeObject(forKey: staleCloudStorePathsKey)
        }
    }

    private static func deleteCloudStoreFilesIfNeeded() {
        let fm = FileManager.default
        guard UserDefaults.standard.bool(forKey: pendingCloudStoreResetKey) else { return }
        let basePath = cloudStoreURL.path(percentEncoded: false)
        for suffix in ["", "-wal", "-shm"] {
            let fileURL = URL(filePath: basePath + suffix)
            if fm.fileExists(atPath: fileURL.path(percentEncoded: false)) {
                try? fm.removeItem(at: fileURL)
            }
        }
        UserDefaults.standard.set(false, forKey: pendingCloudStoreResetKey)
    }
    
    private static func migrateLegacyDefaultStoreIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: didMigrateLegacyDefaultStoreKey) else { return }
        let fm = FileManager.default
        let targetURL = cloudStoreURL
        guard !fm.fileExists(atPath: targetURL.path(percentEncoded: false)) else {
            UserDefaults.standard.set(true, forKey: didMigrateLegacyDefaultStoreKey)
            return
        }
        
        let legacyURL = URL.applicationSupportDirectory.appending(path: "default.store")
        guard fm.fileExists(atPath: legacyURL.path(percentEncoded: false)) else {
            UserDefaults.standard.set(true, forKey: didMigrateLegacyDefaultStoreKey)
            return
        }
        
        let legacyConfig = ModelConfiguration(schema: appSchema, url: legacyURL, cloudKitDatabase: .none)
        let targetConfig = ModelConfiguration("CloudStore", schema: appSchema, url: targetURL, cloudKitDatabase: .none)
        
        guard let legacyContainer = try? ModelContainer(for: appSchema, configurations: [legacyConfig]),
              let targetContainer = try? ModelContainer(for: appSchema, configurations: [targetConfig]) else {
            return
        }
        
        let legacyContext = legacyContainer.mainContext
        let targetContext = targetContainer.mainContext
        
        let existingTargetItems = (try? targetContext.fetch(FetchDescriptor<WebAppItem>())) ?? []
        guard existingTargetItems.isEmpty else { return }
        
        let legacyGroups = (try? legacyContext.fetch(FetchDescriptor<WebAppGroup>())) ?? []
        let legacyItems = (try? legacyContext.fetch(FetchDescriptor<WebAppItem>())) ?? []
        guard !legacyGroups.isEmpty || !legacyItems.isEmpty else { return }
        
        var groupMap: [String: WebAppGroup] = [:]
        for g in legacyGroups {
            let copiedGroup = WebAppGroup(id: g.id, name: g.name, displayOrder: g.displayOrder)
            copiedGroup.createdAt = g.createdAt
            targetContext.insert(copiedGroup)
            let key = normalizedName(g.name)
            if !key.isEmpty {
                groupMap[key] = copiedGroup
            }
        }
        
        for item in legacyItems {
            let copiedItem = WebAppItem(
                id: item.id,
                name: item.name,
                urlString: item.urlString,
                lastOpenedURLString: item.lastOpenedURLString,
                iconData: item.iconData,
                createdAt: item.createdAt,
                lastVisited: item.lastVisited,
                isUBlockEnabled: item.isUBlockEnabled,
                openLinksInSafariReaderMode: item.openLinksInSafariReaderMode,
                deleteCookiesOnClose: item.deleteCookiesOnClose,
                displayOrder: item.displayOrder,
                isolatedCookiesData: item.isolatedCookiesData
            )
            if let gName = item.group?.name {
                copiedItem.group = groupMap[normalizedName(gName)]
            }
            targetContext.insert(copiedItem)
        }
        try? targetContext.save()
        UserDefaults.standard.set(true, forKey: didMigrateLegacyDefaultStoreKey)
    }
    
    func getLocalContainer() -> ModelContainer {
        if let existing = localContainerInstance {
            return existing
        }
        let created = Self.makeLocalContainer()
        localContainerInstance = created
        return created
    }
    
    func getCloudContainer() -> ModelContainer {
        if let existing = cloudContainerInstance {
            return existing
        }
        let (created, errorMessage) = Self.makeCloudContainer()
        syncStatusError = errorMessage
        if errorMessage == nil {
            cloudContainerInstance = created
        }
        return created
    }
    
    private func resetCloudSessionState(clearError: Bool) {
        uploadedSessionCapsules.removeAll()
        clearConflicts()
        activeCloudKitEventIDs.removeAll()
        isManualSyncInFlight = false
        syncIndicatorShowTask?.cancel()
        syncIndicatorShowTask = nil
        syncIndicatorHideTask?.cancel()
        syncIndicatorHideTask = nil
        isSyncingWithCloud = false
        hasCompletedInitialCloudImport = false
        if clearError {
            syncStatusError = nil
            hasCorruptedCloudRelationshipError = false
        }
    }
    
    // MARK: - Deactivation Flows (iCloud ON -> OFF)
    
    /// Deactivates iCloud sync and copies the current iCloud capsules, groups, and saved lists into local app storage.
    public func deactivateKeepingCurrentDataLocally() {
        let cloudContext = activeContainer.mainContext
        let groupsSnapshot = fetchGroupSnapshots(from: cloudContext)
        let capsulesSnapshot = fetchCapsuleSnapshots(from: cloudContext)
        let entriesSnapshot = fetchSavedURLEntrySnapshots(from: cloudContext)
        
        let localContainer = getLocalContainer()
        let localContext = localContainer.mainContext
        
        clearAllData(in: localContext)
        insertSnapshots(groups: groupsSnapshot, capsules: capsulesSnapshot, savedURLEntries: entriesSnapshot, into: localContext)
        try? localContext.save()
        
        resetCloudSessionState(clearError: true)
        switchToContainer(localContainer, cloudEnabled: false)
    }
    
    /// Deactivates iCloud sync and resets local app storage to an empty state.
    public func deactivateStartingWithEmptyLocalData() {
        let localContainer = getLocalContainer()
        let localContext = localContainer.mainContext
        
        clearAllData(in: localContext)
        try? localContext.save()
        
        resetCloudSessionState(clearError: true)
        switchToContainer(localContainer, cloudEnabled: false)
    }
    
    // MARK: - Activation Flows (iCloud OFF -> ON)
    
    /// Activates iCloud sync, deletes local app data, and switches to the iCloud copy.
    public func activateDeletingLocalDataAndSwitchToCloud() {
        let localContainer = getLocalContainer()
        let localContext = localContainer.mainContext
        clearAllData(in: localContext)
        try? localContext.save()
        
        resetCloudSessionState(clearError: true)
        
        let cloudContainer = getCloudContainer()
        let cloudReady = (syncStatusError == nil)
        switchToContainer(cloudContainer, cloudEnabled: cloudReady)
        
        guard cloudReady else { return }
        
        isManualSyncInFlight = true
        updateIsSyncingFlag(immediate: true)
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isManualSyncInFlight = false
                self.updateIsSyncingFlag()
            }
            await self.verifyICloudAccountStatus(force: true)
            await self.waitForInitialCloudImport(timeoutSeconds: 8.0)
            guard self.isICloudSyncEnabled else { return }
            self.handleRemoteStoreChange()
        }
    }
    
    /// Activates iCloud sync, uploads local app data to iCloud, and queues any same-name capsule clashes for one-at-a-time user resolution.
    public func activateUploadingLocalDataToCloud() {
        let localContainer = getLocalContainer()
        let localContext = localContainer.mainContext
        let localGroups = fetchGroupSnapshots(from: localContext)
        let localCapsules = fetchCapsuleSnapshots(from: localContext)
        let localEntries = fetchSavedURLEntrySnapshots(from: localContext)
        
        hasCompletedInitialCloudImport = false
        syncStatusError = nil
        
        let cloudContainer = getCloudContainer()
        guard syncStatusError == nil else {
            switchToContainer(localContainer, cloudEnabled: false)
            return
        }
        
        switchToContainer(cloudContainer, cloudEnabled: true)
        
        isPerformingInitialMerge = true
        isManualSyncInFlight = true
        updateIsSyncingFlag(immediate: true)
        
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isPerformingInitialMerge = false
                self.isManualSyncInFlight = false
                self.updateIsSyncingFlag()
            }
            await self.verifyICloudAccountStatus(force: true)
            await self.waitForInitialCloudImport(timeoutSeconds: 8.0)
            guard self.isICloudSyncEnabled else { return }
            if !localGroups.isEmpty || !localCapsules.isEmpty || !localEntries.isEmpty {
                self.performLocalToCloudMerge(
                    localGroups: localGroups,
                    localCapsules: localCapsules,
                    localSavedURLEntries: localEntries
                )
            }
            self.handleRemoteStoreChange()
        }
    }
    
    /// Deletes all capsule/group records stored in the CloudKit private database zone and resets the local CloudKit cache.
    public func resetICloudData(keepCurrentDataLocally: Bool) async {
        guard !isResettingICloudData else { return }
        isResettingICloudData = true
        resetStatusMessage = "Resetting iCloud data..."
        syncStatusError = nil
        defer { isResettingICloudData = false }
        
        let sourceContext = activeContainer.mainContext
        let groupsSnapshot = keepCurrentDataLocally ? fetchGroupSnapshots(from: sourceContext) : []
        let capsulesSnapshot = keepCurrentDataLocally ? fetchCapsuleSnapshots(from: sourceContext) : []
        let entriesSnapshot = keepCurrentDataLocally ? fetchSavedURLEntrySnapshots(from: sourceContext) : []
        
        let localContainer = getLocalContainer()
        let localContext = localContainer.mainContext
        clearAllData(in: localContext)
        if keepCurrentDataLocally {
            insertSnapshots(groups: groupsSnapshot, capsules: capsulesSnapshot, savedURLEntries: entriesSnapshot, into: localContext)
        }
        try? localContext.save()
        
        resetCloudSessionState(clearError: false)
        switchToContainer(localContainer, cloudEnabled: false)
        
        cloudContainerInstance = nil
        let oldCloudPath = Self.cloudStoreURL.path(percentEncoded: false)
        var stalePaths = UserDefaults.standard.stringArray(forKey: Self.staleCloudStorePathsKey) ?? []
        if !stalePaths.contains(oldCloudPath) {
            stalePaths.append(oldCloudPath)
            UserDefaults.standard.set(stalePaths, forKey: Self.staleCloudStorePathsKey)
        }
        let nextGeneration = UserDefaults.standard.integer(forKey: Self.cloudStoreGenerationKey) + 1
        UserDefaults.standard.set(nextGeneration, forKey: Self.cloudStoreGenerationKey)
        UserDefaults.standard.set(false, forKey: Self.pendingCloudStoreResetKey)
        UserDefaults.standard.set(true, forKey: Self.didMigrateLegacyDefaultStoreKey)
        
        do {
            let database = CKContainer(identifier: Self.cloudKitContainerIdentifier).privateCloudDatabase
            let zones = try await database.allRecordZones()
            var zoneIDsToDelete = zones
                .map(\.zoneID)
                .filter { $0.zoneName != CKRecordZone.ID.defaultZoneName }
            let coreDataZoneID = CKRecordZone.ID(zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)
            if !zoneIDsToDelete.contains(where: { $0.zoneName == coreDataZoneID.zoneName }) {
                zoneIDsToDelete.append(coreDataZoneID)
            }
            
            for zoneID in zoneIDsToDelete {
                do {
                    try await database.deleteRecordZone(withID: zoneID)
                } catch let ckError as CKError where ckError.code == .zoneNotFound || ckError.code == .userDeletedZone {
                    continue
                }
            }
            
            resetStatusMessage = keepCurrentDataLocally
                ? "iCloud data has been reset. Your capsules are stored locally on this device."
                : "iCloud and local data have been completely reset."
        } catch let ckError as CKError where ckError.code == .zoneNotFound || ckError.code == .userDeletedZone {
            resetStatusMessage = keepCurrentDataLocally
                ? "iCloud data has been reset. Your capsules are stored locally on this device."
                : "iCloud and local data have been completely reset."
        } catch {
            syncStatusError = "Could not delete remote iCloud data: \(error.localizedDescription)"
            resetStatusMessage = "Local CloudKit cache was reset, but remote iCloud cleanup failed: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Lifecycle & Manual Retry
    
    /// Called when the app becomes active to pick up any CloudKit changes imported while backgrounded.
    public func handleAppDidBecomeActive() {
        guard isICloudSyncEnabled else { return }
        let now = Date()
        if let lastActive = lastAppDidBecomeActiveDate,
           now.timeIntervalSince(lastActive) < appActiveRefreshCooldown {
            return
        }
        lastAppDidBecomeActiveDate = now
        Task { @MainActor [weak self] in
            await self?.verifyICloudAccountStatus(force: false)
            self?.scheduleRemoteChangeHandling()
        }
    }
    
    /// Scans CoreData+CloudKit `CKRecord`s from the private zone and returns updates that clear
    /// invalid `CD_group` references or delete type-mismatched records causing error `134421`.
    public nonisolated static func findCorruptedCloudKitRecordRepairs(
        records: [CKRecord]
    ) -> (recordsToSave: [CKRecord], recordIDsToDelete: [CKRecord.ID]) {
        var validGroupRecordNames = Set<String>()
        for record in records where record.recordType == "CD_WebAppGroup" {
            let entityName = (record["CD_entityName"] as? String) ?? "WebAppGroup"
            if entityName == "WebAppGroup" {
                validGroupRecordNames.insert(record.recordID.recordName)
            }
        }

        var recordsToSave: [CKRecord] = []
        var recordIDsToDelete: [CKRecord.ID] = []

        for record in records {
            if let entityName = record["CD_entityName"] as? String,
               record.recordType.hasPrefix("CD_"),
               record.recordType != "CD_MR",
               record.recordType != "CD_\(entityName)" {
                recordIDsToDelete.append(record.recordID)
                continue
            }

            if record.recordType == "CD_WebAppItem" {
                let groupRecordName: String? = (record["CD_group"] as? String)
                    ?? (record["CD_group"] as? CKRecord.Reference)?.recordID.recordName
                if let groupRecordName,
                   !groupRecordName.isEmpty,
                   !validGroupRecordNames.contains(groupRecordName) {
                    record["CD_group"] = nil
                    recordsToSave.append(record)
                }
            } else if record.recordType == "CD_MR" {
                let relatedEntity = record["CD_relatedEntityName"] as? String
                let relationshipName = record["CD_relationshipName"] as? String
                let relatedRecordName = record["CD_relatedRecordName"] as? String
                if (relatedEntity == "WebAppGroup" || relationshipName == "group"),
                   let relatedRecordName,
                   !relatedRecordName.isEmpty,
                   !validGroupRecordNames.contains(relatedRecordName) {
                    recordIDsToDelete.append(record.recordID)
                }
            }
        }

        return (recordsToSave, recordIDsToDelete)
    }

    /// Scans `com.apple.coredata.cloudkit.zone` for corrupted `CD_group` references (`134421`), repairs
    /// them non-destructively in CloudKit, and rotates to a clean local mirror store generation.
    public func repairCorruptedCloudKitRelationships() async {
        guard !isRepairingICloudData, !isResettingICloudData else { return }
        isRepairingICloudData = true
        resetStatusMessage = "Scanning iCloud zone for corrupted group links..."
        syncStatusError = nil
        defer { isRepairingICloudData = false }

        let database = CKContainer(identifier: Self.cloudKitContainerIdentifier).privateCloudDatabase
        let zoneID = CKRecordZone.ID(zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)

        var recordsByID: [CKRecord.ID: CKRecord] = [:]
        do {
            var token: CKServerChangeToken? = nil
            var moreComing = true
            while moreComing {
                let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
                for result in changes.modificationResultsByID.values {
                    if case .success(let modification) = result {
                        recordsByID[modification.record.recordID] = modification.record
                    }
                }
                for deletion in changes.deletions {
                    recordsByID.removeValue(forKey: deletion.recordID)
                }
                token = changes.changeToken
                moreComing = changes.moreComing
            }

            let (recordsToSave, recordIDsToDelete) = Self.findCorruptedCloudKitRecordRepairs(
                records: Array(recordsByID.values)
            )
            let repairedCount = recordsToSave.count + recordIDsToDelete.count

            var saveOffset = 0
            var deleteOffset = 0
            let maxBatchSize = 200
            while saveOffset < recordsToSave.count || deleteOffset < recordIDsToDelete.count {
                let remainingBudget = maxBatchSize
                let saveEnd = min(recordsToSave.count, saveOffset + remainingBudget)
                let batchSave = Array(recordsToSave[saveOffset..<saveEnd])
                saveOffset = saveEnd

                let deleteBudget = max(0, maxBatchSize - batchSave.count)
                let deleteEnd = min(recordIDsToDelete.count, deleteOffset + deleteBudget)
                let batchDelete = Array(recordIDsToDelete[deleteOffset..<deleteEnd])
                deleteOffset = deleteEnd

                _ = try await database.modifyRecords(
                    saving: batchSave,
                    deleting: batchDelete,
                    savePolicy: .changedKeys
                )
            }

            if isICloudSyncEnabled {
                let currentContext = activeContainer.mainContext
                let localGroups = fetchGroupSnapshots(from: currentContext)
                let localCapsules = fetchCapsuleSnapshots(from: currentContext)
                let localEntries = fetchSavedURLEntrySnapshots(from: currentContext)

                let oldPath = Self.cloudStoreURL.path(percentEncoded: false)
                var stalePaths = UserDefaults.standard.stringArray(forKey: Self.staleCloudStorePathsKey) ?? []
                if !stalePaths.contains(oldPath) {
                    stalePaths.append(oldPath)
                    UserDefaults.standard.set(stalePaths, forKey: Self.staleCloudStorePathsKey)
                }
                let nextGeneration = UserDefaults.standard.integer(forKey: Self.cloudStoreGenerationKey) + 1
                UserDefaults.standard.set(nextGeneration, forKey: Self.cloudStoreGenerationKey)

                cloudContainerInstance = nil
                resetCloudSessionState(clearError: true)

                let (freshContainer, errorMessage) = Self.makeCloudContainer()
                guard errorMessage == nil else {
                    syncStatusError = errorMessage
                    switchToContainer(freshContainer, cloudEnabled: false)
                    return
                }

                cloudContainerInstance = freshContainer
                switchToContainer(freshContainer, cloudEnabled: true)

                isPerformingInitialMerge = true
                isManualSyncInFlight = true
                updateIsSyncingFlag(immediate: true)
                defer {
                    isPerformingInitialMerge = false
                    isManualSyncInFlight = false
                    updateIsSyncingFlag()
                }

                await verifyICloudAccountStatus(force: true)
                await waitForInitialCloudImport(timeoutSeconds: 8.0)
                if isICloudSyncEnabled {
                    if !localGroups.isEmpty || !localCapsules.isEmpty || !localEntries.isEmpty {
                        performLocalToCloudMerge(
                            localGroups: localGroups,
                            localCapsules: localCapsules,
                            localSavedURLEntries: localEntries
                        )
                    }
                    handleRemoteStoreChange()
                }
            } else {
                hasCorruptedCloudRelationshipError = false
            }

            if repairedCount > 0 {
                resetStatusMessage = "Repaired \(repairedCount) corrupted iCloud record(s) and refreshed local mirror."
            } else {
                resetStatusMessage = "No corrupted remote group links found; refreshed local iCloud mirror. If error 134421 persists, use Reset iCloud Data (Keep Capsules Locally)."
            }
        } catch let ckError as CKError where ckError.code == .zoneNotFound || ckError.code == .userDeletedZone {
            hasCorruptedCloudRelationshipError = false
            resetStatusMessage = "CloudKit zone was not present; no corrupted records found."
        } catch {
            syncStatusError = "Could not repair iCloud sync: \(error.localizedDescription)"
            resetStatusMessage = "iCloud repair failed: \(error.localizedDescription)"
        }
    }

    /// Re-verifies iCloud account status, flushes any unsaved local edits, and refreshes from the CloudKit store.
    public func retrySync() {
        guard isICloudSyncEnabled else { return }
        syncStatusError = nil
        isManualSyncInFlight = true
        updateIsSyncingFlag(immediate: true)
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isManualSyncInFlight = false
                self.updateIsSyncingFlag()
            }
            await self.verifyICloudAccountStatus(force: true)
            let context = self.activeContainer.mainContext
            if context.hasChanges {
                try? context.save()
            }
            self.handleRemoteStoreChange()
        }
    }
    
    func retainRetiredContainer(_ oldContainer: ModelContainer, replacingWith newContainer: ModelContainer) {
        guard oldContainer !== newContainer else { return }
        if !retiredContainers.contains(where: { $0 === oldContainer }) {
            retiredContainers.append(oldContainer)
        }
    }

    func switchToContainer(_ container: ModelContainer, cloudEnabled: Bool) {
        _ = deduplicateStore(in: container.mainContext)
        lastKnownStoreSignature = Self.computeStoreSignature(in: container.mainContext)
        IsolatedCookieManager.shared.invalidateRestoreCache()
        UserDefaults.standard.set(cloudEnabled, forKey: Self.storageKey)
        isICloudSyncEnabled = cloudEnabled
        retainRetiredContainer(activeContainer, replacingWith: container)
        activeContainer = container
        containerRefreshID = UUID()
    }
}
