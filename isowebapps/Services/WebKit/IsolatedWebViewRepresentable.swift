//
//  IsolatedWebViewRepresentable.swift
//  isowebapps
//
//  Description:
//  UIKit/AppKit representable wrapping a dedicated `WKWebView` instance per capsule.
//  Configures isolated `WKWebsiteDataStore` containers, desktop/media settings,
//  HTML5 fullscreen, uBlock rule application, cookie restoration, and DOM extraction.
//

import SwiftUI
import WebKit
import SwiftData
import CryptoKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

#if os(iOS)
struct IsolatedWebViewRepresentable: UIViewRepresentable {
    let appItem: WebAppItem
    var initialURLString: String? = nil
    @ObservedObject var navigationState: WebViewNavigationState
    let modelContext: ModelContext
    var onOpenNewWindowOrTab: ((URL) -> Void)? = nil
    let capsuleUserAgent: String

    init(
        appItem: WebAppItem,
        initialURLString: String? = nil,
        navigationState: WebViewNavigationState,
        modelContext: ModelContext,
        onOpenNewWindowOrTab: ((URL) -> Void)? = nil
    ) {
        self.appItem = appItem
        self.initialURLString = initialURLString
        self._navigationState = ObservedObject(wrappedValue: navigationState)
        self.modelContext = modelContext
        self.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        self.capsuleUserAgent = Self.userAgent(for: appItem.id)
    }
    
    func makeUIView(context: Context) -> CapsuleWebViewHostView {
        createConfiguredHostView(context: context)
    }
    
    func updateUIView(_ uiView: CapsuleWebViewHostView, context: Context) {
        uiView.stackController.updateDynamicCallbacks(onOpenNewWindowOrTab: onOpenNewWindowOrTab)
    }
    
    func makeCoordinator() -> WebViewCoordinator {
        let coordinator = WebViewCoordinator(
            appItem: appItem,
            navigationState: navigationState,
            modelContext: modelContext,
            capsuleUserAgent: capsuleUserAgent
        )
        coordinator.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        return coordinator
    }
    
    static func dismantleUIView(_ uiView: CapsuleWebViewHostView, coordinator: WebViewCoordinator) {
        #if DEBUG
        print("[CapsuleClose] Dismantling UIView for capsule '\(coordinator.appItem.name)' and tearing down webView stack")
        #endif
        uiView.stackController.teardownAll()
    }
}
#else
struct IsolatedWebViewRepresentable: NSViewRepresentable {
    let appItem: WebAppItem
    var initialURLString: String? = nil
    @ObservedObject var navigationState: WebViewNavigationState
    let modelContext: ModelContext
    var lifecycleController: CapsuleLifecycleController? = nil
    var onOpenNewWindowOrTab: ((URL) -> Void)? = nil
    var onSearchInNewEphemeralCapsule: ((URL) -> Void)? = nil
    let capsuleUserAgent: String

    init(
        appItem: WebAppItem,
        initialURLString: String? = nil,
        navigationState: WebViewNavigationState,
        modelContext: ModelContext,
        lifecycleController: CapsuleLifecycleController? = nil,
        onOpenNewWindowOrTab: ((URL) -> Void)? = nil,
        onSearchInNewEphemeralCapsule: ((URL) -> Void)? = nil
    ) {
        self.appItem = appItem
        self.initialURLString = initialURLString
        self._navigationState = ObservedObject(wrappedValue: navigationState)
        self.modelContext = modelContext
        self.lifecycleController = lifecycleController
        self.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        self.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
        self.capsuleUserAgent = Self.userAgent(for: appItem.id)
    }
    
    func makeNSView(context: Context) -> CapsuleWebViewHostView {
        createConfiguredHostView(context: context)
    }
    
    func updateNSView(_ nsView: CapsuleWebViewHostView, context: Context) {
        nsView.stackController.updateDynamicCallbacks(
            onOpenNewWindowOrTab: onOpenNewWindowOrTab,
            onSearchInNewEphemeralCapsule: onSearchInNewEphemeralCapsule
        )
    }
    
    func makeCoordinator() -> WebViewCoordinator {
        let coordinator = WebViewCoordinator(
            appItem: appItem,
            navigationState: navigationState,
            modelContext: modelContext,
            capsuleUserAgent: capsuleUserAgent
        )
        coordinator.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        return coordinator
    }
    
