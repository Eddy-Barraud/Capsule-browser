//
//  WebKitMemoryManager.swift
//  isowebapps
//
//  Description:
//  Tracks active `WKWebView` instances, open capsule reference counts,
//  WebKit teardown (`_close`, delegate clearing, script removal),
//  and idle memory/cache purging.
//

import Foundation
import WebKit
import SwiftData

@MainActor
final class WebKitMemoryManager {
    private final class WeakWebAppItemBox {
        weak var item: WebAppItem?
        init(_ item: WebAppItem) {
            self.item = item
        }
    }
    
    static let shared = WebKitMemoryManager()
    
    private var activeWebViews = NSHashTable<WKWebView>.weakObjects()
    private var tornDownWebViews = NSHashTable<WKWebView>.weakObjects()
    private var activeDataStores = NSHashTable<WKWebsiteDataStore>.weakObjects()
    private var activeProcessPools = NSHashTable<AnyObject>.weakObjects()
    private var pendingPurgePersistentStores: [ObjectIdentifier: WKWebsiteDataStore] = [:]
    private var pendingPurgeProcessPools: [ObjectIdentifier: NSObject] = [:]
    private var activeCoordinators = NSHashTable<WebViewCoordinator>.weakObjects()
    private var activeStackControllers = NSHashTable<CapsuleWebViewStackController>.weakObjects()
    private var openCapsuleCounts: [UUID: Int] = [:]
    private var openCapsuleItems: [UUID: WeakWebAppItemBox] = [:]
    
    private init() {}
    
    var liveWebViewCount: Int {
        activeWebViews.allObjects.count
    }
    
    var hasOpenDeleteOnCloseCapsules: Bool {
        openCapsuleItems.values.contains { box in
            guard let item = box.item, item.modelContext != nil else { return false }
            return item.deleteCookiesOnClose
        }
    }
    
    func registerOpenCapsule(appItem: WebAppItem) {
        let appId = appItem.id
        openCapsuleCounts[appId, default: 0] += 1
        openCapsuleItems[appId] = WeakWebAppItemBox(appItem)
    }
    
    @discardableResult
    func unregisterOpenCapsule(appId: UUID) -> Int {
        guard let current = openCapsuleCounts[appId] else { return 0 }
        let next = current - 1
        if next <= 0 {
            openCapsuleCounts.removeValue(forKey: appId)
            openCapsuleItems.removeValue(forKey: appId)
            return 0
        }
        openCapsuleCounts[appId] = next
        return next
    }
    
    func register(coordinator: WebViewCoordinator) {
        activeCoordinators.add(coordinator)
    }

    func register(stackController: CapsuleWebViewStackController) {
        activeStackControllers.add(stackController)
    }

    func pruneFinishedDeferredDownloads() {
        for controller in activeStackControllers.allObjects {
            controller.pruneFinishedDeferredDownloads()
        }
    }
    
    func prepareForApplicationTermination(modelContainer: ModelContainer) async {
        let itemsToClear: [WebAppItem] = openCapsuleItems.values.compactMap { box in
            guard let item = box.item, item.modelContext != nil, item.deleteCookiesOnClose else {
                return nil
            }
            return item
        }
        
        for coordinator in activeCoordinators.allObjects {
            if coordinator.appItem.deleteCookiesOnClose {
                coordinator.cleanupWithoutFlushing()
            } else {
                coordinator.cleanup()
            }
        }
        activeCoordinators.removeAllObjects()
        
        for webView in activeWebViews.allObjects {
            teardownWebView(webView, purgeMemoryCache: false)
        }
        activeWebViews.removeAllObjects()
        
        await IsolatedCookieManager.shared.flushAllPendingSaves()
        
        for item in itemsToClear {
            await IsolatedCookieManager.shared.clearData(for: item, context: modelContainer.mainContext)
        }
        openCapsuleCounts.removeAll()
        openCapsuleItems.removeAll()
    }
    
    func register(webView: WKWebView) {
        activeWebViews.add(webView)
        activeDataStores.add(webView.configuration.websiteDataStore)
        if let pool = (webView.configuration as NSObject).value(forKey: "processPool") {
            activeProcessPools.add(pool as AnyObject)
        }
    }
    
    func isTornDown(_ webView: WKWebView) -> Bool {
        tornDownWebViews.contains(webView)
    }
    
