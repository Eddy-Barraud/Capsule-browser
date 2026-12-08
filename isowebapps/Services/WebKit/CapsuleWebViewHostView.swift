//
//  CapsuleWebViewHostView.swift
//  isowebapps
//
//  Description:
//  Hosts the capsule's single live `WKWebView` using WebKit's native Back-Forward Cache
//  (BFCache / PageCache) and SPA history directly, matching Safari's browser model.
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

    #if os(macOS)
    weak var lifecycleController: CapsuleLifecycleController?
    var onSearchInNewEphemeralCapsule: ((URL) -> Void)?
    #endif
    var onOpenNewWindowOrTab: ((URL) -> Void)?

    weak var hostView: CapsuleWebViewHostView?
    private(set) var activeEntry: Entry?
    private var isTornDown: Bool = false

    var activeWebView: WKWebView? { activeEntry?.webView }
    var totalLiveWebViewCount: Int { activeEntry == nil ? 0 : 1 }

    init(
        appItem: WebAppItem,
        navigationState: WebViewNavigationState,
        modelContext: ModelContext,
        capsuleUserAgent: String,
        sharedDataStore: WKWebsiteDataStore
    ) {
        self.appItem = appItem
        self.navigationState = navigationState
        self.modelContext = modelContext
        self.capsuleUserAgent = capsuleUserAgent
        self.sharedDataStore = sharedDataStore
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
        guard let entry = activeEntry else { return }
        entry.coordinator.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        #if os(macOS)
        if let isolatedWV = entry.webView as? IsolatedWKWebView {
            isolatedWV.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
        }
        #endif
    }

    func goBack() {
        guard !isTornDown, let webView = activeEntry?.webView else {
            #if DEBUG
            print("[NavBackCache] goBack '\(appItem.name)' ignored: \(isTornDown ? "torn down" : "no active webView")")
            #endif
            return
        }
        let backListCount = webView.backForwardList.backList.count
        let forwardListCount = webView.backForwardList.forwardList.count
        let targetURL = webView.backForwardList.backItem?.url.absoluteString ?? "none"
        #if DEBUG
        print("[NavBackCache] goBack '\(appItem.name)': activeURL=\(webView.url?.absoluteString ?? "nil"), canGoBack=\(webView.canGoBack), backList=\(backListCount), forwardList=\(forwardListCount), target=\(targetURL)")
        #endif
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard !isTornDown, let webView = activeEntry?.webView else {
            #if DEBUG
            print("[NavBackCache] goForward '\(appItem.name)' ignored: \(isTornDown ? "torn down" : "no active webView")")
            #endif
            return
        }
        let backListCount = webView.backForwardList.backList.count
        let forwardListCount = webView.backForwardList.forwardList.count
        let targetURL = webView.backForwardList.forwardItem?.url.absoluteString ?? "none"
        #if DEBUG
        print("[NavBackCache] goForward '\(appItem.name)': activeURL=\(webView.url?.absoluteString ?? "nil"), canGoForward=\(webView.canGoForward), backList=\(backListCount), forwardList=\(forwardListCount), target=\(targetURL)")
        #endif
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    func loadURL(_ url: URL) {
        guard !isTornDown, let current = activeEntry else { return }
        navigationState.avkitHLSURL = nil
        #if DEBUG
        print("[NavBackCache] loadURL '\(appItem.name)': \(current.webView.url?.absoluteString ?? "nil") -> \(url.absoluteString)")
        #endif
        IsolatedWebViewRepresentable.updateUserAgent(
            for: current.webView,
            targetURL: url,
            capsuleUserAgent: capsuleUserAgent
        )
        if YouTubeFreeSupport.isYouTubeURL(url) {
            YouTubeFreeSupport.activateIOSPlaybackAudioSessionIfNeeded()
        }
        let request = URLRequest(url: url)
        let ready = current.coordinator.ensureProtection(for: url, webView: current.webView) { [weak wv = current.webView] in
            wv?.load(request)
        }
        if ready {
            current.webView.load(request)
        }
    }

    func handleWebContentProcessTermination(for webView: WKWebView) {
        guard !isTornDown, activeEntry?.webView === webView else { return }
        #if DEBUG
        print("[NavBackCache] WebContent process terminated in '\(appItem.name)' (\(webView.url?.absoluteString ?? "nil")); reloading active page")
        #endif
        webView.reload()
    }

    func evictParkedEntriesPreservingURLs() {}

    func pruneFinishedDeferredDownloads() {}

    func applyUBlockToggle(isEnabled: Bool) {
        guard !isTornDown else { return }
        activeEntry?.coordinator.applyContentProtection(isEnabled: isEnabled, targetURL: nil, reload: true)
    }

    func teardownAll() {
        guard !isTornDown else { return }
        isTornDown = true

        if let active = activeEntry {
            activeEntry = nil
            navigationState.clearWebViewCallbacks(matching: active.token)
            active.coordinator.cleanup()
            WebKitMemoryManager.shared.teardownWebView(active.webView, purgeMemoryCache: true)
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

    func syncNavigationFlags(from webView: WKWebView? = nil) {
        let wv = webView ?? activeEntry?.webView
        let wvCanGoBack = wv?.canGoBack ?? false
        let wvCanGoForward = wv?.canGoForward ?? false
        if navigationState.activeWebViewCanGoBack != wvCanGoBack {
            navigationState.activeWebViewCanGoBack = wvCanGoBack
        }
        if navigationState.canGoBack != wvCanGoBack {
            navigationState.canGoBack = wvCanGoBack
        }
        if navigationState.canGoForward != wvCanGoForward {
            navigationState.canGoForward = wvCanGoForward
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