    static func dismantleNSView(_ nsView: CapsuleWebViewHostView, coordinator: WebViewCoordinator) {
        #if DEBUG
        print("[CapsuleClose] Dismantling NSView for capsule '\(coordinator.appItem.name)' and tearing down webView stack")
        #endif
        nsView.stackController.teardownAll()
    }
}
#endif

extension IsolatedWebViewRepresentable {
    static let defaultUserAgent: String = {
        #if os(macOS)
        return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.6.2 Safari/605.1.15"
        #else
        return "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.4 Mobile/15E148 Safari/604.1"
        #endif
    }()

    /// Generates a deterministic, realistic Safari User-Agent derived from a capsule's UUID
    /// using SHA-256 so each capsule presents a distinct fingerprint without exposing the UUID.
    nonisolated static func userAgent(for capsuleID: UUID) -> String {
        let digest = withUnsafeBytes(of: capsuleID.uuid) { rawBuffer in
            Array(SHA256.hash(data: rawBuffer))
        }
        func slice(_ offset: Int) -> Int {
            Int(digest[offset]) << 8 | Int(digest[offset + 1])
        }

        #if os(macOS)
        let safariMajors = [18, 26]
        let safariMajor = safariMajors[slice(0) % safariMajors.count]
        let safariMinor = slice(2) % 7
        let safariPatch = slice(4) % 10
        let wkMinor = 1 + (slice(6) % 15)
        let wkPatch = 10 + (slice(8) % 90)
        let sfMinor = 1 + (slice(10) % 15)
        let sfPatch = 10 + (slice(12) % 90)
        return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.\(wkMinor).\(wkPatch) (KHTML, like Gecko) Version/\(safariMajor).\(safariMinor).\(safariPatch) Safari/605.\(sfMinor).\(sfPatch)"
        #else
        let iosVersions: [(Int, Int)] = [
            (18, 0), (18, 1), (18, 2), (18, 3), (18, 4), (18, 5), (18, 6), (18, 7),
            (26, 0), (26, 1), (26, 2), (26, 3), (26, 4), (26, 5), (26, 6)
        ]
        let (iosMajor, iosMinor) = iosVersions[slice(0) % iosVersions.count]
        let iosPatch = slice(2) % 6
        let iosVersionToken = iosPatch == 0 ? "\(iosMajor)_\(iosMinor)" : "\(iosMajor)_\(iosMinor)_\(iosPatch)"
        let safariMajor = iosMajor
        let safariMinor = slice(4) % 7
        let safariPatch = slice(6) % 10
        let wkMinor = 1 + (slice(8) % 15)
        let wkPatch = 10 + (slice(10) % 90)
        let buildMajor = 21 + (slice(12) % 3)
        let buildLetters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        let buildLetter = buildLetters[slice(14) % buildLetters.count]
        let buildNumber = 100 + (slice(16) % 900)
        let sfMinor = 1 + (slice(18) % 9)
        return "Mozilla/5.0 (iPhone; CPU iPhone OS \(iosVersionToken) like Mac OS X) AppleWebKit/605.\(wkMinor).\(wkPatch) (KHTML, like Gecko) Version/\(safariMajor).\(safariMinor).\(safariPatch) Mobile/\(buildMajor)\(buildLetter)\(buildNumber) Safari/604.\(sfMinor)"
        #endif
    }

    // YouTube uses the genuine native WebKit User-Agent (customUserAgent == nil), like Youtube-Free.
    
    static func updateUserAgent(for webView: WKWebView?, targetURL: URL, capsuleUserAgent: String) {
        guard let scheme = targetURL.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        if YouTubeFreeSupport.isYouTubeURL(targetURL) {
            if webView?.customUserAgent != nil {
                webView?.customUserAgent = nil
            }
        } else if webView?.customUserAgent != capsuleUserAgent {
            webView?.customUserAgent = capsuleUserAgent
        }
    }
    
