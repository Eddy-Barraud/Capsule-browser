//
//  CapsuleWebViewHostView.swift
//  isowebapps
//
//  Description:
//  Hosts a stack of live `WKWebView` instances per capsule so cross-document navigations
//  from dynamic feeds (YouTube, LinkedIn, Reddit) park the previous live page instead of
//  evicting it via WebKit's BFCache, restoring exact DOM/scroll/JS state on back navigation.
//

import Foundation
import WebKit
import SwiftData
#if os(macOS)
import AppKit
#else
import UIKit
#endif

#if os(macOS)
final class CapsuleWebViewHostView: NSView {
    let stackController: CapsuleWebViewStackController

    init(stackController: CapsuleWebViewStackController) {
        self.stackController = stackController
        super.init(frame: .zero)
        self.autoresizingMask = [.width, .height]
        stackController.hostView = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        for subview in subviews where subview.frame != bounds {
            subview.frame = bounds
        }
    }
}
#else
final class CapsuleWebViewHostView: UIView {
    let stackController: CapsuleWebViewStackController

    init(stackController: CapsuleWebViewStackController) {
        self.stackController = stackController
        super.init(frame: .zero)
        self.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        stackController.hostView = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for subview in subviews where subview.frame != bounds {
            subview.frame = bounds
        }
    }
}
#endif

@MainActor
final class CapsuleWebViewStackController {
    struct Entry {
        let webView: WKWebView
        let coordinator: WebViewCoordinator
        let token: UUID
    }

    let appItem: WebAppItem
    let navigationState: WebViewNavigationState
    let modelContext: ModelContext
    let capsuleUserAgent: String
    let sharedDataStore: WKWebsiteDataStore
    let maxBackCacheDepth: Int
    let maxForwardCacheDepth: Int = NavigationBackCachePolicy.maxForwardCacheDepth

    #if os(macOS)
    weak var lifecycleController: CapsuleLifecycleController?
    var onSearchInNewEphemeralCapsule: ((URL) -> Void)?
    #endif
    var onOpenNewWindowOrTab: ((URL) -> Void)?

    weak var hostView: CapsuleWebViewHostView?
    private(set) var activeEntry: Entry?
    private(set) var backStack: [Entry] = []
    private(set) var forwardStack: [Entry] = []
    private(set) var evictedBackURLs: [URL] = []
    private var deferredDownloadEntries: [Entry] = []
    private var isTornDown: Bool = false

    var activeWebView: WKWebView? { activeEntry?.webView }
    var hasBackEntries: Bool { !backStack.isEmpty || !evictedBackURLs.isEmpty }
    var hasForwardEntries: Bool { !forwardStack.isEmpty }
    var totalLiveWebViewCount: Int {
        (activeEntry == nil ? 0 : 1) + backStack.count + forwardStack.count + deferredDownloadEntries.count
    }

    init(
        appItem: WebAppItem,
        navigationState: WebViewNavigationState,
        modelContext: ModelContext,
        capsuleUserAgent: String,
        sharedDataStore: WKWebsiteDataStore,
        maxBackCacheDepth: Int = NavigationBackCachePolicy.defaultMaxBackCacheDepth
    ) {
        self.appItem = appItem
        self.navigationState = navigationState
        self.modelContext = modelContext
        self.capsuleUserAgent = capsuleUserAgent
        self.sharedDataStore = sharedDataStore
        self.maxBackCacheDepth = max(0, maxBackCacheDepth)
    }