    func teardownWebView(_ webView: WKWebView, purgeMemoryCache: Bool = true) {
        guard !tornDownWebViews.contains(webView) else { return }
        tornDownWebViews.add(webView)
        activeWebViews.remove(webView)
        
        webView.stopLoading()
        webView.pauseAllMediaPlayback(completionHandler: nil)
        webView.closeAllMediaPresentations(completionHandler: nil)
        
        #if os(macOS)
        webView.setAllMediaPlaybackSuspended(true)
        if let isolatedWV = webView as? IsolatedWKWebView {
            isolatedWV.cleanup()
        }
        if let window = webView.window,
           let responderView = window.firstResponder as? NSView,
           responderView === webView || responderView.isDescendant(of: webView) {
            window.makeFirstResponder(nil)
        }
        #endif
        
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        
        let controller = webView.configuration.userContentController
        controller.removeAllContentRuleLists()
        controller.removeAllUserScripts()
        controller.removeAllScriptMessageHandlers()
        
        let dataStore = webView.configuration.websiteDataStore
        activeDataStores.add(dataStore)
        if dataStore.isPersistent {
            pendingPurgePersistentStores[ObjectIdentifier(dataStore)] = dataStore
        }
        if let pool = (webView.configuration as NSObject).value(forKey: "processPool") as? NSObject {
            activeProcessPools.add(pool)
            pendingPurgeProcessPools[ObjectIdentifier(pool)] = pool
        }
        webView.removeFromSuperview()
        
        #if os(macOS)
        let closeSelector = NSSelectorFromString("_close")
        if webView.responds(to: closeSelector) {
            webView.perform(closeSelector)
        }
        #endif
        
        if purgeMemoryCache {
            let dataStoreID = ObjectIdentifier(dataStore)
            let hasOtherLiveWebViewSharingStore = activeWebViews.allObjects.contains {
                ObjectIdentifier($0.configuration.websiteDataStore) == dataStoreID
            }
            #if os(macOS)
            let shouldPurgeStore = !hasOtherLiveWebViewSharingStore && networkProcessExists(on: dataStore)
            #else
            let shouldPurgeStore = !hasOtherLiveWebViewSharingStore
            #endif
            if shouldPurgeStore {
                dataStore.removeData(ofTypes: [WKWebsiteDataTypeMemoryCache], modifiedSince: .distantPast) {}
            }
        }
    }
    