    static let readerDOMExtractionScript: String = #"""
    (function() {
        var getMeta = function(selector) {
            var el = document.querySelector(selector);
            return el ? (el.getAttribute('content') || '').trim() : '';
        };
        var title = (document.title || '').trim();
        var siteName = getMeta('meta[property="og:site_name"]') || getMeta('meta[name="application-name"]');
        var author = getMeta('meta[name="author"]') || getMeta('meta[property="article:author"]');
        var hasRobotCheckWidget = Boolean(
            document.querySelector(
                '#captcha-form, form[action*="/sorry"], .g-recaptcha, #recaptcha, iframe[src*="recaptcha"], iframe[src*="hcaptcha"], iframe[src*="challenges.cloudflare.com"], .cf-turnstile, iframe[src*="captcha-delivery.com"], #px-captcha'
            )
        );

        var pickBestContainer = function() {
            var selectorGroups = [
                'article',
                'main, [role="main"]',
                '#mw-content-text, .article-content, .post-content, .entry-content, .story-body, [itemprop="articleBody"]'
            ];
            for (var i = 0; i < selectorGroups.length; i++) {
                var nodes = document.querySelectorAll(selectorGroups[i]);
                var best = null;
                var bestLen = 0;
                for (var j = 0; j < nodes.length; j++) {
                    var textLen = (nodes[j].innerText || nodes[j].textContent || '').trim().length;
                    if (textLen > bestLen) {
                        bestLen = textLen;
                        best = nodes[j];
                    }
                }
                if (best && bestLen >= 250) {
                    return { node: best, matchedPrimary: true };
                }
            }
            return { node: document.body || document.documentElement, matchedPrimary: false };
        };

        var selection = pickBestContainer();
        var target = selection.node;
        var matchedPrimary = selection.matchedPrimary;
        var html = '';
        var plainTextLength = 0;
        if (target) {
            var clone = target.cloneNode(true);
            var pickFromSrcset = function(srcset) {
                if (!srcset) return '';
                var parts = srcset.trim().split(/,\s+|,(?=(?:https?:\/\/|\/\/|\/))/i);
                var bestURL = '';
                var bestScore = -1;
                for (var idx = 0; idx < parts.length; idx++) {
                    var tokens = parts[idx].trim().split(/\s+/);
                    var candidate = tokens[0] || '';
                    if (!candidate) continue;
                    var lower = candidate.toLowerCase();
                    if (!(lower.indexOf('https://') === 0 || lower.indexOf('http://') === 0 || lower.indexOf('//') === 0 || lower.indexOf('/') === 0)) {
                        continue;
                    }
                    var score = 0;
                    if (tokens.length > 1) {
                        var desc = tokens[1].toLowerCase();
                        if (desc.slice(-1) === 'w') score = parseFloat(desc) || 0;
                        else if (desc.slice(-1) === 'x') score = (parseFloat(desc) || 0) * 1000;
                    }
                    if (!bestURL || score > bestScore) {
                        bestURL = candidate;
                        bestScore = score;
                    }
                }
                return bestURL;
            };
            var imgs = clone.querySelectorAll('img');
            for (var k = 0; k < imgs.length; k++) {
                var img = imgs[k];
                var src = (img.getAttribute('src') || '').trim().toLowerCase();
                var needsPromotion = !src || src.indexOf('data:image/svg+xml') === 0 || src.indexOf('data:image/gif;base64,r0lgodlh') === 0 || src.indexOf('about:') === 0;
                if (needsPromotion) {
                    var lazy = img.getAttribute('data-src')
                        || img.getAttribute('data-original')
                        || img.getAttribute('data-lazy-src')
                        || img.getAttribute('data-actualsrc')
                        || pickFromSrcset(img.getAttribute('data-srcset') || img.getAttribute('srcset'));
                    if (!lazy && img.parentElement && img.parentElement.tagName && img.parentElement.tagName.toLowerCase() === 'picture') {
                        var sources = img.parentElement.querySelectorAll('source');
                        for (var sIdx = 0; sIdx < sources.length; sIdx++) {
                            lazy = pickFromSrcset(sources[sIdx].getAttribute('data-srcset') || sources[sIdx].getAttribute('srcset'));
                            if (lazy) break;
                        }
                    }
                    if (lazy) {
                        img.setAttribute('src', lazy);
                    }
                }
            }
            var junk = clone.querySelectorAll('script, style, noscript, iframe, nav, footer, aside, form, button, dialog, svg, canvas, template, [hidden], [aria-hidden="true"]');
            for (var m = junk.length - 1; m >= 0; m--) {
                if (junk[m].parentNode) {
                    junk[m].parentNode.removeChild(junk[m]);
                }
            }
            var styled = clone.querySelectorAll('[style]');
            for (var n = styled.length - 1; n >= 0; n--) {
                var st = (styled[n].getAttribute('style') || '').toLowerCase().replace(/\s+/g, '');
                if (st.indexOf('display:none') !== -1 || st.indexOf('visibility:hidden') !== -1) {
                    if (styled[n].parentNode) {
                        styled[n].parentNode.removeChild(styled[n]);
                    }
                }
            }
            html = clone.innerHTML || '';
            plainTextLength = (clone.textContent || '').replace(/\s+/g, ' ').trim().length;
        }
        if (!html.trim() && document.body) {
            html = document.body.innerHTML || '';
            plainTextLength = (document.body.innerText || document.body.textContent || '').replace(/\s+/g, ' ').trim().length;
        }
        return {
            title: title,
            url: window.location.href || '',
            siteName: siteName,
            author: author,
            html: html,
            readyState: document.readyState || '',
            textLength: plainTextLength,
            matchedPrimaryContainer: matchedPrimary,
            hasRobotCheckWidget: hasRobotCheckWidget
        };
    })();
    """#
    
    @MainActor
    static func makeConfiguredWebView(
        appItem: WebAppItem,
        dataStore: WKWebsiteDataStore,
        coordinator: WebViewCoordinator,
        capsuleUserAgent: String,
        initialProtectionMode: ContentProtectionMode,
        initialTargetURL: URL?,
        onSearchInNewEphemeralCapsule: ((URL) -> Void)? = nil,
        onSwipeBack: (() -> Void)? = nil,
        onSwipeForward: (() -> Void)? = nil
    ) -> (webView: WKWebView, needsUBlockLoad: Bool, needsYouTubeLoad: Bool) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore

        let preferences = WKPreferences()
        preferences.isElementFullscreenEnabled = true
        preferences.setValue(true, forKey: "fullScreenEnabled")
        preferences.setValue(true, forKey: "usesPageCache")
        #if os(macOS)
        let sleepingTabsEnabled = UserDefaults.standard.object(forKey: "sleepingTabsEnabled") as? Bool ?? true
        preferences.setValue(sleepingTabsEnabled, forKey: "hiddenPageDOMTimerThrottlingEnabled")
        preferences.setValue(sleepingTabsEnabled, forKey: "hiddenPageDOMTimerThrottlingAutoIncreases")
        #endif
        configuration.preferences = preferences

        let webpagePreferences = WKWebpagePreferences()
        webpagePreferences.allowsContentJavaScript = true
        #if os(macOS)
        webpagePreferences.preferredContentMode = .desktop
        #else
        webpagePreferences.preferredContentMode = .mobile
        #endif
        configuration.defaultWebpagePreferences = webpagePreferences

        configuration.allowsAirPlayForMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        #if os(iOS)
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        #else
        configuration.preferences.setValue(true, forKey: "allowsPictureInPictureMediaPlayback")
        #endif

        coordinator.activeProtectionMode = initialProtectionMode
        let needsUBlockLoad = initialProtectionMode == .uBlock && !UBlockOriginExtensionManager.shared.isLoaded
        let needsYouTubeLoad = initialProtectionMode == .youTubeAdFree && !YouTubeContentBlocker.shared.isLoaded
        switch initialProtectionMode {
        case .uBlock:
            if !needsUBlockLoad {
                UBlockOriginExtensionManager.shared.applyToConfiguration(configuration)
            }
        case .youTubeAdFree:
            if !needsYouTubeLoad {
                YouTubeContentBlocker.shared.applyToConfiguration(configuration)
            }
        case .none:
            break
        }
        configuration.userContentController.add(WeakScriptMessageHandler(coordinator), name: "avkitVideoURL")

        #if os(macOS)
        let webView = IsolatedWKWebView(frame: .zero, configuration: configuration)
        webView.capsuleName = appItem.name
        webView.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
        webView.onSwipeBack = onSwipeBack
        webView.onSwipeForward = onSwipeForward
        webView.autoresizingMask = [.width, .height]
        #else
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.scrollView.keyboardDismissMode = .interactive
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        #endif

        webView.customUserAgent = capsuleUserAgent
        if let initialTargetURL {
            Self.updateUserAgent(for: webView, targetURL: initialTargetURL, capsuleUserAgent: capsuleUserAgent)
        }

        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        WebKitMemoryManager.shared.register(webView: webView)

        return (webView, needsUBlockLoad, needsYouTubeLoad)
    }

    @MainActor
    static func captureLiveHTML(from webView: WKWebView) async throws -> ReaderHTMLCapture {
        let result = try await webView.evaluateJavaScript(Self.readerDOMExtractionScript)
        if let dict = result as? [String: Any],
           let extractedHTML = dict["html"] as? String {
            let rawTitle = (dict["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedTitle = (rawTitle?.isEmpty == false) ? rawTitle! : (webView.title ?? "")
            let rawURL = (dict["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedURL = (rawURL?.isEmpty == false) ? rawURL! : (webView.url?.absoluteString ?? "")
            let rawSite = (dict["siteName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawAuthor = (dict["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let readyState = (dict["readyState"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let textLength = dict["textLength"] as? Int
            let matchedPrimary = (dict["matchedPrimaryContainer"] as? Bool) ?? false
            let hasRobotCheckWidget = (dict["hasRobotCheckWidget"] as? Bool) ?? false

            return ReaderHTMLCapture(
                title: resolvedTitle,
                urlString: resolvedURL,
                siteName: rawSite?.isEmpty == false ? rawSite : nil,
                author: rawAuthor?.isEmpty == false ? rawAuthor : nil,
                html: extractedHTML,
                readyState: readyState?.isEmpty == false ? readyState : nil,
                textLength: textLength,
                matchedPrimaryContainer: matchedPrimary,
                hasRobotCheckWidget: hasRobotCheckWidget
            )
        }

        let fallbackHTML = try await webView.evaluateJavaScript("document.documentElement.outerHTML") as? String ?? ""
        return ReaderHTMLCapture(
            title: webView.title ?? "",
            urlString: webView.url?.absoluteString ?? "",
            siteName: nil,
            author: nil,
            html: fallbackHTML,
            readyState: nil,
            textLength: nil,
            matchedPrimaryContainer: false,
            hasRobotCheckWidget: false
        )
    }

    func createConfiguredHostView(context: Context) -> CapsuleWebViewHostView {
        let dataStore: WKWebsiteDataStore
        let targetStoreId: UUID?
        if appItem.modelContext == nil {
            targetStoreId = nil
            #if os(macOS)
            dataStore = lifecycleController?.preservedNonPersistentDataStore ?? WKWebsiteDataStore.nonPersistent()
            #else
            dataStore = WKWebsiteDataStore.nonPersistent()
            #endif
        } else {
            let storeId = appItem.group?.id ?? appItem.id
            targetStoreId = storeId
            dataStore = WKWebsiteDataStore(forIdentifier: storeId)
        }

        let stackController = CapsuleWebViewStackController(
            appItem: appItem,
            navigationState: navigationState,
            modelContext: modelContext,
            capsuleUserAgent: capsuleUserAgent,
            sharedDataStore: dataStore
        )
        stackController.onOpenNewWindowOrTab = onOpenNewWindowOrTab
        #if os(macOS)
        stackController.lifecycleController = lifecycleController
        stackController.onSearchInNewEphemeralCapsule = onSearchInNewEphemeralCapsule
        #endif
        let hostView = CapsuleWebViewHostView(stackController: stackController)

        #if os(macOS)
        let savedURLForProtection = lifecycleController?.savedURLString
        #else
        let savedURLForProtection: String? = nil
        #endif
        let rawProtectionStartString = initialURLString ?? savedURLForProtection ?? appItem.lastOpenedURLString ?? appItem.urlString
        let resolvedStartURL: URL? = URL(string: rawProtectionStartString).map {
            YouTubeFreeSupport.isYouTubeURL($0) ? YouTubeFreeSupport.normalizedInitialYouTubeURL($0) : $0
        }
        if YouTubeFreeSupport.isYouTubeURL(resolvedStartURL) {
            YouTubeFreeSupport.activateIOSPlaybackAudioSessionIfNeeded()
        }
        let initialProtectionMode = YouTubeFreeSupport.desiredProtectionMode(
            isCapsuleProtectionEnabled: appItem.isUBlockEnabled,
            targetURL: resolvedStartURL,
            fallbackURLString: appItem.urlString
        )

        #if os(macOS)
        let searchHandler = onSearchInNewEphemeralCapsule
        #else
        let searchHandler: ((URL) -> Void)? = nil
        #endif

        let created = Self.makeConfiguredWebView(
            appItem: appItem,
            dataStore: dataStore,
            coordinator: context.coordinator,
            capsuleUserAgent: capsuleUserAgent,
            initialProtectionMode: initialProtectionMode,
            initialTargetURL: URL(string: initialURLString ?? appItem.lastOpenedURLString ?? appItem.urlString),
            onSearchInNewEphemeralCapsule: searchHandler,
            onSwipeBack: { [weak stackController] in stackController?.goBack() },
            onSwipeForward: { [weak stackController] in stackController?.goForward() }
        )
        let webView = created.webView
        let needsUBlockLoad = created.needsUBlockLoad
        let needsYouTubeLoad = created.needsYouTubeLoad

        let webViewToken = UUID()
        context.coordinator.setup(webView: webView)
        stackController.installInitialEntry(webView: webView, coordinator: context.coordinator, token: webViewToken)

        #if os(macOS)
        if let isolatedWV = webView as? IsolatedWKWebView {
            lifecycleController?.attachWebView(isolatedWV, coordinator: context.coordinator)
        }
        let restoredInteractionState = lifecycleController?.consumeSavedInteractionState()
        let lifecycleSavedURL = lifecycleController?.savedURLString
        #else
        let restoredInteractionState: Any? = nil
        let lifecycleSavedURL: String? = nil
        #endif

        let groupedItems = appItem.group?.items ?? []
        let startURLString = initialURLString ?? lifecycleSavedURL ?? appItem.lastOpenedURLString ?? appItem.urlString
        let needsCookieRestore = IsolatedCookieManager.shared.needsRestore(for: appItem, groupedItems: groupedItems)
        let needsPendingClearWait = targetStoreId.map { IsolatedCookieManager.shared.hasPendingClear(for: $0) } ?? false
        let startOrRestoreLoad: @MainActor (WKWebView) -> Void = { wv in
            if let restoredInteractionState {
                wv.interactionState = restoredInteractionState
                if wv.backForwardList.currentItem == nil && !wv.isLoading {
                    let fallbackURLString = initialURLString
                        ?? lifecycleSavedURL
                        ?? appItem.lastOpenedURLString
                        ?? appItem.urlString
                    if let url = URL(string: fallbackURLString) {
                        Self.updateUserAgent(for: wv, targetURL: url, capsuleUserAgent: capsuleUserAgent)
                        wv.load(URLRequest(url: url))
                    }
                }
                return
            }
            if let rawURL = URL(string: startURLString) {
                let url = YouTubeFreeSupport.isYouTubeURL(rawURL) ? YouTubeFreeSupport.normalizedInitialYouTubeURL(rawURL) : rawURL
                Self.updateUserAgent(for: wv, targetURL: url, capsuleUserAgent: capsuleUserAgent)
                wv.load(URLRequest(url: url))
            }
        }
        if needsUBlockLoad || needsYouTubeLoad || needsCookieRestore || needsPendingClearWait {
            Task { @MainActor [weak webView] in
                if let targetStoreId, IsolatedCookieManager.shared.hasPendingClear(for: targetStoreId) {
                    await IsolatedCookieManager.shared.awaitPendingClear(for: targetStoreId)
                }
                if needsUBlockLoad {
                    await UBlockOriginExtensionManager.shared.prepare()
                    guard let webView, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                    if appItem.isUBlockEnabled {
                        UBlockOriginExtensionManager.shared.applyToConfiguration(webView.configuration)
                    }
                }
                if needsYouTubeLoad {
                    await YouTubeContentBlocker.shared.prepare()
                    guard let webView, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                    YouTubeContentBlocker.shared.applyToConfiguration(webView.configuration)
                }
                guard let webView, !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                let latestGroupedItems = appItem.group?.items ?? groupedItems
                if needsCookieRestore || IsolatedCookieManager.shared.needsRestore(for: appItem, groupedItems: latestGroupedItems) {
                    await IsolatedCookieManager.shared.restoreCookies(for: appItem, groupedItems: latestGroupedItems, into: dataStore.httpCookieStore)
                }
                guard !WebKitMemoryManager.shared.isTornDown(webView) else { return }
                startOrRestoreLoad(webView)
            }
        } else {
            startOrRestoreLoad(webView)
        }

        return hostView
    }
}