    func installInitialEntry(webView: WKWebView, coordinator: WebViewCoordinator, token: UUID) {
        guard !isTornDown else { return }
        coordinator.stackController = self
        coordinator.isActiveInStack = true
        coordinator.webViewToken = token

        attachToHost(webView)
        let entry = Entry(webView: webView, coordinator: coordinator, token: token)
        activeEntry = entry
        navigationState.activeWebViewToken = token

        bindNavigationStateCallbacks()
        WebKitMemoryManager.shared.register(stackController: self)
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isTornDown else { return }
                self.syncNavigationFlags()
            }
        }
    }

    func updateDynamicCallbacks(
        onOpenNewWindowOrTab: ((URL) -> Void)?,
        onSearchInNewEphemeralCapsule: ((URL) -> Void)? = nil
    ) {
        self.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        #if os(macOS)
        self.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
        #endif
        let allEntries = ([activeEntry].compactMap { $0 }) + backStack + forwardStack
        for entry in allEntries {
            entry.coordinator.onOpenNewWindowOrTab = onOpenNewWindowOrTab
            #if os(macOS)
            if let isolatedWV = entry.webView as? IsolatedWKWebView {
                isolatedWV.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
            }
            #endif
        }
    }

    func pushNavigation(request: URLRequest) {
        guard !isTornDown, let targetURL = request.url else { return }
        clearForwardStack()

        if let current = activeEntry {
            park(current)
            appendToBackStack(current)
        }

        let (entry, needsUBlockLoad, needsYouTubeLoad) = createChildEntry(for: targetURL)
        activeEntry = entry
        activate(entry, makeFirstResponder: true, persistRestoredURL: false)
        load(request: request, in: entry, needsUBlockLoad: needsUBlockLoad, needsYouTubeLoad: needsYouTubeLoad)
    }

    func goBack() {
        guard !isTornDown else { return }
        if let active = activeEntry, active.webView.canGoBack {
            active.webView.goBack()
            return
        }

        if let previous = backStack.popLast() {
            if let current = activeEntry {
                park(current)
                appendToForwardStack(current)
            }
            activeEntry = previous
            activate(previous, makeFirstResponder: true, persistRestoredURL: true)
            return
        }

        if let fallbackURL = evictedBackURLs.popLast() {
            if let current = activeEntry {
                park(current)
                appendToForwardStack(current)
            }
            let (entry, needsUBlockLoad, needsYouTubeLoad) = createChildEntry(for: fallbackURL)
            activeEntry = entry
            activate(entry, makeFirstResponder: true, persistRestoredURL: false)
            load(
                request: URLRequest(url: fallbackURL),
                in: entry,
                needsUBlockLoad: needsUBlockLoad,
                needsYouTubeLoad: needsYouTubeLoad
            )
        }
    }

    func goForward() {
        guard !isTornDown else { return }
        if let active = activeEntry, active.webView.canGoForward {
            active.webView.goForward()
            return
        }

        if let next = forwardStack.popLast() {
            if let current = activeEntry {
                park(current)
                appendToBackStack(current)
            }
            activeEntry = next
            activate(next, makeFirstResponder: true, persistRestoredURL: true)
        }
    }

    func loadURL(_ url: URL) {
        guard !isTornDown else { return }
        navigationState.avkitHLSURL = nil
        if let current = activeEntry,
           NavigationBackCachePolicy.shouldStackProgrammaticLoad(
               hasCommittedCurrentPage: current.coordinator.hasCommittedAnyPage,
               currentURL: current.webView.url,
               targetURL: url
           ) {
            pushNavigation(request: URLRequest(url: url))
            return
        }

        clearForwardStack()
        guard let current = activeEntry else { return }
        IsolatedWebViewRepresentable.updateUserAgent(
            for: current.webView,
            targetURL: url,
            capsuleUserAgent: capsuleUserAgent
        )
        let request = URLRequest(url: url)
        let ready = current.coordinator.ensureProtection(for: url, webView: current.webView) { [weak wv = current.webView] in
            wv?.load(request)
        }
        if ready {
            current.webView.load(request)
        }
    }

    func clearForwardStack() {
        guard !forwardStack.isEmpty else { return }
        let entries = forwardStack
        forwardStack.removeAll()
        for entry in entries {
            teardownChildEntry(entry, purgeMemoryCache: false)
        }
        syncNavigationFlags()
    }

    func restorePreviousIfUncommitted(for webView: WKWebView, keepAliveForDownload: Bool) {
        guard !isTornDown,
              let current = activeEntry,
              current.webView === webView,
              !current.coordinator.hasCommittedAnyPage,
              let previous = backStack.popLast() else {
            return
        }

        if keepAliveForDownload {
            current.coordinator.isActiveInStack = false
            current.webView.isHidden = true
            #if os(iOS)
            current.webView.isUserInteractionEnabled = false
            #endif
            deferredDownloadEntries.append(current)
        } else {
            teardownChildEntry(current, purgeMemoryCache: false)
        }

        activeEntry = previous
        activate(previous, makeFirstResponder: true, persistRestoredURL: false)
    }

    func evictParkedEntriesPreservingURLs() {
        guard !isTornDown else { return }
        for entry in backStack {
            if let url = entry.webView.url, NavigationBackCachePolicy.isWebURL(url) {
                appendEvictedBackURL(url)
            }
            teardownChildEntry(entry, purgeMemoryCache: false)
        }
        backStack.removeAll()

        for entry in forwardStack {
            teardownChildEntry(entry, purgeMemoryCache: false)
        }
        forwardStack.removeAll()

        syncNavigationFlags()
    }

    func pruneFinishedDeferredDownloads() {
        guard !isTornDown, !deferredDownloadEntries.isEmpty else { return }
        var remaining: [Entry] = []
        for entry in deferredDownloadEntries {
            if CapsuleDownloadManager.shared.hasActiveDownload(for: entry.webView) {
                remaining.append(entry)
            } else {
                teardownChildEntry(entry, purgeMemoryCache: false)
            }
        }
        deferredDownloadEntries = remaining
    }

    func applyUBlockToggle(isEnabled: Bool) {
        guard !isTornDown else { return }
        activeEntry?.coordinator.applyContentProtection(isEnabled: isEnabled, targetURL: nil, reload: true)
        for entry in backStack + forwardStack {
            entry.coordinator.applyContentProtection(isEnabled: isEnabled, targetURL: entry.webView.url, reload: false)
        }
    }

    func teardownAll() {
        guard !isTornDown else { return }
        isTornDown = true

        let parked = backStack + forwardStack + deferredDownloadEntries
        backStack.removeAll()
        forwardStack.removeAll()
        deferredDownloadEntries.removeAll()
        evictedBackURLs.removeAll()

        for entry in parked {
            teardownChildEntry(entry, purgeMemoryCache: false)
        }

        if let active = activeEntry {
            activeEntry = nil
            navigationState.clearWebViewCallbacks(matching: active.token)
            active.coordinator.cleanup()
            WebKitMemoryManager.shared.teardownWebView(active.webView, purgeMemoryCache: true)
        }
    }

    // MARK: - Private Stack Helpers

    private func appendToBackStack(_ entry: Entry) {
        backStack.append(entry)
        while backStack.count > maxBackCacheDepth {
            let oldest = backStack.removeFirst()
            if let url = oldest.webView.url, NavigationBackCachePolicy.isWebURL(url) {
                appendEvictedBackURL(url)
            }
            teardownChildEntry(oldest, purgeMemoryCache: false)
        }
    }

    private func appendToForwardStack(_ entry: Entry) {
        forwardStack.append(entry)
        while forwardStack.count > maxForwardCacheDepth {
            let oldest = forwardStack.removeFirst()
            teardownChildEntry(oldest, purgeMemoryCache: false)
        }
    }

    private func appendEvictedBackURL(_ url: URL) {
        evictedBackURLs.append(url)
        if evictedBackURLs.count > NavigationBackCachePolicy.maxEvictedBackURLs {
            evictedBackURLs.removeFirst(evictedBackURLs.count - NavigationBackCachePolicy.maxEvictedBackURLs)
        }
    }

    private func teardownChildEntry(_ entry: Entry, purgeMemoryCache: Bool) {
        entry.coordinator.cleanupWithoutFlushing()
        WebKitMemoryManager.shared.teardownWebView(entry.webView, purgeMemoryCache: purgeMemoryCache)
    }

    private func createChildEntry(for targetURL: URL?) -> (entry: Entry, needsUBlockLoad: Bool, needsYouTubeLoad: Bool) {
        let initialProtectionMode = YouTubeFreeSupport.desiredProtectionMode(
            isCapsuleProtectionEnabled: navigationState.isUBlockEnabled,
            targetURL: targetURL,
            fallbackURLString: appItem.urlString
        )
        let coordinator = WebViewCoordinator(
            appItem: appItem,
            navigationState: navigationState,
            modelContext: modelContext,
            capsuleUserAgent: capsuleUserAgent
        )
        coordinator.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        coordinator.stackController = self
        coordinator.isActiveInStack = true
        let token = UUID()
        coordinator.webViewToken = token

        #if os(macOS)
        let searchHandler = onSearchInNewEphemeralCapsule
        #else
        let searchHandler: ((URL) -> Void)? = nil
        #endif

        let created = IsolatedWebViewRepresentable.makeConfiguredWebView(
            appItem: appItem,
            dataStore: sharedDataStore,
            coordinator: coordinator,
            capsuleUserAgent: capsuleUserAgent,
            initialProtectionMode: initialProtectionMode,
            initialTargetURL: targetURL,
            onSearchInNewEphemeralCapsule: searchHandler,
            onSwipeBack: { [weak self] in self?.goBack() },
            onSwipeForward: { [weak self] in self?.goForward() }
        )

        coordinator.setup(webView: created.webView)
        attachToHost(created.webView)
        let entry = Entry(webView: created.webView, coordinator: coordinator, token: token)
        return (entry, created.needsUBlockLoad, created.needsYouTubeLoad)
    }

    private func load(request: URLRequest, in entry: Entry, needsUBlockLoad: Bool, needsYouTubeLoad: Bool) {
        guard needsUBlockLoad || needsYouTubeLoad else {
            entry.webView.load(request)
            return
        }
        let targetMode = entry.coordinator.activeProtectionMode
        Task { @MainActor [weak webView = entry.webView, weak coordinator = entry.coordinator] in
            if needsUBlockLoad {
                await UBlockOriginExtensionManager.shared.prepare()
                guard let webView, let coordinator, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                if coordinator.navigationState.isUBlockEnabled {
                    coordinator.applyProtectionMode(.uBlock, to: webView)
                } else {
                    coordinator.applyProtectionMode(.none, to: webView)
                }
            } else if needsYouTubeLoad {
                await YouTubeContentBlocker.shared.prepare()
                guard let webView, let coordinator, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                coordinator.applyProtectionMode(targetMode, to: webView)
            }
            guard let webView, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
            webView.load(request)
        }
    }

    private func attachToHost(_ webView: WKWebView) {
        guard let hostView else { return }
        webView.frame = hostView.bounds
        #if os(macOS)
        webView.autoresizingMask = [.width, .height]
        #else
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        #endif
        if webView.superview !== hostView {
            hostView.addSubview(webView)
        }
    }

    private func park(_ entry: Entry) {
        entry.coordinator.isActiveInStack = false
        entry.webView.pauseAllMediaPlayback(completionHandler: nil)
        #if os(macOS)
        entry.webView.setAllMediaPlaybackSuspended(true)
        #else
        entry.webView.evaluateJavaScript(
            "document.querySelectorAll('video,audio').forEach(function(m){try{m.pause();}catch(e){}});",
            completionHandler: nil
        )
        entry.webView.isUserInteractionEnabled = false
        #endif
        entry.webView.isHidden = true
    }

    private func activate(_ entry: Entry, makeFirstResponder: Bool, persistRestoredURL: Bool) {
        entry.coordinator.isActiveInStack = true
        entry.coordinator.syncObservedURLCheckpoint(entry.webView.url)
        entry.webView.isHidden = false
        #if os(iOS)
        entry.webView.isUserInteractionEnabled = true
        #endif

        if let hostView {
            entry.webView.frame = hostView.bounds
            #if os(macOS)
            hostView.addSubview(entry.webView, positioned: .above, relativeTo: nil)
            #else
            if entry.webView.superview !== hostView {
                hostView.addSubview(entry.webView)
            }
            hostView.bringSubviewToFront(entry.webView)
            #endif
        }

        navigationState.activeWebViewToken = entry.token
        navigationState.avkitHLSURL = nil

        #if os(macOS)
        if !navigationState.isReaderModeActive {
            if (entry.webView as? IsolatedWKWebView)?.isSleeping != true {
                entry.webView.setAllMediaPlaybackSuspended(false)
            }
        }
        if let isolatedWV = entry.webView as? IsolatedWKWebView {
            lifecycleController?.attachWebView(isolatedWV, coordinator: entry.coordinator)
        }
        if makeFirstResponder {
            hostView?.window?.makeFirstResponder(entry.webView)
        }
        let shouldUpdateUIState = !navigationState.isReaderModeActive
        navigationState.currentBackgroundWebViewURL = entry.webView.url
        #else
        let shouldUpdateUIState = true
        #endif

        if shouldUpdateUIState {
            navigationState.isLoading = entry.webView.isLoading
            navigationState.isProvisionalNavigation = entry.webView.isLoading && !entry.coordinator.hasCommittedAnyPage
            navigationState.hasCommittedAnyLoad = entry.coordinator.hasCommittedAnyPage
            if let liveURL = entry.webView.url?.absoluteString, !liveURL.isEmpty, liveURL != "about:blank" {
                navigationState.currentURLString = liveURL
            }
            if let title = entry.webView.title, !title.isEmpty {
                navigationState.currentTitle = title
            }
        }

        syncNavigationFlags(from: entry.webView)

        if persistRestoredURL,
           appItem.modelContext != nil,
           let liveURL = entry.webView.url?.absoluteString,
           !liveURL.isEmpty,
           liveURL != "about:blank" {
            IsolatedCookieManager.shared.schedulePersistCookies(
                for: appItem,
                from: entry.webView.configuration.websiteDataStore.httpCookieStore,
                context: modelContext,
                lastOpenedURL: liveURL
            )
        }
    }

    func syncNavigationFlags(from webView: WKWebView? = nil) {
        let wv = webView ?? activeEntry?.webView
        let wvCanGoBack = wv?.canGoBack ?? false
        let wvCanGoForward = wv?.canGoForward ?? false
        let nextCanGoBack = wvCanGoBack || hasBackEntries
        let nextCanGoForward = wvCanGoForward || hasForwardEntries
        if navigationState.activeWebViewCanGoBack != wvCanGoBack {
            navigationState.activeWebViewCanGoBack = wvCanGoBack
        }
        if navigationState.canGoBack != nextCanGoBack {
            navigationState.canGoBack = nextCanGoBack
        }
        if navigationState.canGoForward != nextCanGoForward {
            navigationState.canGoForward = nextCanGoForward
        }
    }

    private func bindNavigationStateCallbacks() {
        navigationState.onGoBack = { [weak self] in
            self?.goBack()
        }
        navigationState.onGoForward = { [weak self] in
            self?.goForward()
        }
        navigationState.onReload = { [weak self] in
            self?.activeWebView?.reload()
        }
        navigationState.onLoadURL = { [weak self] url in
            self?.loadURL(url)
        }
        navigationState.onCloseAVKitOverlay = { [weak self] in
            guard let self else { return }
            self.navigationState.avkitHLSURL = nil
            if let last = self.navigationState.lastVideoPageURL {
                self.navigationState.lastVideoPageURL = nil
                self.activeWebView?.load(URLRequest(url: last))
            }
        }
        navigationState.onStopLoading = { [weak self] in
            self?.teardownAll()
        }
        navigationState.onEvictBackCache = { [weak self] in
            self?.evictParkedEntriesPreservingURLs()
        }
        navigationState.onToggleUBlock = { [weak self] isEnabled in
            self?.applyUBlockToggle(isEnabled: isEnabled)
        }
        #if os(macOS)
        if navigationState.isReaderModeActive {
            activeWebView?.setAllMediaPlaybackSuspended(true)
        }
        navigationState.onSetReaderMediaSuspended = { [weak self] suspended in
            guard let self, let webView = self.activeWebView else { return }
            if suspended {
                webView.pauseAllMediaPlayback(completionHandler: nil)
                webView.setAllMediaPlaybackSuspended(true)
            } else {
                if (webView as? IsolatedWKWebView)?.isSleeping != true {
                    webView.setAllMediaPlaybackSuspended(false)
                }
                self.navigationState.isLoading = webView.isLoading
                self.syncNavigationFlags(from: webView)
                if let liveURL = webView.url?.absoluteString, !liveURL.isEmpty, liveURL != "about:blank" {
                    self.navigationState.currentURLString = liveURL
                }
            }
        }
        #endif
        navigationState.onCaptureLiveHTML = { [weak self] in
            guard let webView = self?.activeWebView else {
                throw WebPageSummaryError.webViewUnavailable
            }
            return try await IsolatedWebViewRepresentable.captureLiveHTML(from: webView)
        }
    }
}