    func purgeIdleResources(teardownAllWebViews: Bool) async {
        await IsolatedCookieManager.shared.flushAllPendingSaves()
        
        if teardownAllWebViews {
            for controller in activeStackControllers.allObjects {
                controller.teardownAll()
            }
            activeStackControllers.removeAllObjects()
            for webView in activeWebViews.allObjects {
                teardownWebView(webView, purgeMemoryCache: false)
            }
            activeWebViews.removeAllObjects()
            activeCoordinators.removeAllObjects()
        } else {
            for controller in activeStackControllers.allObjects {
                controller.evictParkedEntriesPreservingURLs()
                controller.pruneFinishedDeferredDownloads()
            }
        }
        
        var protectedStores = Set<ObjectIdentifier>()
        if !teardownAllWebViews {
            for wv in activeWebViews.allObjects {
                var isStreaming = YouTubeFreeSupport.isYouTubeURL(wv.url)
                #if os(macOS)
                if (wv as? IsolatedWKWebView)?.hasActiveAudioPlayback == true { isStreaming = true }
                #endif
                if isStreaming {
                    protectedStores.insert(ObjectIdentifier(wv.configuration.websiteDataStore))
                }
            }
        }
        var seenStores = Set<ObjectIdentifier>()
        var storesToPurge: [WKWebsiteDataStore] = []
        for store in activeDataStores.allObjects {
            let id = ObjectIdentifier(store)
            if seenStores.insert(id).inserted {
                storesToPurge.append(store)
            }
        }
        for store in pendingPurgePersistentStores.values {
            let id = ObjectIdentifier(store)
            if seenStores.insert(id).inserted {
                storesToPurge.append(store)
            }
        }
        
        for store in storesToPurge where !protectedStores.contains(ObjectIdentifier(store)) {
            #if os(macOS)
            guard networkProcessExists(on: store) else { continue }
            #endif
            await store.removeData(ofTypes: [WKWebsiteDataTypeMemoryCache], modifiedSince: .distantPast)
        }

        if !teardownAllWebViews {
            let liveStoreIDs = Set(activeWebViews.allObjects.map { ObjectIdentifier($0.configuration.websiteDataStore) })
            pendingPurgePersistentStores = pendingPurgePersistentStores.filter { id, _ in
                protectedStores.contains(id) || liveStoreIDs.contains(id)
            }
        }

        #if os(macOS)
        var seenPools = Set<ObjectIdentifier>()
        var poolsToPurge: [NSObject] = []
        for poolObj in activeProcessPools.allObjects {
            guard let pool = poolObj as? NSObject else { continue }
            if seenPools.insert(ObjectIdentifier(pool)).inserted {
                poolsToPurge.append(pool)
            }
        }
        for pool in pendingPurgeProcessPools.values {
            if seenPools.insert(ObjectIdentifier(pool)).inserted {
                poolsToPurge.append(pool)
            }
        }
        for pool in poolsToPurge {
            invokeVoidSelector("_clearWebProcessCache", on: pool)
        }
        if !teardownAllWebViews {
            let livePoolIDs = Set(activeWebViews.allObjects.compactMap {
                (($0.configuration as NSObject).value(forKey: "processPool") as? NSObject).map(ObjectIdentifier.init)
            })
            pendingPurgeProcessPools = pendingPurgeProcessPools.filter { id, _ in
                livePoolIDs.contains(id)
            }
        }
        #endif

        if teardownAllWebViews && activeWebViews.allObjects.isEmpty {
            #if os(macOS)
            terminateIdleWebKitSubprocesses(stores: storesToPurge, pools: poolsToPurge)
            #endif
            activeDataStores.removeAllObjects()
            activeProcessPools.removeAllObjects()
            pendingPurgePersistentStores.removeAll(keepingCapacity: false)
            pendingPurgeProcessPools.removeAll(keepingCapacity: false)
        }
        
        UBlockOriginExtensionManager.shared.releaseInMemoryCaches()
        if teardownAllWebViews || activeWebViews.allObjects.isEmpty {
            YouTubeContentBlocker.shared.releaseInMemoryCache()
        }
        URLCache.shared.removeAllCachedResponses()
        IsolatedCookieManager.shared.releaseInMemoryCaches()
        BrowsingListsManager.shared.releaseInMemoryCaches()
        CloudSyncManager.shared.releaseInMemoryCaches()
        if teardownAllWebViews && !CapsuleDownloadManager.shared.hasActiveDownloads {
            CapsuleDownloadManager.shared.clearFinishedDownloads()
        }
        IconImageCache.clear()
        #if os(macOS)
        ReaderImageCache.shared.clear()
        #endif
        
        #if DEBUG
        print("[Memory] Purged idle WebKit caches (teardownAllWebViews: \(teardownAllWebViews), stores: \(storesToPurge.count), remainingLiveWebViews: \(liveWebViewCount))")
        #endif
    }

    #if os(macOS)
    private func invokeVoidSelector(_ selectorName: String, on target: NSObject) {
        let selector = NSSelectorFromString(selectorName)
        guard target.responds(to: selector),
              let imp = target.method(for: selector) else {
            return
        }
        let fn = unsafeBitCast(imp, to: (@convention(c) (AnyObject, Selector) -> Void).self)
        fn(target, selector)
    }

    private func networkProcessExists(on store: WKWebsiteDataStore) -> Bool {
        let selector = NSSelectorFromString("_networkProcessExists")
        guard store.responds(to: selector),
              let imp = (store as NSObject).method(for: selector) else {
            return false
        }
        let fn = unsafeBitCast(imp, to: (@convention(c) (AnyObject, Selector) -> ObjCBool).self)
        return fn(store, selector).boolValue
    }

    private func terminateIdleWebKitSubprocesses(stores: [WKWebsiteDataStore], pools: [NSObject]) {
        for pool in pools {
            invokeVoidSelector("_clearWebProcessCache", on: pool)
            invokeVoidSelector("_terminateAllWebContentProcesses", on: pool)
            invokeVoidSelector("_terminateServiceWorkers", on: pool)
        }
        guard !IsolatedCookieManager.shared.hasPendingOperations else { return }
        for store in stores where networkProcessExists(on: store) {
            invokeVoidSelector("_terminateNetworkProcess", on: store)
        }
    }
    #endif
}
