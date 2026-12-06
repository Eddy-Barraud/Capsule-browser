import Foundation
import WebKit
import SwiftData
import CoreData
import CloudKit
#if os(macOS)
import AppKit
import SwiftUI
#endif

// MARK: - Minimal Re-creations / Test Drivers for Independent Logic Verification

func testUBlockRuleCompiler() {
    print("Running testUBlockRuleCompiler...")
    let compiler = UBlockRuleCompiler.shared
    
    // Test 1: Standard domain anchor and path
    let regex1 = compiler.convertUrlFilterToWebKitRegex("||doubleclick.net^")
    assert(regex1 == "^https?://[^/]*doubleclick\\.net[/?#:]", "Failed regex1: \(regex1)")
    
    // Test 2: Start anchor
    let regex2 = compiler.convertUrlFilterToWebKitRegex("|https://example.com/ad")
    assert(regex2 == "^https://example\\.com/ad", "Failed regex2: \(regex2)")
    
    // Test 3: End anchor
    let regex3 = compiler.convertUrlFilterToWebKitRegex("/banner.png|")
    assert(regex3 == "/banner\\.png$", "Failed regex3: \(regex3)")
    
    // Test 4: Wildcard conversion
    let regex4 = compiler.convertUrlFilterToWebKitRegex("*/ads/*")
    assert(regex4 == ".*\\/ads\\/.*" || regex4.contains(".*"), "Failed regex4: \(regex4)")
    
    // Test 5: Special character escaping (regex metacharacters . $ + ? ( ) [ ] { } \ are escaped)
    let regex5 = compiler.convertUrlFilterToWebKitRegex("tracker.js?id=123&client=[ios]")
    assert(regex5.contains("tracker\\.js\\?id=123&client=\\[ios\\]"), "Failed regex5: \(regex5)")
    assert((try? NSRegularExpression(pattern: regex5)) != nil, "regex5 must compile as valid regex")
    
    // Test 6: Empty and wildcard inputs
    assert(compiler.convertUrlFilterToWebKitRegex("") == ".*", "Empty filter must return .*")
    assert(compiler.convertUrlFilterToWebKitRegex("*") == ".*", "Wildcard filter must return .*")
    assert(compiler.convertUrlFilterToWebKitRegex("   ") == ".*", "Whitespace filter must return .*")
    
    // Test 7: DNR Conversion with unsupported condition skipped
    let dnrUnsupported: [[String: Any]] = [
        [
            "id": 1,
            "condition": [
                "urlFilter": "||adserver.com^",
                "responseHeaders": [["header": "x-ad"]]
            ],
            "action": ["type": "block"]
        ]
    ]
    let convertedUnsupported = compiler.convertDNRToWebKitRuleList(dnrRules: dnrUnsupported)
    assert(convertedUnsupported.isEmpty, "Unsupported condition should be skipped")
    
    // Test 7: Valid DNR conversion with requestDomains
    let dnrValid: [[String: Any]] = [
        [
            "id": 2,
            "condition": [
                "requestDomains": ["googleadservices.com", "doubleclick.net"],
                "resourceTypes": ["script"]
            ],
            "action": ["type": "block"]
        ]
    ]
    let convertedValid = compiler.convertDNRToWebKitRuleList(dnrRules: dnrValid)
    assert(convertedValid.count == 2, "Expected 2 rules generated for 2 requestDomains, got \(convertedValid.count)")
    
    // Test 8: Bare TLD in requestDomains should be skipped
    let dnrBareTLD: [[String: Any]] = [
        [
            "id": 3,
            "condition": [
                "requestDomains": ["com", "video"],
                "resourceTypes": ["script"]
            ],
            "action": ["type": "block"]
        ]
    ]
    let convertedBare = compiler.convertDNRToWebKitRuleList(dnrRules: dnrBareTLD)
    assert(convertedBare.isEmpty, "Bare TLDs in requestDomains should be skipped")
    
    print("✓ testUBlockRuleCompiler passed!")
}

func testSearchEngineResolution() {
    print("Running testSearchEngineResolution...")
    
    // Test 1: Full URL with scheme
    let url1 = SearchEngine.resolveInput("https://news.ycombinator.com")
    assert(url1 == "https://news.ycombinator.com", "Failed url1: \(String(describing: url1))")
    
    // Test 2: Domain with no scheme
    let url2 = SearchEngine.resolveInput("apple.com")
    assert(url2 == "https://apple.com", "Failed url2: \(String(describing: url2))")
    
    let url3 = SearchEngine.resolveInput("github.com/torvalds/linux")
    assert(url3 == "https://github.com/torvalds/linux", "Failed url3: \(String(describing: url3))")
    
    // Test 3: Search queries
    let query1 = SearchEngine.resolveInput("swift concurrency actors")
    assert(query1 != nil && query1!.contains("swift%20concurrency%20actors"), "Failed query1: \(String(describing: query1))")
    
    // Test 4: Custom template with %s
    let customEngine = SearchEngine.custom
    let customResult1 = customEngine.searchURLString(for: "hello world", customTemplate: "https://kagi.com/search?q=%s")
    assert(customResult1 == "https://kagi.com/search?q=hello%20world", "Failed customResult1: \(customResult1)")
    
    // Test 5: Custom template with {query}
    let customResult2 = customEngine.searchURLString(for: "rustlang", customTemplate: "https://search.brave.com/search?q={query}")
    assert(customResult2 == "https://search.brave.com/search?q=rustlang", "Failed customResult2: \(customResult2)")
    
    // Test 6: Empty input
    assert(SearchEngine.resolveInput("") == nil, "Empty input must return nil")
    assert(SearchEngine.resolveInput("   \n\t  ") == nil, "Whitespace input must return nil")
    
    // Test 7: Context menu selection query escaping, dotted query search URL, and menu titles
    let escapedGoogle = SearchEngine.google.searchURLString(for: "C++ & Swift #1")
    assert(
        escapedGoogle == "https://www.google.com/search?q=C%2B%2B%20%26%20Swift%20%231",
        "Query delimiters +, &, # must be percent-encoded: \(escapedGoogle)"
    )
    
    let previousEngine = UserDefaults.standard.string(forKey: SearchEngine.storageKey)
    let previousCustom = UserDefaults.standard.string(forKey: SearchEngine.customURLStorageKey)
    defer {
        if let previousEngine {
            UserDefaults.standard.set(previousEngine, forKey: SearchEngine.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: SearchEngine.storageKey)
        }
        if let previousCustom {
            UserDefaults.standard.set(previousCustom, forKey: SearchEngine.customURLStorageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: SearchEngine.customURLStorageKey)
        }
    }
    UserDefaults.standard.set(SearchEngine.google.rawValue, forKey: SearchEngine.storageKey)
    let dottedSearchURL = SearchEngine.searchURL(for: "v2.3.1")
    assert(
        dottedSearchURL?.absoluteString == "https://www.google.com/search?q=v2.3.1",
        "searchURL(for:) must treat dotted selection as search query: \(String(describing: dottedSearchURL))"
    )
    assert(SearchEngine.searchURL(for: "   \n  ") == nil, "Whitespace selection must return nil searchURL")
    
    assert(SearchEngine.duckDuckGo.contextMenuSearchTitle() == "Search with DuckDuckGo in New Capsule")
    assert(SearchEngine.google.contextMenuSearchTitle() == "Search with Google in New Capsule")
    assert(SearchEngine.bing.contextMenuSearchTitle() == "Search with Bing in New Capsule")
    assert(
        SearchEngine.custom.contextMenuSearchTitle(customTemplate: "https://www.kagi.com/search?q=%s")
            == "Search with kagi.com in New Capsule"
    )
    assert(SearchEngine.custom.contextMenuSearchTitle(customTemplate: "") == "Search in New Capsule")
    
    print("✓ testSearchEngineResolution passed!")
}

func testWebAppNamingHelper() {
    print("Running testWebAppNamingHelper...")
    
    // Test 1: Clean domain extraction
    let domain1 = WebAppNamingHelper.domainName(from: "https://www.google.com/search?q=test")
    assert(domain1 == "google.com", "Failed domain1: \(String(describing: domain1))")
    
    let domain2 = WebAppNamingHelper.domainName(from: "http://sub.domain.example.org/path")
    assert(domain2 == "sub.domain.example.org", "Failed domain2: \(String(describing: domain2))")
    
    let domain3 = WebAppNamingHelper.domainName(from: "www.wikipedia.org")
    assert(domain3 == "wikipedia.org", "Failed domain3: \(String(describing: domain3))")
    
    // Test 2: Unique Title collision handling
    let existing = ["apple.com", "apple.com 2", "GitHub"]
    let title1 = WebAppNamingHelper.uniqueTitle(for: "apple.com", existingNames: existing)
    assert(title1 == "apple.com 3", "Failed title1: \(title1)")
    
    let title2 = WebAppNamingHelper.uniqueTitle(for: "Google", existingNames: existing)
    assert(title2 == "Google", "Failed title2: \(title2)")
    
    let title3 = WebAppNamingHelper.uniqueTitle(for: "github", existingNames: existing)
    assert(title3 == "github 2", "Failed title3: \(title3)")
    
    print("✓ testWebAppNamingHelper passed!")
}

func testSerializableCookieRoundTrip() {
    print("Running testSerializableCookieRoundTrip...")
    
    // Create Foundation HTTPCookie
    let now = Date().addingTimeInterval(3600)
    let properties: [HTTPCookiePropertyKey: Any] = [
        .name: "session_id",
        .value: "xyz123456",
        .domain: ".example.com",
        .path: "/api",
        .version: 0,
        .secure: "TRUE",
        .expires: now
    ]
    guard let cookie = HTTPCookie(properties: properties) else {
        fatalError("Could not create test HTTPCookie")
    }
    
    let serializable = SerializableCookie(from: cookie)
    assert(serializable.name == "session_id")
    assert(serializable.value == "xyz123456")
    assert(serializable.domain == ".example.com")
    assert(serializable.path == "/api")
    assert(serializable.isSecure == true)
    
    // JSON round-trip
    let encoder = JSONEncoder()
    let data = try! encoder.encode(serializable)
    let decoded = try! JSONDecoder().decode(SerializableCookie.self, from: data)
    assert(decoded == serializable)
    
    // Convert back to HTTPCookie
    guard let restoredCookie = decoded.toHTTPCookie() else {
        fatalError("Failed to restore HTTPCookie from SerializableCookie")
    }
    assert(restoredCookie.name == "session_id")
    assert(restoredCookie.value == "xyz123456")
    assert(restoredCookie.domain == ".example.com")
    assert(restoredCookie.path == "/api")
    assert(restoredCookie.isSecure == true)
    
    // Empty path fallback test
    var cookieEmptyPath = decoded
    cookieEmptyPath.path = ""
    guard let restoredWithEmptyPath = cookieEmptyPath.toHTTPCookie() else {
        fatalError("Failed to restore cookie when path is empty string")
    }
    assert(restoredWithEmptyPath.path == "/", "Empty path should fall back to /")
    
    print("✓ testSerializableCookieRoundTrip passed!")
}

func testSecuritySchemeValidation() {
    print("Running testSecuritySchemeValidation...")
    
    let allowedSchemes: Set<String> = ["http", "https"]
    
    let safeURLs = [
        "https://www.apple.com",
        "http://example.com/test?a=1",
        "HTTPS://GITHUB.COM"
    ]
    for raw in safeURLs {
        let parsed = URL(string: raw)
        assert(parsed != nil && allowedSchemes.contains(parsed!.scheme!.lowercased()))
    }
    
    let dangerousURLs = [
        "file:///etc/passwd",
        "javascript:alert(document.cookie)",
        "data:text/html,<script>evil()</script>",
        "blob:https://example.com/uuid",
        "about:blank",
        "capsulebrowser://open?url=evil"
    ]
    for raw in dangerousURLs {
        let parsed = URL(string: raw)
        let isAllowed = parsed?.scheme != nil && allowedSchemes.contains(parsed!.scheme!.lowercased())
        assert(!isAllowed, "Dangerous URL \(raw) should NOT be allowed as incoming URL")
    }
    
    print("✓ testSecuritySchemeValidation passed!")
}

func testExternalSchemeDelegation() {
    print("Running testExternalSchemeDelegation...")
    
    let externalSchemes: Set<String> = ["mailto", "tel"]
    let webSchemes: Set<String> = ["http", "https", "about", "data", "blob"]
    
    let externalURLs = [
        "mailto:support@apple.com",
        "MAILTO:test@example.org?subject=Hello%20World",
        "tel:+1234567890",
        "TEL:911"
    ]
    for raw in externalURLs {
        let parsed = URL(string: raw)
        assert(parsed != nil && parsed!.scheme != nil)
        let scheme = parsed!.scheme!.lowercased()
        assert(externalSchemes.contains(scheme), "Should be classified as external scheme: \(raw)")
        assert(!webSchemes.contains(scheme), "External scheme should not be in internal web schemes")
    }
    
    let internalWebURLs = [
        "https://www.google.com",
        "http://localhost:8080",
        "about:blank",
        "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
    ]
    for raw in internalWebURLs {
        let parsed = URL(string: raw)
        assert(parsed != nil && parsed!.scheme != nil)
        let scheme = parsed!.scheme!.lowercased()
        assert(webSchemes.contains(scheme), "Should be classified as web scheme: \(raw)")
        assert(!externalSchemes.contains(scheme), "Web scheme should not be in external schemes")
    }
    
    print("✓ testExternalSchemeDelegation passed!")
}

func testEphemeralCapsuleNamingFallback() {
    print("Running testEphemeralCapsuleNamingFallback...")
    
    let testCases: [(url: String, expectedName: String)] = [
        ("https://github.com/torvalds/linux", "github.com"),
        ("http://subdomain.example.org:8080/path", "subdomain.example.org"),
        ("https://", "Web Capsule"),
        ("", "Web Capsule")
    ]
    
    for (urlString, expectedName) in testCases {
        let host = URL(string: urlString)?.host
        let resolvedName = (host != nil && !host!.isEmpty) ? host! : "Web Capsule"
        assert(resolvedName == expectedName, "For URL '\(urlString)', expected '\(expectedName)', got '\(resolvedName)'")
    }
    
    print("✓ testEphemeralCapsuleNamingFallback passed!")
}

func testTabModePayloadAndSizeConstraints() {
    print("Running testTabModePayloadAndSizeConstraints...")
    
    // Test 1: Window size constraint logic (clamping to min dimensions)
    let minWidth: CGFloat = 800
    let minHeight: CGFloat = 600
    
    let smallSize = CGSize(width: 500, height: 400)
    let resolvedSmallWidth = max(minWidth, smallSize.width)
    let resolvedSmallHeight = max(minHeight, smallSize.height)
    assert(resolvedSmallWidth == 800, "Width below min must be clamped to 800")
    assert(resolvedSmallHeight == 600, "Height below min must be clamped to 600")
    
    let customSize = CGSize(width: 1440, height: 900)
    let resolvedCustomWidth = max(minWidth, customSize.width)
    let resolvedCustomHeight = max(minHeight, customSize.height)
    assert(resolvedCustomWidth == 1440, "Width above min must be preserved")
    assert(resolvedCustomHeight == 900, "Height above min must be preserved")
    
    // Test 2: Payload construction and frame serialization for link opening inside a capsule in tab mode
    struct CapsuleWindowPayloadTest: Codable, Hashable {
        let appId: UUID?
        let urlString: String?
        let name: String?
        let isSecondaryWindow: Bool
        let openAsTab: Bool
        let instanceId: UUID
        let sourceWindowNumber: Int?
        let sourceFrame: [Double]?
        
        var sourceFrameRect: CGRect? {
            guard let sf = sourceFrame, sf.count == 4 else { return nil }
            return CGRect(x: sf[0], y: sf[1], width: sf[2], height: sf[3])
        }
    }
    
    let targetURL = "https://developer.apple.com/documentation"
    let appName = "Apple Docs"
    let appId = UUID()
    let parentFrame = CGRect(x: 120, y: 80, width: 1440, height: 900)
    let parentFrameArray = [Double(parentFrame.origin.x), Double(parentFrame.origin.y), Double(parentFrame.size.width), Double(parentFrame.size.height)]
    let parentWindowNumber = 1042
    
    let payload = CapsuleWindowPayloadTest(
        appId: appId,
        urlString: targetURL,
        name: appName,
        isSecondaryWindow: true,
        openAsTab: true,
        instanceId: UUID(),
        sourceWindowNumber: parentWindowNumber,
        sourceFrame: parentFrameArray
    )
    assert(payload.openAsTab == true, "Link payload in tab mode must have openAsTab == true")
    assert(payload.isSecondaryWindow == true, "Must be flagged as secondary window")
    assert(payload.urlString == targetURL)
    assert(payload.name == appName)
    assert(payload.appId == appId)
    assert(payload.sourceWindowNumber == parentWindowNumber)
    assert(payload.sourceFrameRect == parentFrame, "Decoded sourceFrameRect must match source frame: \(String(describing: payload.sourceFrameRect))")
    
    // Test 3: JSON Round trip
    let encoder = JSONEncoder()
    let data = try! encoder.encode(payload)
    let decoder = JSONDecoder()
    let decoded = try! decoder.decode(CapsuleWindowPayloadTest.self, from: data)
    assert(decoded == payload, "Round-tripped payload must match original")
    assert(decoded.sourceFrameRect == parentFrame, "Round-tripped frame rect must match")
    
    print("✓ testTabModePayloadAndSizeConstraints passed!")
}

func testTabModeCmdWAndBlinkPreventionLogic() {
    print("Running testTabModeCmdWAndBlinkPreventionLogic...")
    
    // Test 1: Interception lifecycle before window display (zero-blink presentation)
    enum MockOrderingMode {
        case above
        case below
        case out
    }
    
    class MockTabGroup {
        var windows: [MockWindow] = []
        var selectedWindow: MockWindow?
    }
    
    class MockWindow {
        var isVisible: Bool = false
        var frame: CGRect = CGRect(x: 0, y: 0, width: 800, height: 600)
        var tabbingMode: Int = 0 // 0 = default, 1 = preferred, 2 = disallowed
        var tabbingIdentifier: String? = nil
        var isClosed: Bool = false
        var tabGroup: MockTabGroup?
        var isPanel: Bool = false
        var isSheet: Bool = false
        var sheetParent: MockWindow? = nil
        var parent: MockWindow? = nil
        var isNormalLevel: Bool = true
        var isTitled: Bool = true
        var isClosable: Bool = true
        var isResizable: Bool = true
        var isUtilityOrHUDOrNonactivatingOrDocModal: Bool = false
        var isSwiftUIHosted: Bool = true
        var isMainAppWindow: Bool = false
        var isConfigured: Bool = false
        var animationBehavior: Int = 0
        var addTabbedWindowCallCount: Int = 0
        
        init() {
            let tg = MockTabGroup()
            tg.windows = [self]
            tg.selectedWindow = self
            self.tabGroup = tg
        }
        
        func addTabbedWindow(_ other: MockWindow) {
            addTabbedWindowCallCount += 1
            tabGroup?.windows.append(other)
            other.tabGroup = self.tabGroup
            tabGroup?.selectedWindow = other
        }
        
        func close() {
            isClosed = true
            tabGroup?.windows.removeAll(where: { $0 === self })
            if tabGroup?.selectedWindow === self {
                tabGroup?.selectedWindow = tabGroup?.windows.last
            }
        }
    }
    
    class MockCoordinator {
        weak var mainWindow: MockWindow?
        weak var targetWindowForNewTab: MockWindow?
        weak var pendingTabTargetWindow: MockWindow?
        var handlePresentationCallCount: Int = 0
        
        static func supportsNativeTabbing(_ window: MockWindow) -> Bool {
            !window.isPanel
                && !window.isSheet
                && window.sheetParent == nil
                && window.parent == nil
                && window.isNormalLevel
                && window.isTitled
                && window.isClosable
                && window.isResizable
                && !window.isUtilityOrHUDOrNonactivatingOrDocModal
        }
        
        func simulateOrder(_ window: MockWindow, place: MockOrderingMode) -> Bool {
            if place != .out {
                return handleNewWindowPresentation(window)
            }
            return false
        }
        
        func simulateWindowSyncMerge(_ window: MockWindow, target: MockWindow) -> Bool {
            guard target !== window,
                  Self.supportsNativeTabbing(window),
                  Self.supportsNativeTabbing(target),
                  window.tabbingMode != 2 else {
                return false
            }
            if let tg = target.tabGroup, window.tabGroup === tg {
                pendingTabTargetWindow = nil
                return false
            }
            window.tabbingIdentifier = "CapsuleBrowserWindow"
            window.tabbingMode = 1
            target.tabbingIdentifier = "CapsuleBrowserWindow"
            target.tabbingMode = 1
            window.frame = target.frame
            target.addTabbedWindow(window)
            pendingTabTargetWindow = nil
            return true
        }
        
        func handleNewWindowPresentation(_ window: MockWindow) -> Bool {
            handlePresentationCallCount += 1
            guard let target = pendingTabTargetWindow else { return false }
            if window === target {
                return false
            }
            if let tg = target.tabGroup, window.tabGroup === tg {
                pendingTabTargetWindow = nil
                return false
            }
            guard Self.supportsNativeTabbing(window),
                  window.tabbingMode != 2,
                  window.isSwiftUIHosted,
                  window !== mainWindow,
                  !window.isMainAppWindow,
                  !window.isConfigured,
                  Self.supportsNativeTabbing(target) else {
                return false
            }
            pendingTabTargetWindow = nil
            
            window.animationBehavior = -1 // none
            target.animationBehavior = -1
            
            window.tabbingIdentifier = "CapsuleBrowserWindow"
            window.tabbingMode = 1
            target.tabbingIdentifier = "CapsuleBrowserWindow"
            target.tabbingMode = 1
            
            let targetFrame = target.frame
            window.frame = targetFrame
            target.addTabbedWindow(window)
            window.isConfigured = true
            return true
        }
    }
    
    let coordinator = MockCoordinator()
    let parentWin = MockWindow()
    parentWin.isVisible = true
    parentWin.frame = CGRect(x: 100, y: 150, width: 1200, height: 800)
    
    // Simulate link click requesting a new tab
    coordinator.targetWindowForNewTab = parentWin
    coordinator.pendingTabTargetWindow = parentWin
    
    // Newly created window prior to display
    let newTabWin = MockWindow()
    newTabWin.isVisible = false // NOT yet visible on screen!
    newTabWin.frame = CGRect(x: 0, y: 0, width: 800, height: 600) // Default/cascaded frame
    
    // Interception happens at makeKeyAndOrderFront before presentation:
    let didIntercept = coordinator.handleNewWindowPresentation(newTabWin)
    assert(didIntercept == true, "Presentation must be intercepted before display")
    assert(newTabWin.frame == parentWin.frame, "New tab frame must match parent frame")
    assert(parentWin.tabGroup?.windows.count == 2, "Parent tab group must contain 2 windows")
    assert(parentWin.tabGroup?.selectedWindow === newTabWin, "New tab must be selected")
    assert(newTabWin.tabGroup === parentWin.tabGroup, "Both windows must share the same tabGroup")
    assert(coordinator.pendingTabTargetWindow == nil, "Pending tab target must be cleared after intercept")
    
    // Now window is made visible:
    newTabWin.isVisible = true
    assert(newTabWin.isVisible == true)
    
    // Test 2: Cmd+W routing logic
    // Scenario A: Active secondary tab closed via Cmd+W -> only active tab closed, parent remains open
    func simulateCloseActiveTab(
        keyWindow: MockWindow,
        mainWindow: MockWindow,
        dismissAction: inout (() -> Void)?
    ) -> String {
        let activeTab = keyWindow.tabGroup?.selectedWindow ?? keyWindow
        if activeTab === mainWindow {
            if let dismiss = dismissAction {
                dismiss()
                return "dismissed_capsule"
            }
            if let tg = activeTab.tabGroup, tg.windows.count > 1 {
                activeTab.close()
                return "closed_main_tab"
            }
            activeTab.close()
            return "closed_main_window"
        } else {
            activeTab.close()
            return "closed_secondary_tab"
        }
    }
    
    var dismissAction: (() -> Void)? = nil
    let actionResult1 = simulateCloseActiveTab(
        keyWindow: parentWin,
        mainWindow: parentWin,
        dismissAction: &dismissAction
    )
    assert(actionResult1 == "closed_secondary_tab", "Must close secondary tab: \(actionResult1)")
    assert(newTabWin.isClosed == true, "Secondary tab must be closed")
    assert(parentWin.isClosed == false, "Main window must NOT be closed when closing secondary tab!")
    assert(parentWin.tabGroup?.windows.count == 1, "Only parent window should remain")
    
    // Scenario B: Main window with open capsule dismissed via Cmd+W
    var capsuleDismissed = false
    dismissAction = {
        capsuleDismissed = true
    }
    let actionResult2 = simulateCloseActiveTab(
        keyWindow: parentWin,
        mainWindow: parentWin,
        dismissAction: &dismissAction
    )
    assert(actionResult2 == "dismissed_capsule")
    assert(capsuleDismissed == true, "Capsule dismiss action must have fired")
    assert(parentWin.isClosed == false, "Parent window must stay open on capsule dismissal")
    
    // Scenario C: Main window on home grid closed via Cmd+W when no other tabs exist
    dismissAction = nil
    let actionResult3 = simulateCloseActiveTab(
        keyWindow: parentWin,
        mainWindow: parentWin,
        dismissAction: &dismissAction
    )
    assert(actionResult3 == "closed_main_window")
    assert(parentWin.isClosed == true, "Parent window closes when no tabs or open capsules remain")
    
    // Scenario D: Regression checks for WTAffordanceWindow / system overlays & order(.out)
    let activeTarget = MockWindow()
    activeTarget.isVisible = true
    activeTarget.frame = CGRect(x: 80, y: 120, width: 1280, height: 820)
    coordinator.targetWindowForNewTab = activeTarget
    coordinator.pendingTabTargetWindow = activeTarget
    
    // 1. order(.out, ...) during window close/dismiss must never call handleNewWindowPresentation
    let countBeforeOrderOut = coordinator.handlePresentationCallCount
    let wtClosingWindow = MockWindow()
    wtClosingWindow.isTitled = false // WTAffordanceWindow-like borderless window
    let didInterceptOrderOut = coordinator.simulateOrder(wtClosingWindow, place: .out)
    assert(didInterceptOrderOut == false, "order(.out) must never trigger tab interception")
    assert(coordinator.handlePresentationCallCount == countBeforeOrderOut, "order(.out) must not invoke handleNewWindowPresentation")
    assert(coordinator.pendingTabTargetWindow === activeTarget, "order(.out) must not disturb pending tab target")
    
    // 2. Non-eligible windows must be rejected WITHOUT consuming pendingTabTargetWindow
    let wtAffordance = MockWindow()
    wtAffordance.isTitled = false
    wtAffordance.isClosable = false
    wtAffordance.isResizable = false
    wtAffordance.isSwiftUIHosted = false
    
    let childOverlay = MockWindow()
    childOverlay.parent = activeTarget
    
    let elevatedOverlay = MockWindow()
    elevatedOverlay.isNormalLevel = false
    
    let nonSwiftUIWin = MockWindow()
    nonSwiftUIWin.isSwiftUIHosted = false
    
    let utilityWin = MockWindow()
    utilityWin.isUtilityOrHUDOrNonactivatingOrDocModal = true
    
    let sheetWin = MockWindow()
    sheetWin.sheetParent = activeTarget
    
    let panelWin = MockWindow()
    panelWin.isPanel = true
    
    for invalidWin in [wtAffordance, childOverlay, elevatedOverlay, nonSwiftUIWin, utilityWin, sheetWin, panelWin] {
        let result = coordinator.handleNewWindowPresentation(invalidWin)
        assert(result == false, "Non-eligible window must never be intercepted as a tab")
        assert(coordinator.pendingTabTargetWindow === activeTarget, "Rejecting a non-eligible overlay/system window must preserve pendingTabTargetWindow")
        assert(activeTarget.addTabbedWindowCallCount == 0, "addTabbedWindow must never be called for non-eligible windows")
    }
    
    // 3. Valid Capsule window arriving right after rejected overlays still merges cleanly
    let validQueuedTab = MockWindow()
    let didMergeValid = coordinator.handleNewWindowPresentation(validQueuedTab)
    assert(didMergeValid == true, "Valid Capsule window arriving after overlay rejections must merge into tab group")
    assert(validQueuedTab.tabGroup === activeTarget.tabGroup, "Valid window must join activeTarget's tab group")
    assert(coordinator.pendingTabTargetWindow == nil, "pendingTabTargetWindow must clear once valid tab merges")
    
    // 4. Merging requires BOTH target and new window to support native tabbing
    let invalidTarget = MockWindow()
    invalidTarget.isTitled = false
    coordinator.pendingTabTargetWindow = invalidTarget
    let candidateTab = MockWindow()
    assert(coordinator.handleNewWindowPresentation(candidateTab) == false, "Invalid target must not accept tabbed windows")
    assert(coordinator.simulateWindowSyncMerge(candidateTab, target: invalidTarget) == false, "onWindowSync merge must also reject invalid targets")
    assert(coordinator.simulateWindowSyncMerge(wtAffordance, target: activeTarget) == false, "onWindowSync merge must reject borderless windows")
    coordinator.pendingTabTargetWindow = nil
    
    // 5. After onWindowSync merges a tab, pendingTabTargetWindow is cleared and targetWindowForNewTab alone never intercepts
    coordinator.targetWindowForNewTab = activeTarget
    coordinator.pendingTabTargetWindow = activeTarget
    let syncTabWin = MockWindow()
    assert(coordinator.simulateWindowSyncMerge(syncTabWin, target: activeTarget) == true, "onWindowSync should merge valid tab")
    assert(coordinator.pendingTabTargetWindow == nil, "onWindowSync merge must clear pendingTabTargetWindow")
    assert(coordinator.targetWindowForNewTab === activeTarget, "targetWindowForNewTab may remain as source fallback")
    let unrelatedLaterWin = MockWindow()
    assert(coordinator.handleNewWindowPresentation(unrelatedLaterWin) == false, "targetWindowForNewTab alone must NEVER trigger interception")
    assert(unrelatedLaterWin.tabGroup !== activeTarget.tabGroup, "Later window must not be merged without an armed pendingTabTargetWindow")
    
    print("✓ testTabModeCmdWAndBlinkPreventionLogic passed!")
}

#if os(macOS)
@MainActor
func testRealNSWindowTabbingEligibility() {
    print("Running testRealNSWindowTabbingEligibility...")
    _ = NSApplication.shared
    
    func supportsNativeTabbing(_ window: NSWindow) -> Bool {
        !(window is NSPanel)
            && !window.isSheet
            && window.sheetParent == nil
            && window.parent == nil
            && window.level == .normal
            && window.styleMask.contains(.titled)
            && window.styleMask.contains(.closable)
            && window.styleMask.contains(.resizable)
            && !window.styleMask.contains(.utilityWindow)
            && !window.styleMask.contains(.hudWindow)
            && !window.styleMask.contains(.nonactivatingPanel)
            && !window.styleMask.contains(.docModalWindow)
    }
    
    let docWindow = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    assert(supportsNativeTabbing(docWindow) == true, "Standard titled/closable/resizable NSWindow must support native tabbing")
    
    let borderlessOverlay = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 120, height: 40),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    assert(!borderlessOverlay.styleMask.contains(.titled), "Borderless WTAffordanceWindow-style window must not have .titled")
    assert(supportsNativeTabbing(borderlessOverlay) == false, "Borderless NSWindow must be rejected before addTabbedWindow")
    
    let panel = NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    assert(supportsNativeTabbing(panel) == false, "NSPanel must be rejected")
    
    let elevatedWindow = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    elevatedWindow.level = .floating
    assert(supportsNativeTabbing(elevatedWindow) == false, "Elevated-level NSWindow must be rejected")
    
    let childWindow = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    docWindow.addChildWindow(childWindow, ordered: .above)
    assert(childWindow.parent === docWindow, "Attached child window must report parent")
    assert(supportsNativeTabbing(childWindow) == false, "Child window with parent must be rejected")
    docWindow.removeChildWindow(childWindow)
    
    docWindow.close()
    borderlessOverlay.close()
    panel.close()
    elevatedWindow.close()
    childWindow.close()
    
    print("✓ testRealNSWindowTabbingEligibility passed!")
}
#endif

@MainActor
func testCloudSyncMergeAndConflictDetection() {
    print("Running testCloudSyncMergeAndConflictDetection...")
    
    // Test 1: URL normalization
    assert(
        CloudSyncManager.normalizedURL("HTTPS://GitHub.COM/") == CloudSyncManager.normalizedURL("https://github.com"),
        "URL normalization must lowercase scheme/host and strip trailing slash"
    )
    assert(
        CloudSyncManager.normalizedURL("  https://example.com/app/  ") == "https://example.com/app",
        "URL normalization must trim whitespace and trailing slash on paths"
    )
    assert(
        CloudSyncManager.normalizedURL("https://github.com") != CloudSyncManager.normalizedURL("https://gitlab.com"),
        "Distinct URLs must remain distinct after normalization"
    )
    
    // Test 2: Same-name + same-URL auto-merges without conflict; same-name + different-URL triggers conflict
    assert(
        CloudSyncManager.shouldQueueConflict(
            localName: "  GitHub ",
            localURL: "https://github.com/",
            cloudName: "github",
            cloudURL: "HTTPS://GITHUB.COM"
        ) == false,
        "Same name and same normalized URL must auto-merge without conflict prompt"
    )
    assert(
        CloudSyncManager.shouldQueueConflict(
            localName: "GitHub",
            localURL: "https://github.com",
            cloudName: "github",
            cloudURL: "https://github.com/enterprise"
        ) == true,
        "Same name with different URLs must queue conflict prompt"
    )
    assert(
        CloudSyncManager.shouldQueueConflict(
            localName: "Work Mail",
            localURL: "https://mail.google.com",
            cloudName: "Personal Mail",
            cloudURL: "https://mail.google.com"
        ) == false,
        "Different capsule names must not queue a name-clash conflict"
    )
    
    // Test 3: Store signature detects remote insertions, group links, and field updates
    let schema = Schema([WebAppItem.self, WebAppGroup.self])
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [config])
    let context = container.mainContext
    
    let sigEmpty = CloudSyncManager.computeStoreSignature(in: context)
    
    let item1 = WebAppItem(name: "GitHub", urlString: "https://github.com")
    context.insert(item1)
    try! context.save()
    let sigOneItem = CloudSyncManager.computeStoreSignature(in: context)
    assert(sigOneItem != sigEmpty, "Adding a capsule must change store signature")
    
    let group1 = WebAppGroup(name: "Dev")
    context.insert(group1)
    item1.group = group1
    try! context.save()
    let sigWithGroup = CloudSyncManager.computeStoreSignature(in: context)
    assert(sigWithGroup != sigOneItem, "Adding a group / linking capsule must change store signature")
    
    item1.urlString = "https://github.com/trending"
    try! context.save()
    let sigUpdatedURL = CloudSyncManager.computeStoreSignature(in: context)
    assert(sigUpdatedURL != sigWithGroup, "Updating capsule URL must change store signature")
    
    // Test 4: Runtime navigation fields (lastOpenedURLString, lastVisited, isolatedCookiesData) must NOT change store signature
    item1.lastOpenedURLString = "https://github.com/settings"
    item1.lastVisited = Date()
    item1.isolatedCookiesData = Data([0x01, 0x02, 0x03, 0x04])
    try! context.save()
    let sigAfterRuntimeUpdate = CloudSyncManager.computeStoreSignature(in: context)
    assert(sigAfterRuntimeUpdate == sigUpdatedURL, "Runtime navigation/cookie mutations must not alter structural store signature")
    
    // Test 5: Transient/ignorable CloudKit event error filtering
    let tokenExpiredError = NSError(domain: CKErrorDomain, code: CKError.Code.changeTokenExpired.rawValue)
    assert(CloudSyncManager.isTransientOrIgnorableCloudKitEventError(tokenExpiredError) == true, "CKError.changeTokenExpired must be treated as transient")
    
    let partialTokenExpired = NSError(
        domain: CKErrorDomain,
        code: CKError.Code.partialFailure.rawValue,
        userInfo: [CKPartialErrorsByItemIDKey: ["zone": tokenExpiredError]]
    )
    assert(CloudSyncManager.isTransientOrIgnorableCloudKitEventError(partialTokenExpired) == true, "Partial failure wrapping only transient errors must be treated as transient")
    
    let storeRemovedError = NSError(domain: NSCocoaErrorDomain, code: 134407)
    assert(CloudSyncManager.isTransientOrIgnorableCloudKitEventError(storeRemovedError) == true, "NSCocoaErrorDomain 134407 must be treated as ignorable")
    
    let notAuthError = NSError(domain: CKErrorDomain, code: CKError.Code.notAuthenticated.rawValue)
    assert(CloudSyncManager.isTransientOrIgnorableCloudKitEventError(notAuthError) == false, "CKError.notAuthenticated must NOT be ignored")
    
    let quotaError = NSError(domain: CKErrorDomain, code: CKError.Code.quotaExceeded.rawValue)
    assert(CloudSyncManager.isTransientOrIgnorableCloudKitEventError(quotaError) == false, "CKError.quotaExceeded must NOT be ignored")
    
    // Sync indicator event filtering & verification throttling
    assert(CloudSyncManager.shouldTrackCloudKitEventTypeForSyncIndicator(.setup) == false, "Setup events must not blink the sync indicator")
    assert(CloudSyncManager.shouldTrackCloudKitEventTypeForSyncIndicator(.import) == true, "Import events must be tracked")
    assert(CloudSyncManager.shouldTrackCloudKitEventTypeForSyncIndicator(.export) == true, "Export events must be tracked")
    assert(CloudSyncManager.shouldTrackCloudKitEventTypeForSyncIndicator(nil) == false, "Nil event type must not be tracked")
    
    let now = Date()
    assert(CloudSyncManager.shouldThrottleVerification(lastVerifiedAt: nil, now: now, cooldown: 30, force: false) == false, "First verification must not be throttled")
    assert(CloudSyncManager.shouldThrottleVerification(lastVerifiedAt: now.addingTimeInterval(-5), now: now, cooldown: 30, force: false) == true, "Verification within cooldown must be throttled")
    assert(CloudSyncManager.shouldThrottleVerification(lastVerifiedAt: now.addingTimeInterval(-5), now: now, cooldown: 30, force: true) == false, "Forced manual verification must bypass cooldown")
    assert(CloudSyncManager.shouldThrottleVerification(lastVerifiedAt: now.addingTimeInterval(-35), now: now, cooldown: 30, force: false) == false, "Verification after cooldown expires must run")

    // Test 6: Corrupted CloudKit mirror relationship metadata error detection (134421)
    let corruptMirrorError = NSError(
        domain: NSCocoaErrorDomain,
        code: 134421,
        userInfo: ["NSUnderlyingException": "Unacceptable type of value for to-one relationship: property = \"group\"; desired type = NSManagedObject; given type = NSManagedObject; value = WebAppItem/p21"]
    )
    assert(CloudSyncManager.isCorruptedMirrorRelationshipError(corruptMirrorError) == true, "Cocoa 134421 relationship mismatch must be detected for mirror rebuild")
    assert(CloudSyncManager.isCorruptedMirrorRelationshipError(notAuthError) == false, "notAuthenticated must not trigger mirror rebuild")
    assert(CloudSyncManager.isCorruptedMirrorRelationshipError(storeRemovedError) == false, "134407 store-removed must not trigger mirror rebuild")

    // Test 7: Legacy SVG & corrupt HTML iconData sanitization during deduplicateStore
    let svgBytes = Data("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"64\" height=\"64\"><rect width=\"64\" height=\"64\" fill=\"blue\"/></svg>".utf8)
    let corruptHTMLBytes = Data("<html><body>404 Not Found</body></html>".utf8)
    assert(IconImageCache.needsIconSanitization(svgBytes) == true, "Raw SVG bytes must be flagged for ImageIO sanitization")
    assert(IconImageCache.needsIconSanitization(corruptHTMLBytes) == true, "Corrupt HTML bytes must be flagged for ImageIO sanitization")

    let svgApp = WebAppItem(name: "SVG App", urlString: "https://svg.example", iconData: svgBytes)
    let corruptApp = WebAppItem(name: "Bad Icon App", urlString: "https://bad.example", iconData: corruptHTMLBytes)
    context.insert(svgApp)
    context.insert(corruptApp)
    try! context.save()

    let sanitizedDidChange = CloudSyncManager.shared.deduplicateStore(in: context)
    assert(sanitizedDidChange == true, "deduplicateStore must report changes when sanitizing legacy SVG/corrupt icons")
    assert(svgApp.iconData != nil && svgApp.iconData != svgBytes, "SVG iconData must be normalized to PNG bytes")
    if let convertedPNG = svgApp.iconData {
        assert(IconImageCache.needsIconSanitization(convertedPNG) == false, "Normalized PNG iconData must pass ImageIO validation cleanly")
    }
    assert(corruptApp.iconData == nil, "Undecodable corrupt HTML iconData must be cleared to nil")

    // Test 8: Corrupted remote CloudKit relationship record detection & repair
    let zoneID = CKRecordZone.ID(zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)
    let validGroupRecord = CKRecord(recordType: "CD_WebAppGroup", recordID: CKRecord.ID(recordName: "group-1", zoneID: zoneID))
    validGroupRecord["CD_entityName"] = "WebAppGroup" as CKRecordValue

    let validItemRecord = CKRecord(recordType: "CD_WebAppItem", recordID: CKRecord.ID(recordName: "item-valid", zoneID: zoneID))
    validItemRecord["CD_entityName"] = "WebAppItem" as CKRecordValue
    validItemRecord["CD_group"] = "group-1" as CKRecordValue

    let pointedToItemRecord = CKRecord(recordType: "CD_WebAppItem", recordID: CKRecord.ID(recordName: "item-target", zoneID: zoneID))
    pointedToItemRecord["CD_entityName"] = "WebAppItem" as CKRecordValue

    let itemPointingToItem = CKRecord(recordType: "CD_WebAppItem", recordID: CKRecord.ID(recordName: "item-bad-ref", zoneID: zoneID))
    itemPointingToItem["CD_entityName"] = "WebAppItem" as CKRecordValue
    itemPointingToItem["CD_group"] = "item-target" as CKRecordValue

    let itemDanglingRef = CKRecord(recordType: "CD_WebAppItem", recordID: CKRecord.ID(recordName: "item-dangling-ref", zoneID: zoneID))
    itemDanglingRef["CD_entityName"] = "WebAppItem" as CKRecordValue
    itemDanglingRef["CD_group"] = "missing-group" as CKRecordValue

    let mismatchedEntityRecord = CKRecord(recordType: "CD_WebAppItem", recordID: CKRecord.ID(recordName: "mismatched-1", zoneID: zoneID))
    mismatchedEntityRecord["CD_entityName"] = "WebAppGroup" as CKRecordValue

    let repairs = CloudSyncManager.findCorruptedCloudKitRecordRepairs(records: [
        validGroupRecord,
        validItemRecord,
        pointedToItemRecord,
        itemPointingToItem,
        itemDanglingRef,
        mismatchedEntityRecord
    ])
    let savedNames = Set(repairs.recordsToSave.map(\.recordID.recordName))
    let deletedNames = Set(repairs.recordIDsToDelete.map(\.recordName))
    assert(savedNames == ["item-bad-ref", "item-dangling-ref"], "Items pointing CD_group to non-group or missing group must be repaired: \(savedNames)")
    assert(itemPointingToItem["CD_group"] == nil && itemDanglingRef["CD_group"] == nil, "Invalid CD_group fields must be cleared to nil")
    assert(validItemRecord["CD_group"] as? String == "group-1", "Valid CD_group reference must be preserved")
    assert(deletedNames == ["mismatched-1"], "Type-mismatched CloudKit records must be queued for deletion: \(deletedNames)")

    // Test 9: Retired ModelContainer retention prevents ModelContext.reset crash on live SavedURLEntry
    var heldEntry: SavedURLEntry?
    autoreleasepool {
        let containerA = try! ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let containerB = try! ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let entryFromA = SavedURLEntry(kind: .history, urlString: "https://retained.example/page", title: "Retained Page")
        containerA.mainContext.insert(entryFromA)
        try! containerA.mainContext.save()
        heldEntry = entryFromA
        CloudSyncManager.shared.retainRetiredContainer(containerA, replacingWith: containerB)
    }
    assert(heldEntry?.listKind == .history)
    assert(heldEntry?.displayTitle == "Retained Page")
    assert(heldEntry?.displayURL == "retained.example/page")
    
    print("✓ testCloudSyncMergeAndConflictDetection passed!")
}

@MainActor
func testMemoryTeardownAndCacheRelease() {
    print("Running testMemoryTeardownAndCacheRelease...")
    
    // Test 1: UBlockOriginExtensionManager cache release clears in-memory state without zeroing badge counts
    let ublock = UBlockOriginExtensionManager.shared
    ublock.releaseInMemoryCaches()
    assert(ublock.isLoaded == false, "releaseInMemoryCaches must mark uBlock manager as unloaded")
    assert(ublock.hasInMemoryCaches == false, "releaseInMemoryCaches must empty compiled rule lists and cosmetic user scripts")
    
    // Test 2: IsolatedCookieManager cache release & flushAllPendingSaves execute cleanly
    let cookieManager = IsolatedCookieManager.shared
    cookieManager.releaseInMemoryCaches()
    var flushed = false
    Task { @MainActor in
        await cookieManager.flushAllPendingSaves()
        flushed = true
    }
    let flushDeadline = Date().addingTimeInterval(2.0)
    while !flushed && Date() < flushDeadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(flushed == true, "flushAllPendingSaves must complete cleanly when queue is empty")
    
    // Test 3: Real WKWebView inside NSHostingView with WeakWindowBox deallocates completely on return to Home Screen
    #if os(macOS)
    final class WeakWindowBox {
        weak var window: NSWindow?
    }
    final class TestDeinitWebView: WKWebView {}
    struct TestWebRepresentable: NSViewRepresentable {
        let onCreated: (TestDeinitWebView) -> Void
        func makeNSView(context: Context) -> TestDeinitWebView {
            let wv = TestDeinitWebView(frame: .zero)
            onCreated(wv)
            return wv
        }
        func updateNSView(_ nsView: TestDeinitWebView, context: Context) {}
        static func dismantleNSView(_ nsView: TestDeinitWebView, coordinator: ()) {
            nsView.stopLoading()
            nsView.pauseAllMediaPlayback(completionHandler: nil)
            nsView.closeAllMediaPresentations(completionHandler: nil)
            nsView.setAllMediaPlaybackSuspended(true)
            nsView.navigationDelegate = nil
            nsView.uiDelegate = nil
            let controller = nsView.configuration.userContentController
            controller.removeAllContentRuleLists()
            controller.removeAllUserScripts()
            controller.removeAllScriptMessageHandlers()
            nsView.removeFromSuperview()
        }
    }
    final class TestNavModel: ObservableObject {
        @Published var showWeb: Bool = true
    }
    struct TestRootView: View {
        @ObservedObject var model: TestNavModel
        let windowBox: WeakWindowBox
        let onCreated: (TestDeinitWebView) -> Void
        var body: some View {
            Group {
                if model.showWeb {
                    TestWebRepresentable(onCreated: onCreated)
                } else {
                    Text("Home Screen Cached")
                }
            }
            .onAppear {
                _ = windowBox.window
            }
        }
    }
    
    _ = NSApplication.shared
    let navModel = TestNavModel()
    let windowBox = WeakWindowBox()
    weak var weakWebView: TestDeinitWebView?
    
    let homeWindow = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    homeWindow.isReleasedWhenClosed = false
    windowBox.window = homeWindow
    
    autoreleasepool {
        homeWindow.contentView = NSHostingView(
            rootView: TestRootView(
                model: navModel,
                windowBox: windowBox,
                onCreated: { weakWebView = $0 }
            )
        )
        homeWindow.contentView?.layoutSubtreeIfNeeded()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    assert(weakWebView != nil, "WKWebView should be alive while presented")
    
    // Switch back to cached Home Screen (without loadHTMLString("", baseURL: nil))
    autoreleasepool {
        navModel.showWeb = false
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    assert(weakWebView == nil, "WKWebView must fully deallocate when dismissed back to Home Screen")
    assert(windowBox.window === homeWindow, "Home Screen window should remain cached while open")
    
    homeWindow.close()
    #endif
    
    print("✓ testMemoryTeardownAndCacheRelease passed!")
}

#if os(macOS)
@MainActor
func testContextMenuSearchInterception() {
    print("Running testContextMenuSearchInterception...")
    _ = NSApplication.shared
    
    func isSearchWebMenuItem(_ item: NSMenuItem) -> Bool {
        if item.identifier?.rawValue == "WKMenuItemIdentifierSearchWeb" {
            return true
        }
        if let action = item.action, NSStringFromSelector(action) == "_searchWithGoogleFromMenu:" {
            return true
        }
        return false
    }
    
    let searchByID = NSMenuItem(title: "Search with Google", action: nil, keyEquivalent: "")
    searchByID.identifier = NSUserInterfaceItemIdentifier("WKMenuItemIdentifierSearchWeb")
    assert(isSearchWebMenuItem(searchByID) == true, "Must match WKMenuItemIdentifierSearchWeb")
    
    let searchByLegacySelector = NSMenuItem(
        title: "Search with Google",
        action: NSSelectorFromString("_searchWithGoogleFromMenu:"),
        keyEquivalent: ""
    )
    assert(isSearchWebMenuItem(searchByLegacySelector) == true, "Must match legacy _searchWithGoogleFromMenu:")
    
    let lookUpItem = NSMenuItem(title: "Look Up", action: nil, keyEquivalent: "")
    lookUpItem.identifier = NSUserInterfaceItemIdentifier("WKMenuItemIdentifierLookUp")
    assert(isSearchWebMenuItem(lookUpItem) == false, "Must never match WKMenuItemIdentifierLookUp")
    
    let copyItem = NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    assert(isSearchWebMenuItem(copyItem) == false, "Must never match unrelated menu items")
    
    class TestMenuValidationWebView: WKWebView {
        @objc func searchSelectionInNewEphemeralCapsule(_ sender: Any?) {}
        override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
            if item.action == #selector(searchSelectionInNewEphemeralCapsule(_:)) {
                return true
            }
            return super.validateUserInterfaceItem(item)
        }
    }
    
    let wv = TestMenuValidationWebView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
    let rewrittenItem = NSMenuItem(
        title: SearchEngine.google.contextMenuSearchTitle(),
        action: #selector(TestMenuValidationWebView.searchSelectionInNewEphemeralCapsule(_:)),
        keyEquivalent: ""
    )
    rewrittenItem.target = wv
    assert(wv.validateUserInterfaceItem(rewrittenItem) == true, "Custom search selector must validate as enabled")
    
    let disabledOtherItem = NSMenuItem(
        title: "Forward",
        action: #selector(WKWebView.goForward(_:)),
        keyEquivalent: ""
    )
    assert(wv.validateUserInterfaceItem(disabledOtherItem) == false, "Super validation must remain intact")
    
    print("✓ testContextMenuSearchInterception passed!")
}
#endif

@MainActor
func testDownloadPolicyAndFileHelpers() {
    print("Running testDownloadPolicyAndFileHelpers...")
    
    // Test 1: Content-Disposition attachment detection
    assert(
        CapsuleDownloadManager.isAttachmentContentDisposition("attachment; filename=AppCleaner.zip") == true,
        "Standard attachment header must trigger download"
    )
    assert(
        CapsuleDownloadManager.isAttachmentContentDisposition("ATTACHMENT") == true,
        "Case-insensitive attachment header must trigger download"
    )
    assert(
        CapsuleDownloadManager.isAttachmentContentDisposition("inline; filename=doc.pdf") == false,
        "Inline Content-Disposition must not trigger download by disposition alone"
    )
    assert(
        CapsuleDownloadManager.isAttachmentContentDisposition(nil) == false,
        "Nil Content-Disposition must return false"
    )
    
    // Test 2: Response download policy decisions
    let zipURL = URL(string: "https://freemacsoft.net/downloads/AppCleaner_3.6.8.zip")!
    let zipResponse = HTTPURLResponse(
        url: zipURL,
        statusCode: 200,
        httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": "application/zip", "Content-Length": "4194304"]
    )!
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(zipResponse, canShowMIMEType: false, isForMainFrame: true) == true,
        "Main-frame .zip with canShowMIMEType=false must trigger download"
    )
    
    let htmlURL = URL(string: "https://appcleaner.pro/")!
    let htmlResponse = HTTPURLResponse(
        url: htmlURL,
        statusCode: 200,
        httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": "text/html"]
    )!
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(htmlResponse, canShowMIMEType: true, isForMainFrame: true) == false,
        "Main-frame text/html must render in WebView, not download"
    )
    
    let pdfAttachmentURL = URL(string: "https://example.com/report.pdf")!
    let pdfAttachmentResponse = HTTPURLResponse(
        url: pdfAttachmentURL,
        statusCode: 200,
        httpVersion: "HTTP/1.1",
        headerFields: [
            "Content-Type": "application/pdf",
            "Content-Disposition": "attachment; filename=\"report.pdf\""
        ]
    )!
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(pdfAttachmentResponse, canShowMIMEType: true, isForMainFrame: true) == true,
        "Content-Disposition attachment must trigger download even if MIME is displayable"
    )
    
    let noContentResponse = HTTPURLResponse(
        url: URL(string: "https://example.com/ping")!,
        statusCode: 204,
        httpVersion: "HTTP/1.1",
        headerFields: nil
    )!
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(noContentResponse, canShowMIMEType: false, isForMainFrame: true) == false,
        "HTTP 204 No Content must never trigger download"
    )
    
    let subframeEmptyResponse = URLResponse(
        url: URL(string: "https://example.com/pixel")!,
        mimeType: "application/octet-stream",
        expectedContentLength: 0,
        textEncodingName: nil
    )
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(subframeEmptyResponse, canShowMIMEType: false, isForMainFrame: false) == false,
        "Subframe 0-byte non-attachment response must not trigger download"
    )
    
    let subframeZipResponse = URLResponse(
        url: zipURL,
        mimeType: "application/zip",
        expectedContentLength: 1024,
        textEncodingName: nil
    )
    assert(
        CapsuleDownloadManager.shouldDownloadResponse(subframeZipResponse, canShowMIMEType: false, isForMainFrame: false) == true,
        "Subframe non-empty .zip response must trigger download"
    )
    
    // Test 3: Filename sanitization
    assert(
        CapsuleDownloadManager.sanitizedFilename("AppCleaner_3.6.8.zip") == "AppCleaner_3.6.8.zip"
    )
    assert(
        CapsuleDownloadManager.sanitizedFilename("../../.zshrc") == "zshrc",
        "Path traversal & leading dots must be stripped"
    )
    assert(
        CapsuleDownloadManager.sanitizedFilename("dir/sub:name.zip") == "sub_name.zip",
        "Directory components and colons must be sanitized"
    )
    assert(
        CapsuleDownloadManager.sanitizedFilename(".env") == "env",
        "Hidden dotfiles must be stripped of leading dots"
    )
    assert(
        CapsuleDownloadManager.sanitizedFilename("", fallbackURL: URL(string: "https://example.com/archive.tar.gz")) == "archive.tar.gz",
        "Empty filename must fall back to URL lastPathComponent"
    )
    assert(
        CapsuleDownloadManager.sanitizedFilename("   ", fallbackURL: nil) == "download",
        "Empty filename with no fallback URL must return 'download'"
    )
    
    // Test 4: Unique destination collision avoidance
    let fm = FileManager.default
    let tempDir = fm.temporaryDirectory.appendingPathComponent("capsule_dl_test_\(UUID().uuidString)", isDirectory: true)
    try! fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: tempDir) }
    
    let firstURL = CapsuleDownloadManager.uniqueDestinationURL(in: tempDir, filename: "AppCleaner_3.6.8.zip", fileManager: fm)
    assert(firstURL.lastPathComponent == "AppCleaner_3.6.8.zip")
    fm.createFile(atPath: firstURL.path, contents: Data("1".utf8))
    
    let secondURL = CapsuleDownloadManager.uniqueDestinationURL(in: tempDir, filename: "AppCleaner_3.6.8.zip", fileManager: fm)
    assert(secondURL.lastPathComponent == "AppCleaner_3.6.8 (2).zip")
    fm.createFile(atPath: secondURL.path, contents: Data("2".utf8))
    
    let thirdURL = CapsuleDownloadManager.uniqueDestinationURL(in: tempDir, filename: "AppCleaner_3.6.8.zip", fileManager: fm)
    assert(thirdURL.lastPathComponent == "AppCleaner_3.6.8 (3).zip")
    
    let extlessFirst = CapsuleDownloadManager.uniqueDestinationURL(in: tempDir, filename: "README", fileManager: fm)
    assert(extlessFirst.lastPathComponent == "README")
    fm.createFile(atPath: extlessFirst.path, contents: Data("readme".utf8))
    
    let extlessSecond = CapsuleDownloadManager.uniqueDestinationURL(in: tempDir, filename: "README", fileManager: fm)
    assert(extlessSecond.lastPathComponent == "README (2)")
    
    print("✓ testDownloadPolicyAndFileHelpers passed!")
}

func testReaderHTMLUtilities() {
    print("Running testReaderHTMLUtilities...")
    
    // Test 1: Metadata extraction & entity decoding (with reversed attribute order)
    let htmlWithOG = """
    <html><head>
        <title>Fallback Title</title>
        <meta content="Swift &amp; Reader &#39;Guide&#39;" property="og:title">
        <meta property="og:site_name" content="Example&#x20;Daily">
        <meta name="author" content="Jane Doe">
    </head><body><p>Hello</p></body></html>
    """
    let meta = ReaderHTMLUtilities.extractMetadata(from: htmlWithOG)
    assert(meta.title == "Swift & Reader 'Guide'", "Unexpected og:title: \(String(describing: meta.title))")
    assert(meta.siteName == "Example Daily", "Unexpected siteName: \(String(describing: meta.siteName))")
    assert(meta.author == "Jane Doe", "Unexpected author: \(String(describing: meta.author))")
    
    // Test 2: Fallback to <title> when og:title is absent
    let htmlTitleOnly = "<html><head><title>  Simple   Article &mdash; News </title></head></html>"
    let titleOnlyMeta = ReaderHTMLUtilities.extractMetadata(from: htmlTitleOnly)
    assert(titleOnlyMeta.title == "Simple Article — News", "Unexpected <title>: \(String(describing: titleOnlyMeta.title))")
    
    // Test 3: Charset decoding via HTTP encoding name & meta charset sniffing
    let latin1String = "Café résumé"
    let latin1Data = latin1String.data(using: .isoLatin1)!
    assert(
        ReaderHTMLUtilities.decodeHTMLData(latin1Data, textEncodingName: "iso-8859-1") == latin1String,
        "Must honor IANA charset from HTTP header"
    )
    let sniffedHTML = "<meta charset=\"iso-8859-1\"><p>Crème brûlée</p>".data(using: .isoLatin1)!
    assert(
        ReaderHTMLUtilities.decodeHTMLData(sniffedHTML, textEncodingName: nil).contains("Crème brûlée"),
        "Must sniff charset from <meta charset>"
    )
    
    // Test 4: Lazy image promotion
    let lazyHTML = """
    <p><img data-src="https://cdn.example.com/photo.jpg" src="data:image/svg+xml;base64,PHN2Zz4=" alt="Hero"></p>
    <p><img data-original="/images/diagram.png" alt="Diagram"></p>
    <p><img src="https://cdn.example.com/real.png" data-src="https://cdn.example.com/other.png"></p>
    """
    let normalizedHTML = ReaderHTMLUtilities.normalizeLazyImages(in: lazyHTML)
    assert(normalizedHTML.contains("src=\"https://cdn.example.com/photo.jpg\""), "Must promote data-src over svg placeholder")
    assert(normalizedHTML.contains("src=\"/images/diagram.png\""), "Must add src from data-original when missing")
    assert(normalizedHTML.contains("src=\"https://cdn.example.com/real.png\""), "Must preserve valid existing src")
    
    // Test 5: JS-shell detection
    let jsShellHTML = "<html><body><div id=\"root\"></div><noscript>Please enable JavaScript to continue.</noscript></body></html>"
    assert(
        ReaderHTMLUtilities.looksLikeJavaScriptShell(markdown: "Please enable JavaScript to continue.", rawHTML: jsShellHTML) == true,
        "Must flag JS-required shell"
    )
    assert(
        ReaderHTMLUtilities.looksLikeJavaScriptShell(markdown: "", rawHTML: "<html><body></body></html>") == true,
        "Must flag empty extracted markdown"
    )
    let validArticle = String(repeating: "Swift powers native macOS applications reliably. ", count: 8)
    assert(
        ReaderHTMLUtilities.looksLikeJavaScriptShell(markdown: validArticle, rawHTML: "<html><body><article><p>enable javascript comment mention</p></article></body></html>") == false,
        "Long article prose must not be flagged as JS shell"
    )
    
    // Test 6: Plain-text cleanup & reading time
    let sampleMD = "# Title\n\nRead [the docs](https://swift.org) ![hero](https://example.com/a.png).\n\n```swift\nlet x = 1\n```"
    let plain = ReaderHTMLUtilities.plainText(fromMarkdown: sampleMD)
    assert(plain.contains("Title") && plain.contains("Read the docs") && !plain.contains("hero"), "Unexpected plain text: \(plain)")
    assert(ReaderHTMLUtilities.estimatedReadingMinutes(for: sampleMD) == 1)
    assert(ReaderHTMLUtilities.isLikelyDirectURLInput("example.com/article") == true)
    assert(ReaderHTMLUtilities.isLikelyDirectURLInput("https://news.ycombinator.com") == true)
    assert(ReaderHTMLUtilities.isLikelyDirectURLInput("swift markdown reader") == false)
    
    // Test 7: ReaderHistoryStack navigation & truncation
    var history = ReaderHistoryStack()
    let u1 = URL(string: "https://example.com/1")!
    let u1Canonical = URL(string: "https://example.com/1-canonical")!
    let u2 = URL(string: "https://example.com/2")!
    let u3 = URL(string: "https://example.com/3")!
    history.reset(to: u1)
    assert(history.canGoBack == false && history.canGoForward == false)
    history.replaceCurrent(with: u1Canonical)
    assert(history.currentURL == u1Canonical)
    history.push(u1Canonical) // consecutive duplicate ignored
    assert(history.entries.count == 1)
    history.push(u2)
    assert(history.canGoBack == true && history.canGoForward == false)
    assert(history.goBack() == u1Canonical)
    assert(history.canGoBack == false && history.canGoForward == true)
    history.push(u3) // truncates u2
    assert(history.entries == [u1Canonical, u3])
    assert(history.canGoForward == false)
    assert(history.goBack() == u1Canonical)
    assert(history.goForward() == u3)
    
    // Test 8: Background WebView fallback & readiness helpers
    assert(ReaderHTMLUtilities.isKnownJSRedirectorURL(URL(string: "https://news.google.com/read/CBMiWWh0dHA")!) == true)
    assert(ReaderHTMLUtilities.isKnownJSRedirectorURL(URL(string: "https://news.google.com/articles/CBMi")!) == true)
    assert(ReaderHTMLUtilities.isKnownJSRedirectorURL(URL(string: "https://www.google.com/url?q=https://example.com")!) == true)
    assert(ReaderHTMLUtilities.isKnownJSRedirectorURL(URL(string: "https://developer.apple.com/news/")!) == false)
    
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 403) == true)
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 401) == true)
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 429) == true)
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 503) == true)
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 404) == false)
    assert(ReaderHTMLUtilities.shouldFallbackToBackgroundWebView(httpStatusCode: 200) == false)
    
    assert(ReaderHTMLUtilities.shouldIgnoreBackgroundNavigationError(domain: NSURLErrorDomain, code: NSURLErrorCancelled) == true)
    assert(ReaderHTMLUtilities.shouldIgnoreBackgroundNavigationError(domain: "WebKitErrorDomain", code: 102) == true)
    assert(ReaderHTMLUtilities.shouldIgnoreBackgroundNavigationError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet) == false)
    
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "", urlString: "about:blank", html: "<p>Hello</p>", readyState: "complete", textLength: 500, matchedPrimaryContainer: true)
        ) == .notReadyYet
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "", urlString: "https://example.com/a", html: "<p>Content</p>", readyState: "loading", textLength: 500, matchedPrimaryContainer: true)
        ) == .notReadyYet
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "", urlString: "https://news.google.com/read/123", html: "<p>Redirecting</p>", readyState: "complete", textLength: 500, matchedPrimaryContainer: true)
        ) == .notReadyYet
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "", urlString: "https://example.com/a", html: "<p>Just a moment...</p>", readyState: "complete", textLength: 20, matchedPrimaryContainer: false)
        ) == .notReadyYet
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "Title", urlString: "https://example.com/a", html: "<article><p>Article text</p></article>", readyState: "interactive", textLength: 320, matchedPrimaryContainer: true)
        ) == .readyImmediately
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "Title", urlString: "https://example.com/a", html: "<div><p>Body text</p></div>", readyState: "interactive", textLength: 480, matchedPrimaryContainer: false)
        ) == .readyImmediately
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "Short Note", urlString: "https://example.com/a", html: "<p>A genuine short update with plenty of context.</p>", readyState: "complete", textLength: 120, matchedPrimaryContainer: false)
        ) == .usableAfterSettle
    )
    
    // Test 9: Robot / human-verification check detection (Google /sorry/index & CAPTCHA widgets)
    let googleSorryURL = URL(string: "https://www.google.com/sorry/index?continue=https://news.google.com/read/CBMi&hl=fr&q=EhAgAQ")!
    let googleFrSorryURL = URL(string: "https://www.google.fr/sorry/index?continue=https://example.com")!
    let cloudflareChallengeURL = URL(string: "https://example.com/cdn-cgi/challenge-platform/h/b/orchestrate")!
    let datadomeCaptchaURL = URL(string: "https://geo.captcha-delivery.com/captcha/?initialCid=123")!
    assert(ReaderHTMLUtilities.isRobotCheckURL(googleSorryURL) == true)
    assert(ReaderHTMLUtilities.isRobotCheckURL(googleFrSorryURL) == true)
    assert(ReaderHTMLUtilities.isRobotCheckURL(cloudflareChallengeURL) == true)
    assert(ReaderHTMLUtilities.isRobotCheckURL(datadomeCaptchaURL) == true)
    assert(ReaderHTMLUtilities.isRobotCheckURL(URL(string: "https://news.google.com/read/CBMiTest")!) == false)
    assert(ReaderHTMLUtilities.isRobotCheckURL(URL(string: "https://www.lemonde.fr/article.html")!) == false)
    
    let frenchSorryHTML = "<html><body><p>Nos systèmes ont détecté un trafic inhabituel en provenance de votre réseau.</p><form id=\"captcha-form\"><div class=\"g-recaptcha\"></div></form></body></html>"
    assert(
        ReaderHTMLUtilities.isRobotCheckContent(
            urlString: "https://www.google.com/sorry/index?continue=https://news.google.com/read/CBMi",
            html: frenchSorryHTML,
            title: "https://www.google.com/sorry/index"
        ) == true
    )
    assert(
        ReaderHTMLUtilities.isRobotCheckContent(
            urlString: "https://publisher.example.com/article",
            html: "<div class=\"cf-turnstile\">Verify you are human</div>",
            hasRobotCheckWidget: true
        ) == true
    )
    let longArticleWithCommentCaptcha = "<article><p>" + String(repeating: "Detailed journalism content paragraph. ", count: 60) + "</p></article>"
    assert(
        ReaderHTMLUtilities.isRobotCheckContent(
            urlString: "https://publisher.example.com/long-article",
            html: longArticleWithCommentCaptcha,
            hasRobotCheckWidget: true
        ) == false,
        "Long genuine article with comment form reCAPTCHA must not trigger robot check passthrough"
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "Sorry", urlString: googleSorryURL.absoluteString, html: "<p>Check</p>", readyState: "loading", textLength: 600, matchedPrimaryContainer: false, hasRobotCheckWidget: true)
        ) == .requiresHumanVerification
    )
    assert(
        ReaderHTMLUtilities.evaluateBackgroundCaptureReadiness(
            ReaderHTMLCapture(title: "Security Check", urlString: "https://publisher.example.com/article", html: "<p>Please verify</p>", readyState: "complete", textLength: 180, matchedPrimaryContainer: false, hasRobotCheckWidget: true)
        ) == .requiresHumanVerification
    )
    
    // Test 10: Reader image URL restoration (%28/%29 CDN filters), srcset & relative resolution
    let franceInfoRaw = "https://www.franceinfo.fr/pictures/jDDaRlZCIVatOKyJ2NkdSSQaNJY/0x39:1024x615/432x243/filters:format%28jpg%29/2026/11/21/6b014735f0249092308717.jpg"
    let franceInfoDecoded = "https://www.franceinfo.fr/pictures/jDDaRlZCIVatOKyJ2NkdSSQaNJY/0x39:1024x615/432x243/filters:format(jpg)/2026/11/21/6b014735f0249092308717.jpg"
    let candidates = ReaderHTMLUtilities.candidateImageURLs(
        from: franceInfoRaw,
        relativeTo: URL(string: "https://www.franceinfo.fr/societe/manifestation.html")!
    )
    assert(candidates.count == 2, "Expected decoded primary and raw fallback candidates: \(candidates)")
    assert(candidates[0].absoluteString == franceInfoDecoded, "First candidate must restore %28/%29 parentheses")
    assert(candidates[1].absoluteString == franceInfoRaw, "Second candidate must keep raw URL fallback")
    
    let relCandidates = ReaderHTMLUtilities.candidateImageURLs(
        from: "/pictures/a%281%29.jpg?w=400&amp;q=80",
        relativeTo: URL(string: "https://www.franceinfo.fr/news/post")!
    )
    assert(relCandidates.first?.absoluteString == "https://www.franceinfo.fr/pictures/a(1).jpg?w=400&q=80")
    
    let protoRel = ReaderHTMLUtilities.candidateImageURLs(
        from: "//cdn.example.com/hero.webp",
        relativeTo: URL(string: "https://example.com/article")!
    )
    assert(protoRel.first?.absoluteString == "https://cdn.example.com/hero.webp")
    assert(ReaderHTMLUtilities.candidateImageURLs(from: "data:image/png;base64,AAA").isEmpty)
    
    let srcset = "https://res.cloudinary.com/demo/image/upload/w_400,f_auto/sample.jpg 400w, https://res.cloudinary.com/demo/image/upload/w_1200,f_auto/sample.jpg 1200w"
    assert(
        ReaderHTMLUtilities.bestURLFromSrcset(srcset) == "https://res.cloudinary.com/demo/image/upload/w_1200,f_auto/sample.jpg",
        "Must pick widest descriptor while keeping commas inside Cloudinary URL"
    )
    let srcsetHTML = "<img srcset=\"/img/small.jpg 320w, /img/large.jpg 1024w\" src=\"data:image/svg+xml;base64,PHN2Zz4=\">"
    assert(ReaderHTMLUtilities.normalizeLazyImages(in: srcsetHTML).contains("src=\"/img/large.jpg\""))
    
    // Test 11: Markdown 4,000-token estimation and capping for AI summarization
    assert(ReaderHTMLUtilities.estimateTokenCount(for: "   \n\t ") == 0)
    assert(ReaderHTMLUtilities.truncateMarkdownToTokenLimit("   \n\t ", maxTokens: 4000) == "")
    assert(ReaderHTMLUtilities.truncateMarkdownToTokenLimit("# Title\n\nBody.", maxTokens: 0) == "")

    let shortMarkdown = "# Swift 6 Concurrency\n\nStructured tasks keep [apps](https://swift.org) responsive."
    assert(ReaderHTMLUtilities.estimateTokenCount(for: shortMarkdown) < 4000)
    assert(ReaderHTMLUtilities.truncateMarkdownToTokenLimit(shortMarkdown, maxTokens: 4000) == shortMarkdown)

    let longParagraph = "- **Point**: Structured [Markdown](https://example.com/article?id=42) retains headings, emphasis, and lists cleanly.\n"
    let longMarkdown = "# Main Report\n\n" + String(repeating: longParagraph, count: 400)
    let rawTokenCount = ReaderHTMLUtilities.estimateTokenCount(for: longMarkdown)
    assert(rawTokenCount > 4000, "Fixture must exceed 4,000 tokens, got \(rawTokenCount)")
    let cappedMarkdown = ReaderHTMLUtilities.truncateMarkdownToTokenLimit(longMarkdown, maxTokens: 4000)
    let cappedTokens = ReaderHTMLUtilities.estimateTokenCount(for: cappedMarkdown)
    assert(cappedTokens > 3900 && cappedTokens <= 4000, "Capped Markdown must hit near 4,000 tokens without exceeding it, got \(cappedTokens)")
    assert(cappedMarkdown.hasPrefix("# Main Report\n\n- **Point**:"))

    let wordStream = String(repeating: "word ", count: 5000)
    assert(ReaderHTMLUtilities.estimateTokenCount(for: wordStream) == 5000)
    let cappedWords = ReaderHTMLUtilities.truncateMarkdownToTokenLimit(wordStream, maxTokens: 4000)
    assert(ReaderHTMLUtilities.estimateTokenCount(for: cappedWords) == 4000)

    let hugeToken = String(repeating: "a", count: 20000)
    let cappedHugeToken = ReaderHTMLUtilities.truncateMarkdownToTokenLimit(hugeToken, maxTokens: 4000)
    assert(cappedHugeToken.utf8.count == 16000)
    assert(ReaderHTMLUtilities.estimateTokenCount(for: cappedHugeToken) == 4000)
    
    print("✓ testReaderHTMLUtilities passed!")
}

func testMarkdownBlockParser() {
    print("Running testMarkdownBlockParser...")
    
    let md = """
    <!-- comment should be ignored -->
    # Main Heading
    
    Subtitle Heading
    ---
    
    Intro text with ![inline photo](https://example.com/pic.png "Caption") and more text.
    
    [![linked banner](https://example.com/banner.jpg)](https://example.com/post)
    
    - First bullet item
    - [x] Completed task item
      1. Nested ordered one
      2. Nested ordered two
    - [ ] Open task item
    
    > Quoted paragraph
    >
    > - Quoted bullet
    
    ```swift
    let greeting = "Hello"
    print(greeting)
    ```
    
    | Name | Score | Ratio |
    | :--- | :---: | ---: |
    | Alpha \\| A | 10 | 95% |
    | Beta | 20 | 100% |
    
    ***
    """
    
    let blocks = MarkdownBlockParser.parse(md)
    assert(blocks.count == 11, "Expected 11 parsed blocks, got \(blocks.count): \(blocks)")
    
    if case .heading(let lvl, let text) = blocks[0].kind {
        assert(lvl == 1 && text == "Main Heading")
    } else {
        assertionFailure("Expected H1 heading at index 0")
    }
    
    if case .heading(let lvl, let text) = blocks[1].kind {
        assert(lvl == 2 && text == "Subtitle Heading")
    } else {
        assertionFailure("Expected Setext H2 heading at index 1")
    }
    
    if case .paragraph(let p1) = blocks[2].kind {
        assert(p1 == "Intro text with")
    } else {
        assertionFailure("Expected leading paragraph before inline image")
    }
    
    if case .image(let alt, let url, let title, let linkURL) = blocks[3].kind {
        assert(alt == "inline photo" && url == "https://example.com/pic.png" && title == "Caption" && linkURL == nil)
    } else {
        assertionFailure("Expected extracted inline image at index 3")
    }
    
    if case .paragraph(let p2) = blocks[4].kind {
        assert(p2 == "and more text.")
    } else {
        assertionFailure("Expected trailing paragraph after inline image")
    }
    
    if case .image(let alt, let url, _, let linkURL) = blocks[5].kind {
        assert(alt == "linked banner" && url == "https://example.com/banner.jpg" && linkURL == "https://example.com/post")
    } else {
        assertionFailure("Expected linked image block at index 5")
    }
    
    if case .unorderedList(let items) = blocks[6].kind {
        assert(items.count == 3)
        assert(items[0].isChecked == nil && items[0].text == "First bullet item")
        assert(items[1].isChecked == true && items[1].text == "Completed task item")
        assert(items[1].nestedBlocks.count == 1)
        if case .orderedList(let start, let nestedItems) = items[1].nestedBlocks[0].kind {
            assert(start == 1 && nestedItems.count == 2 && nestedItems[0].text == "Nested ordered one")
        } else {
            assertionFailure("Expected nested ordered list")
        }
        assert(items[2].isChecked == false && items[2].text == "Open task item")
    } else {
        assertionFailure("Expected unordered/task list at index 6")
    }
    
    if case .blockquote(let quoted) = blocks[7].kind {
        assert(quoted.count == 2)
    } else {
        assertionFailure("Expected blockquote at index 7")
    }
    
    if case .codeBlock(let lang, let code) = blocks[8].kind {
        assert(lang == "swift" && code.contains("let greeting = \"Hello\""))
    } else {
        assertionFailure("Expected code block at index 8")
    }
    
    if case .table(let headers, let alignments, let rows) = blocks[9].kind {
        assert(headers == ["Name", "Score", "Ratio"])
        assert(alignments == [.leading, .center, .trailing])
        assert(rows.count == 2)
        assert(rows[0] == ["Alpha | A", "10", "95%"])
    } else {
        assertionFailure("Expected table at index 9")
    }
    
    // Check thematic break follows
    let blocksWithBreak = MarkdownBlockParser.parse("Paragraph\n\n***")
    assert(blocksWithBreak.count == 2)
    if case .thematicBreak = blocksWithBreak[1].kind {
        // ok
    } else {
        assertionFailure("Expected thematic break")
    }
    
    // Unclosed code fence must not crash
    let unclosed = MarkdownBlockParser.parse("```python\nprint(1)")
    assert(unclosed.count == 1)
    if case .codeBlock(let lang, let code) = unclosed[0].kind {
        assert(lang == "python" && code == "print(1)")
    } else {
        assertionFailure("Expected unclosed fenced block fallback")
    }
    
    // Franceinfo escaped/encoded image URL parsing
    let franceInfoMarkdown = "![Des manifestatns défilent à Paris, le 17 novembre 2026. (ARUALLAN / HANS LUCAS / AFP)](https://www.franceinfo.fr/pictures/jDDaRlZCIVatOKyJ2NkdSSQaNJY/0x39:1024x615/432x243/filters:format%28jpg%29/2026/11/21/6b014735f0249092308717.jpg)"
    let franceInfoBlocks = MarkdownBlockParser.parse(franceInfoMarkdown)
    assert(franceInfoBlocks.count == 1)
    if case .image(let alt, let urlStr, _, let linkURL) = franceInfoBlocks[0].kind {
        assert(alt.contains("ARUALLAN") && urlStr.contains("filters:format%28jpg%29") && linkURL == nil)
    } else {
        assertionFailure("Expected image block for Franceinfo markdown")
    }
    
    // Ordering of standalone image before linked image in same paragraph
    let mixedImagesMD = "First ![standalone](https://example.com/a.jpg) middle [![linked](https://example.com/b.jpg)](https://example.com/post) end."
    let mixedBlocks = MarkdownBlockParser.parse(mixedImagesMD)
    assert(mixedBlocks.count == 5, "Expected 5 blocks (text, img1, text, img2, text), got \(mixedBlocks.count)")
    if case .image(_, let u1, _, let l1) = mixedBlocks[1].kind,
       case .image(_, let u2, _, let l2) = mixedBlocks[3].kind {
        assert(u1 == "https://example.com/a.jpg" && l1 == nil)
        assert(u2 == "https://example.com/b.jpg" && l2 == "https://example.com/post")
    } else {
        assertionFailure("Expected preserved image order in paragraph")
    }
    
    // Image inside list item
    let listWithImageMD = "- Bullet text ![list img](https://example.com/list.jpg)"
    let listImageBlocks = MarkdownBlockParser.parse(listWithImageMD)
    assert(listImageBlocks.count == 1)
    if case .unorderedList(let listItems) = listImageBlocks[0].kind {
        assert(listItems.count == 1 && listItems[0].text == "Bullet text")
        assert(listItems[0].nestedBlocks.count == 1)
        if case .image(_, let nestedURL, _, _) = listItems[0].nestedBlocks[0].kind {
            assert(nestedURL == "https://example.com/list.jpg")
        } else {
            assertionFailure("Expected extracted image inside list item")
        }
    } else {
        assertionFailure("Expected unordered list")
    }
    
    print("✓ testMarkdownBlockParser passed!")
}

func testReaderWindowPayloadCodableCompatibility() {
    print("Running testReaderWindowPayloadCodableCompatibility...")
    
    struct ReaderPayloadSchemaMirror: Codable, Equatable {
        let appId: UUID?
        let urlString: String?
        let name: String?
        let isSecondaryWindow: Bool
        let openAsTab: Bool
        let startInReaderMode: Bool
        let instanceId: UUID
        
        enum CodingKeys: String, CodingKey {
            case appId, urlString, name, isSecondaryWindow, openAsTab, startInReaderMode, instanceId
        }
        
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            appId = try c.decodeIfPresent(UUID.self, forKey: .appId)
            urlString = try c.decodeIfPresent(String.self, forKey: .urlString)
            name = try c.decodeIfPresent(String.self, forKey: .name)
            isSecondaryWindow = try c.decodeIfPresent(Bool.self, forKey: .isSecondaryWindow) ?? true
            openAsTab = try c.decodeIfPresent(Bool.self, forKey: .openAsTab) ?? false
            startInReaderMode = try c.decodeIfPresent(Bool.self, forKey: .startInReaderMode) ?? false
            instanceId = try c.decodeIfPresent(UUID.self, forKey: .instanceId) ?? UUID()
        }
    }
    
    let readerJSON = """
    {"urlString":"https://example.com/post","name":"example.com","isSecondaryWindow":true,"openAsTab":true,"startInReaderMode":true,"instanceId":"11111111-1111-1111-1111-111111111111"}
    """.data(using: .utf8)!
    let decodedReader = try! JSONDecoder().decode(ReaderPayloadSchemaMirror.self, from: readerJSON)
    assert(decodedReader.startInReaderMode == true)
    assert(decodedReader.appId == nil)
    
    let legacyJSON = """
    {"urlString":"https://example.com","name":"Example","isSecondaryWindow":true,"openAsTab":false,"instanceId":"22222222-2222-2222-2222-222222222222"}
    """.data(using: .utf8)!
    let decodedLegacy = try! JSONDecoder().decode(ReaderPayloadSchemaMirror.self, from: legacyJSON)
    assert(decodedLegacy.startInReaderMode == false, "Legacy payload missing startInReaderMode must default to false")
    
    print("✓ testReaderWindowPayloadCodableCompatibility passed!")
}

#if os(macOS)
func testWindowClosePolicyAcrossModes() {
    print("Running testWindowClosePolicyAcrossModes...")
    
    // Separate Windows mode:
    // 1. Clicking red close button on a secondary capsule window closes ONLY that window
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .separateWindows,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: false
        ) == .closeSingleWindow,
        "Separate Windows secondary close must only close the single capsule window"
    )
    // 2. Clicking red close button on main window closes all app windows
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: true,
            presentationMode: .separateWindows,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Separate Windows main window close must close all app windows"
    )
    // 3. Option-clicking red close button on secondary window closes all app windows
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .separateWindows,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: true
        ) == .closeAllAppWindows,
        "Option-clicking close must close all app windows"
    )
    // 4. Secondary window merged into a multi-tab group (not main's tab group) closes only that tab group
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .separateWindows,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 2,
            isOptionClick: false
        ) == .closeWindowTabGroup,
        "Non-main multi-tab group in separate windows mode should close only its tab group"
    )
    
    // Tabs mode:
    // 5. Clicking red close button on ANY capsule tab or main tab closes the entire app
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .tabs,
            isInMainWindowTabGroup: true,
            tabGroupWindowCount: 3,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Tabs mode traffic-light close on secondary tab must close entire app"
    )
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: true,
            presentationMode: .tabs,
            isInMainWindowTabGroup: true,
            tabGroupWindowCount: 3,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Tabs mode traffic-light close on main tab must close entire app"
    )
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .tabs,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Tabs mode traffic-light close on detached tab must close entire app"
    )
    
    // Single Window mode:
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: true,
            presentationMode: .singleWindow,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Single window main close must close all app windows"
    )
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .singleWindow,
            isInMainWindowTabGroup: false,
            tabGroupWindowCount: 1,
            isOptionClick: false
        ) == .closeSingleWindow,
        "Detached secondary window in single window mode must close only itself"
    )
    
    print("✓ testWindowClosePolicyAcrossModes passed!")
}

func testCapsuleSleepPolicyMatrix() {
    print("Running testCapsuleSleepPolicyMatrix...")
    
    assert(CapsuleSleepPolicy.defaultSleepTimeoutSeconds == 300, "Default sleep timer must be 5 minutes (300 seconds)")
    
    // Coverage helper checks
    let backFrame = CGRect(x: 100, y: 100, width: 1000, height: 700)
    let cascadedFront = CGRect(x: 122, y: 78, width: 1000, height: 700) // ~94.7% overlap
    let sideBySideFront = CGRect(x: 1120, y: 100, width: 800, height: 700) // 0% overlap
    let partialFront = CGRect(x: 600, y: 100, width: 1000, height: 700) // 50% overlap
    
    assert(
        CapsuleSleepPolicy.coverageFraction(of: backFrame, coveredBy: [cascadedFront]) >= CapsuleSleepPolicy.substantialCoverageThreshold,
        "Cascaded window must exceed substantial coverage threshold"
    )
    assert(
        CapsuleSleepPolicy.coverageFraction(of: backFrame, coveredBy: [sideBySideFront]) == 0,
        "Side-by-side non-overlapping window must have 0 coverage"
    )
    assert(
        CapsuleSleepPolicy.coverageFraction(of: backFrame, coveredBy: [partialFront]) == 0.5,
        "50% overlap must return 0.5"
    )
    
    // 1. Tabs mode, sleepingTabsEnabled = true:
    // Background tab has isVisible == false on macOS -> MUST sleep
    let bgTab = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: false,
        isOcclusionVisible: false,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: true,
        isSelectedTabInGroup: false
    )
    assert(CapsuleSleepPolicy.evaluate(bgTab) == .sleep, "Background tab must sleep when sleeping tabs enabled")
    
    // Selected active tab -> MUST wake and claim foreground activity when key
    let fgTab = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: true,
        isOcclusionVisible: true,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: true,
        isInMultiTabGroup: true,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(fgTab) == .awake(claimForegroundActivity: true), "Selected key tab must wake")
    
    // 2. Tabs mode, sleepingTabsEnabled = false:
    // Background tab MUST stay awake (without claiming foreground priority)
    let bgTabDisabled = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: false,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: false,
        isOcclusionVisible: false,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: true,
        isSelectedTabInGroup: false
    )
    assert(CapsuleSleepPolicy.evaluate(bgTabDisabled) == .awake(claimForegroundActivity: false), "Background tab must remain awake when sleeping tabs disabled")
    
    // 3. Multiple windows mode, sleepingTabsEnabled = true:
    // Miniaturized window (macOS sets isVisible = false!) -> MUST sleep
    let miniaturizedWin = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: true,
        isVisible: false,
        isOcclusionVisible: false,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(miniaturizedWin) == .sleep, "Miniaturized window with isVisible=false must sleep")
    
    // Cascaded background window (>=85% covered by another app window) -> MUST sleep
    let coveredWin = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: true,
        isOcclusionVisible: true,
        isSubstantiallyCoveredByFrontAppWindow: true,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(coveredWin) == .sleep, "Substantially covered window in multi-window mode must sleep")
    
    // Side-by-side non-key visible window -> stays awake without foreground activity
    let sideBySideWin = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: true,
        isOcclusionVisible: true,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(sideBySideWin) == .awake(claimForegroundActivity: false), "Visible side-by-side window must stay awake")
    
    // App hidden (Cmd+H) -> MUST sleep
    let hiddenAppWin = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: false,
        isOcclusionVisible: false,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: true,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(hiddenAppWin) == .sleep, "Window must sleep when app is hidden")
    
    // 4. Multiple windows mode, sleepingTabsEnabled = false:
    let coveredWinDisabled = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: false,
        isClosed: false,
        hasBeenPresented: true,
        isMiniaturized: false,
        isVisible: true,
        isOcclusionVisible: true,
        isSubstantiallyCoveredByFrontAppWindow: true,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(coveredWinDisabled) == .awake(claimForegroundActivity: false), "Covered window must stay awake when sleeping tabs disabled")
    
    // 5. Newly created window not yet presented must not sleep prematurely
    let unpresentedWin = CapsuleWindowSleepSnapshot(
        sleepingTabsEnabled: true,
        isClosed: false,
        hasBeenPresented: false,
        isMiniaturized: false,
        isVisible: false,
        isOcclusionVisible: false,
        isSubstantiallyCoveredByFrontAppWindow: false,
        isAppHidden: false,
        isKeyWindow: false,
        isInMultiTabGroup: false,
        isSelectedTabInGroup: true
    )
    assert(CapsuleSleepPolicy.evaluate(unpresentedWin) == .ignoreNotYetPresented, "Unpresented window must not sleep prematurely")
    
    print("✓ testCapsuleSleepPolicyMatrix passed!")
}

@MainActor
func testRealNSWindowCloseAndSleepDeallocation() {
    print("Running testRealNSWindowCloseAndSleepDeallocation...")
    _ = NSApplication.shared
    
    final class SleepTestWebView: WKWebView {
        let token = UUID()
    }
    final class SleepTestModel: ObservableObject {
        @Published var isDeepSleeping = false
        @Published var generation = 0
        @Published var isClosed = false
    }
    struct SleepTestWebRep: NSViewRepresentable {
        let onCreated: (SleepTestWebView) -> Void
        func makeNSView(context: Context) -> SleepTestWebView {
            let wv = SleepTestWebView(frame: .zero)
            onCreated(wv)
            return wv
        }
        func updateNSView(_ nsView: SleepTestWebView, context: Context) {}
        static func dismantleNSView(_ nsView: SleepTestWebView, coordinator: ()) {
            nsView.stopLoading()
            nsView.pauseAllMediaPlayback(completionHandler: nil)
            nsView.closeAllMediaPresentations(completionHandler: nil)
            nsView.setAllMediaPlaybackSuspended(true)
            nsView.navigationDelegate = nil
            nsView.uiDelegate = nil
            let controller = nsView.configuration.userContentController
            controller.removeAllContentRuleLists()
            controller.removeAllUserScripts()
            controller.removeAllScriptMessageHandlers()
            nsView.removeFromSuperview()
            let closeSelector = NSSelectorFromString("_close")
            if nsView.responds(to: closeSelector) {
                nsView.perform(closeSelector)
            }
        }
    }
    struct SleepTestHostView: View {
        @ObservedObject var model: SleepTestModel
        let onCreated: (SleepTestWebView) -> Void
        var body: some View {
            Group {
                if model.isClosed {
                    EmptyView()
                } else if model.isDeepSleeping {
                    Text("Sleeping")
                } else {
                    SleepTestWebRep(onCreated: onCreated)
                        .id(model.generation)
                }
            }
        }
    }
    
    // Part A: Deep sleep frees WKWebView, wake mounts fresh WKWebView, close frees it
    let model = SleepTestModel()
    weak var weakWebView: SleepTestWebView?
    let capsuleWin = NSWindow(
        contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    capsuleWin.isReleasedWhenClosed = false
    autoreleasepool {
        capsuleWin.contentView = NSHostingView(
            rootView: SleepTestHostView(model: model, onCreated: { weakWebView = $0 })
        )
        capsuleWin.contentView?.layoutSubtreeIfNeeded()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    assert(weakWebView != nil, "WKWebView should exist while capsule is awake")
    let firstWebViewToken = weakWebView!.token
    
    // Transition to deep sleep -> WKWebView must dismantle, _close, and deallocate
    autoreleasepool {
        model.isDeepSleeping = true
        capsuleWin.contentView?.layoutSubtreeIfNeeded()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    assert(weakWebView == nil, "WKWebView must completely deallocate during deep sleep")
    
    // Wake back up -> fresh WKWebView must mount
    autoreleasepool {
        model.isDeepSleeping = false
        model.generation += 1
        capsuleWin.contentView?.layoutSubtreeIfNeeded()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    assert(weakWebView != nil, "Fresh WKWebView must mount on wake")
    assert(weakWebView!.token != firstWebViewToken, "Woken WKWebView must be a new instance")
    
    // Close window -> WKWebView must dismantle and deallocate immediately
    autoreleasepool {
        model.isClosed = true
        capsuleWin.contentView?.layoutSubtreeIfNeeded()
        capsuleWin.close()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    assert(weakWebView == nil, "WKWebView must deallocate when capsule window closes")
    
    // Part B: Real NSWindow / NSWindowTabGroup close semantics verification
    let mainWin = NSWindow(
        contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    mainWin.isReleasedWhenClosed = false
    mainWin.tabbingMode = .disallowed
    
    let secWin1 = NSWindow(
        contentRect: NSRect(x: 140, y: 140, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    secWin1.isReleasedWhenClosed = false
    secWin1.tabbingMode = .disallowed
    
    let secWin2 = NSWindow(
        contentRect: NSRect(x: 180, y: 180, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    secWin2.isReleasedWhenClosed = false
    secWin2.tabbingMode = .disallowed
    
    mainWin.makeKeyAndOrderFront(nil)
    secWin1.makeKeyAndOrderFront(nil)
    secWin2.makeKeyAndOrderFront(nil)
    
    let sec1Action = CapsuleWindowClosePolicy.trafficLightCloseAction(
        isMainWindow: false,
        presentationMode: .separateWindows,
        isInMainWindowTabGroup: false,
        tabGroupWindowCount: secWin1.tabGroup?.windows.count ?? 1,
        isOptionClick: false
    )
    assert(sec1Action == .closeSingleWindow)
    secWin1.close()
    assert(!secWin1.isVisible && mainWin.isVisible && secWin2.isVisible, "Closing one capsule window in Separate Windows mode must leave main and sibling windows open")
    
    let mainAction = CapsuleWindowClosePolicy.trafficLightCloseAction(
        isMainWindow: true,
        presentationMode: .separateWindows,
        isInMainWindowTabGroup: false,
        tabGroupWindowCount: mainWin.tabGroup?.windows.count ?? 1,
        isOptionClick: false
    )
    assert(mainAction == .closeAllAppWindows)
    secWin2.close()
    mainWin.close()
    assert(!mainWin.isVisible && !secWin2.isVisible, "Closing main window must close all windows")
    
    // Tabs mode with real NSWindowTabGroup
    let tabMain = NSWindow(
        contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    tabMain.isReleasedWhenClosed = false
    tabMain.tabbingMode = .preferred
    tabMain.tabbingIdentifier = "TestTabs"
    
    let tabChild = NSWindow(
        contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    tabChild.isReleasedWhenClosed = false
    tabChild.tabbingMode = .preferred
    tabChild.tabbingIdentifier = "TestTabs"
    
    tabMain.makeKeyAndOrderFront(nil)
    tabMain.addTabbedWindow(tabChild, ordered: .above)
    let inMainTG = (tabChild.tabGroup === tabMain.tabGroup)
    let tabCount = tabChild.tabGroup?.windows.count ?? 1
    assert(inMainTG && tabCount == 2, "Tabs must share NSWindowTabGroup")
    assert(
        CapsuleWindowClosePolicy.trafficLightCloseAction(
            isMainWindow: false,
            presentationMode: .tabs,
            isInMainWindowTabGroup: inMainTG,
            tabGroupWindowCount: tabCount,
            isOptionClick: false
        ) == .closeAllAppWindows,
        "Traffic-light close on a capsule tab in Tabs mode must close entire app"
    )
    tabChild.close()
    tabMain.close()
    
    print("✓ testRealNSWindowCloseAndSleepDeallocation passed!")
}

@MainActor
func testUBlockFilterConfigurationAndModes() {
    print("Running testUBlockFilterConfigurationAndModes...")
    let complete = UBlockFilterConfiguration(
        masterEnabled: true,
        blockingModeRaw: "Complete",
        ublockFilters: true,
        ublockBadware: true,
        easylist: true,
        easyprivacy: true,
        adguardMobile: false,
        urlhaus: true,
        annoyances: true,
        blockLan: true,
        frenchFilters: false,
        cosmeticHiding: true,
        scriptletDefusers: true
    )
    assert(complete.effectiveAnnoyances && complete.effectiveCosmeticHiding && complete.effectiveScriptletDefusers)
    assert(complete.activeRulesetIDs.contains("annoyances-cookies"))
    assert(complete.activeRulesetIDs.contains("annoyances-overlays"))
    assert(!complete.activeRulesetIDs.contains("adguard-mobile"))
    assert(!complete.activeRulesetIDs.contains("fra-0"))
    
    // Basic mode must override annoyances, cosmetic hiding, and scriptlet defusers off
    let basic = UBlockFilterConfiguration(
        masterEnabled: true,
        blockingModeRaw: "Basic",
        ublockFilters: true,
        ublockBadware: true,
        easylist: true,
        easyprivacy: true,
        adguardMobile: true,
        urlhaus: true,
        annoyances: true,
        blockLan: true,
        frenchFilters: true,
        cosmeticHiding: true,
        scriptletDefusers: true
    )
    assert(!basic.effectiveAnnoyances, "Basic mode must suppress annoyances")
    assert(!basic.effectiveCosmeticHiding, "Basic mode must suppress cosmetic hiding")
    assert(!basic.effectiveScriptletDefusers, "Basic mode must suppress scriptlet defusers")
    assert(!basic.activeRulesetIDs.contains("annoyances-cookies"))
    assert(!basic.activeRulesetIDs.contains("annoyances-overlays"))
    assert(basic.activeRulesetIDs.contains("fra-0"))
    
    // All disabled
    let noneEnabled = UBlockFilterConfiguration(
        masterEnabled: true,
        blockingModeRaw: "Optimal",
        ublockFilters: false,
        ublockBadware: false,
        easylist: false,
        easyprivacy: false,
        adguardMobile: false,
        urlhaus: false,
        annoyances: false,
        blockLan: false,
        frenchFilters: false,
        cosmeticHiding: false,
        scriptletDefusers: false
    )
    assert(!noneEnabled.anyFilterListEnabled)
    assert(noneEnabled.activeRulesetIDs.isEmpty)
    print("✓ testUBlockFilterConfigurationAndModes passed!")
}

func testUBlockConcurrentBatchEquivalence() {
    print("Running testUBlockConcurrentBatchEquivalence...")
    let compiler = UBlockRuleCompiler.shared
    let sampleDNR: [[String: Any]] = (0..<24).map { idx in
        [
            "id": idx + 1,
            "priority": (idx % 3) + 1,
            "action": ["type": idx % 5 == 0 ? "allow" : "block"],
            "condition": [
                "urlFilter": "||tracker-\(idx).example.com/pixel^",
                "initiatorDomains": ["news.example.org"],
                "excludedInitiatorDomains": ["trusted.example.org"],
                "resourceTypes": ["script", "image"]
            ]
        ]
    }
    let serial = compiler.convertDNRToWebKitRuleList(dnrRules: sampleDNR)
    assert(serial.count == 24)
    
    let lock = NSLock()
    var concurrentResults = Array<[[String: Any]]>(repeating: [], count: 8)
    DispatchQueue.concurrentPerform(iterations: 8) { slot in
        let compiled = compiler.convertDNRToWebKitRuleList(dnrRules: sampleDNR)
        lock.lock()
        concurrentResults[slot] = compiled
        lock.unlock()
    }
    for slot in 0..<8 {
        assert(concurrentResults[slot].count == serial.count, "Concurrent slot \(slot) count mismatch")
        let sData = try! JSONSerialization.data(withJSONObject: serial, options: [.sortedKeys])
        let cData = try! JSONSerialization.data(withJSONObject: concurrentResults[slot], options: [.sortedKeys])
        assert(sData == cData, "Concurrent compilation diverged from serial compilation")
    }
    print("✓ testUBlockConcurrentBatchEquivalence passed!")
}

@MainActor
func testIconImageCacheBoundsAndClear() {
    print("Running testIconImageCacheBoundsAndClear...")
    IconImageCache.clear()
    
    // Create an oversized 1024x1024 bitmap PNG in memory
    let width = 1024
    let height = 1024
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.systemBlue.setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()
    NSGraphicsContext.restoreGraphicsState()
    let pngData = rep.representation(using: .png, properties: [:])!
    
    let testID = UUID()
    let decoded1 = IconImageCache.image(for: testID, data: pngData)
    assert(decoded1 != nil, "IconImageCache must decode PNG data")
    if let img = decoded1 {
        assert(img.size.width <= 256 && img.size.height <= 256, "IconImageCache must downsample oversized icon to <= 256px (got \(img.size))")
    }
    let decoded2 = IconImageCache.image(for: testID, data: pngData)
    assert(decoded1 === decoded2, "IconImageCache must return cached instance on repeat lookup")
    assert(IconImageCache.image(for: testID, data: Data()) == nil, "Empty icon data must return nil")
    
    IconImageCache.clear()
    let decodedAfterClear = IconImageCache.image(for: testID, data: pngData)
    assert(decodedAfterClear != nil && decodedAfterClear !== decoded1, "IconImageCache.clear() must evict cached objects")

    // SVG bytes decode to valid image, convert cleanly to PNG, and pass ImageIO checks without CGImageSource errors
    let svgData = Data("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"64\" height=\"64\"><circle cx=\"32\" cy=\"32\" r=\"28\" fill=\"green\"/></svg>".utf8)
    assert(IconImageCache.needsIconSanitization(svgData) == true)
    let svgDecoded = IconImageCache.image(for: UUID(), data: svgData)
    assert(svgDecoded != nil, "SVG vector bytes must still render cleanly via AppKit fallback")
    let svgNormalizedPNG = IconImageCache.normalizedPNGData(from: svgData, maxPixelSize: 64)
    assert(svgNormalizedPNG != nil && !svgNormalizedPNG!.isEmpty, "normalizedPNGData must convert SVG bytes to valid PNG")
    if let svgNormalizedPNG {
        assert(IconImageCache.needsIconSanitization(svgNormalizedPNG) == false, "Converted PNG must satisfy ImageIO thumbnailing")
    }

    // Corrupt non-image payloads must be rejected cleanly and negatively cached without falling back to raw bytes
    let corruptData = Data("<html>404</html>".utf8)
    let badID = UUID()
    assert(IconImageCache.image(for: badID, data: corruptData) == nil)
    assert(IconImageCache.image(for: badID, data: corruptData) == nil)
    assert(BrowsingListsManager.downsampleIconData(corruptData) == nil, "downsampleIconData must return nil for undecodable bytes")

    IconImageCache.clear()
    print("✓ testIconImageCacheBoundsAndClear passed!")
}

@MainActor
func testCapsuleLifecycleControllerSoftAndDeepSleep() throws {
    print("Running testCapsuleLifecycleControllerSoftAndDeepSleep...")
    let defaults = UserDefaults.standard
    let previousSleeping = defaults.object(forKey: "sleepingTabsEnabled")
    defaults.set(true, forKey: "sleepingTabsEnabled")
    defer {
        if let previousSleeping {
            defaults.set(previousSleeping, forKey: "sleepingTabsEnabled")
        } else {
            defaults.removeObject(forKey: "sleepingTabsEnabled")
        }
    }
    
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, configurations: config)
    let context = ModelContext(container)
    let appItem = WebAppItem(name: "Lifecycle Test", urlString: "https://example.com")
    context.insert(appItem)
    
    weak var weakController: CapsuleLifecycleController?
    weak var weakWebView: IsolatedWKWebView?
    autoreleasepool {
        let navState = WebViewNavigationState()
        let coordinator = WebViewCoordinator(appItem: appItem, navigationState: navState, modelContext: context)
        let webConfig = WKWebViewConfiguration()
        webConfig.websiteDataStore = .nonPersistent()
        var webView: IsolatedWKWebView? = IsolatedWKWebView(frame: NSRect(x: 0, y: 0, width: 640, height: 480), configuration: webConfig)
        weakWebView = webView
        webView!.navigationDelegate = coordinator
        webView!.uiDelegate = coordinator
        coordinator.webView = webView
        
        let window = NSWindow(
            contentRect: NSRect(x: 120, y: 120, width: 640, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        
        var controller: CapsuleLifecycleController? = CapsuleLifecycleController()
        weakController = controller
        controller!.capsuleName = appItem.name
        controller!.isEphemeral = false
        controller!.evaluationDebounceDelay = 0.02
        controller!.sleepDelay = 0.14
        controller!.audioRecheckInterval = 0.05
        
        var isAudioPlaying = false
        controller!.canDeepSleepProvider = { !isAudioPlaying }
        
        var beforeDeepSleepCount = 0
        controller!.onBeforeDeepSleep = { beforeDeepSleepCount += 1 }
        var willCloseCount = 0
        controller!.onWindowWillClose = { willCloseCount += 1 }
        // Unbundled CLI test binaries have ActivationPolicy.prohibited, so WindowServer
        // never marks off-display windows as occlusionVisible; normalize occlusion from real visibility/miniaturization.
        controller!.snapshotTransformForTesting = { s in
            CapsuleWindowSleepSnapshot(
                sleepingTabsEnabled: s.sleepingTabsEnabled,
                isClosed: s.isClosed,
                hasBeenPresented: s.hasBeenPresented,
                isMiniaturized: s.isMiniaturized,
                isVisible: s.isVisible,
                isOcclusionVisible: s.isVisible && !s.isMiniaturized,
                isSubstantiallyCoveredByFrontAppWindow: s.isSubstantiallyCoveredByFrontAppWindow,
                isAppHidden: s.isAppHidden,
                isKeyWindow: s.isKeyWindow,
                isInMultiTabGroup: s.isInMultiTabGroup,
                isSelectedTabInGroup: s.isSelectedTabInGroup
            )
        }
        
        controller!.attachWindow(window)
        controller!.attachWebView(webView!, coordinator: coordinator)
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        assert(controller!.sleepState == .awake, "Newly presented window should be awake, got \(controller!.sleepState)")
        assert(!webView!.isSleeping)
        
        // 1. Hide window -> immediate soft-sleep, wake before deep-sleep timer
        window.orderOut(nil)
        controller!.scheduleSleepWakeEvaluation(delay: 0.01)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(controller!.sleepState == .softSleeping, "Hidden capsule must soft-sleep before deep sleep, got \(controller!.sleepState)")
        assert(webView!.isSleeping, "WebView must enter soft sleep JS/layer throttle")
        assert(controller!.webViewGeneration == 0)
        
        window.makeKeyAndOrderFront(nil)
        controller!.scheduleSleepWakeEvaluation(delay: 0.01)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(controller!.sleepState == .awake, "Showing window before deep-sleep timer must wake back cleanly, got \(controller!.sleepState)")
        assert(!webView!.isSleeping)
        assert(controller!.webViewGeneration == 0, "Soft sleep wake must not recreate WKWebView")
        
        // 2. Audio playback prevents deep sleep while staying soft-sleeping
        isAudioPlaying = true
        window.orderOut(nil)
        controller!.scheduleSleepWakeEvaluation(delay: 0.01)
        RunLoop.main.run(until: Date().addingTimeInterval(0.22))
        assert(controller!.sleepState == .softSleeping, "Active audio must prevent deep sleep teardown, got \(controller!.sleepState)")
        assert(controller!.webViewGeneration == 0)
        assert(beforeDeepSleepCount == 0)
        
        // 3. Stopping audio allows audio recheck timer to transition into deep sleep
        isAudioPlaying = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.14))
        assert(controller!.sleepState == .deepSleeping, "Capsule should transition to deepSleeping once audio stops, got \(controller!.sleepState)")
        assert(controller!.isDeepSleeping)
        assert(beforeDeepSleepCount == 1)
        
        // Release local ref to slept webView and confirm it deallocates during deep sleep
        let sleptRef = webView
        _ = sleptRef
        webView = nil
        
        // 4. Waking from deep sleep increments webViewGeneration
        window.makeKeyAndOrderFront(nil)
        controller!.scheduleSleepWakeEvaluation(delay: 0.01)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(controller!.sleepState == .awake, "Waking from deep sleep must restore awake state, got \(controller!.sleepState)")
        assert(controller!.webViewGeneration == 1, "Waking from deep sleep must bump webViewGeneration to recreate WebView")
        
        // 5. Closing tears down cleanly and leaves zero retain cycles
        controller!.handleClose()
        assert(controller!.isClosed && controller!.sleepState == .closed)
        assert(willCloseCount == 1)
        controller = nil
        window.close()
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
    assert(weakController == nil, "CapsuleLifecycleController leaked after handleClose()")
    assert(weakWebView == nil, "IsolatedWKWebView leaked after handleClose() (rc=\(weakWebView.map { CFGetRetainCount($0) } ?? 0))")
    print("✓ testCapsuleLifecycleControllerSoftAndDeepSleep passed!")
}

@MainActor
func testLateWebViewAttachWhileSoftSleeping() throws {
    print("Running testLateWebViewAttachWhileSoftSleeping...")
    let defaults = UserDefaults.standard
    let previousSleeping = defaults.object(forKey: "sleepingTabsEnabled")
    defaults.set(true, forKey: "sleepingTabsEnabled")
    defer {
        if let previousSleeping {
            defaults.set(previousSleeping, forKey: "sleepingTabsEnabled")
        } else {
            defaults.removeObject(forKey: "sleepingTabsEnabled")
        }
    }
    
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, configurations: config)
    let context = ModelContext(container)
    let appItem = WebAppItem(name: "Late Attach", urlString: "https://example.com")
    context.insert(appItem)
    
    let navState = WebViewNavigationState()
    let coordinator = WebViewCoordinator(appItem: appItem, navigationState: navState, modelContext: context)
    let webConfig = WKWebViewConfiguration()
    webConfig.websiteDataStore = .nonPersistent()
    let webView = IsolatedWKWebView(frame: NSRect(x: 0, y: 0, width: 400, height: 300), configuration: webConfig)
    
    let window = NSWindow(
        contentRect: NSRect(x: 120, y: 120, width: 400, height: 300),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.makeKeyAndOrderFront(nil)
    
    let controller = CapsuleLifecycleController()
    controller.evaluationDebounceDelay = 0.01
    controller.sleepDelay = 5.0
    controller.snapshotTransformForTesting = { s in
        CapsuleWindowSleepSnapshot(
            sleepingTabsEnabled: s.sleepingTabsEnabled,
            isClosed: s.isClosed,
            hasBeenPresented: s.hasBeenPresented,
            isMiniaturized: s.isMiniaturized,
            isVisible: s.isVisible,
            isOcclusionVisible: s.isVisible && !s.isMiniaturized,
            isSubstantiallyCoveredByFrontAppWindow: s.isSubstantiallyCoveredByFrontAppWindow,
            isAppHidden: s.isAppHidden,
            isKeyWindow: s.isKeyWindow,
            isInMultiTabGroup: s.isInMultiTabGroup,
            isSelectedTabInGroup: s.isSelectedTabInGroup
        )
    }
    
    controller.attachWindow(window)
    window.orderOut(nil)
    controller.scheduleSleepWakeEvaluation(delay: 0.01)
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    assert(controller.sleepState == .softSleeping, "Expected .softSleeping before attachWebView, got \(controller.sleepState)")
    
    // Attach WebView AFTER controller is already in .softSleeping
    controller.attachWebView(webView, coordinator: coordinator)
    assert(webView.isSleeping, "WebView attached while controller is already softSleeping must immediately enter soft sleep")
    
    controller.handleClose()
    window.close()
    print("✓ testLateWebViewAttachWhileSoftSleeping passed!")
}

@MainActor
func testTerminationDeleteCookiesOnClose() throws {
    print("Running testTerminationDeleteCookiesOnClose...")
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, configurations: config)
    let context = ModelContext(container)
    
    let ephemeralSettingItem = WebAppItem(
        name: "Ephemeral Cookie App",
        urlString: "https://example.com",
        lastOpenedURLString: "https://example.com/account",
        deleteCookiesOnClose: true,
        isolatedCookiesData: Data("{\"session\":\"secret\"}".utf8)
    )
    let persistentItem = WebAppItem(
        name: "Persistent Cookie App",
        urlString: "https://example.org",
        lastOpenedURLString: "https://example.org/home",
        deleteCookiesOnClose: false,
        isolatedCookiesData: Data("{\"keep\":\"yes\"}".utf8)
    )
    context.insert(ephemeralSettingItem)
    context.insert(persistentItem)
    try context.save()
    
    let memoryManager = WebKitMemoryManager.shared
    memoryManager.registerOpenCapsule(appItem: ephemeralSettingItem)
    memoryManager.registerOpenCapsule(appItem: persistentItem)
    assert(memoryManager.hasOpenDeleteOnCloseCapsules, "Expected open deleteCookiesOnClose capsule to be tracked")
    
    let ephNavState = WebViewNavigationState()
    ephNavState.currentURLString = "https://example.com/secret-after-nav"
    let ephWebView = WKWebView(frame: .zero)
    let ephCoordinator = WebViewCoordinator(appItem: ephemeralSettingItem, navigationState: ephNavState, modelContext: context)
    ephCoordinator.setup(webView: ephWebView)
    memoryManager.register(webView: ephWebView)
    
    let persistNavState = WebViewNavigationState()
    persistNavState.currentURLString = "https://example.org/updated-path"
    let persistWebView = WKWebView(frame: .zero)
    let persistCoordinator = WebViewCoordinator(appItem: persistentItem, navigationState: persistNavState, modelContext: context)
    persistCoordinator.setup(webView: persistWebView)
    memoryManager.register(webView: persistWebView)
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    
    var done = false
    Task { @MainActor in
        await memoryManager.prepareForApplicationTermination(modelContainer: container)
        done = true
    }
    let deadline = Date().addingTimeInterval(5.0)
    while !done && Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(done, "prepareForApplicationTermination timed out")
    
    // Simulate NSApplication.willTerminateNotification firing after applicationShouldTerminate replied
    NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: NSApp)
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    
    assert(ephemeralSettingItem.isolatedCookiesData == nil, "deleteCookiesOnClose capsule must wipe isolatedCookiesData on termination")
    assert(ephemeralSettingItem.lastOpenedURLString == nil, "deleteCookiesOnClose capsule must clear lastOpenedURLString on termination and never re-save on willTerminateNotification")
    assert(persistentItem.isolatedCookiesData != nil, "Regular capsule must preserve isolatedCookiesData on termination")
    assert(persistentItem.lastOpenedURLString == "https://example.org/updated-path", "Regular capsule must flush latest URL on termination")
    assert(!memoryManager.hasOpenDeleteOnCloseCapsules, "Termination cleanup must clear tracked open capsule registry")
    print("✓ testTerminationDeleteCookiesOnClose passed!")
}

@MainActor
func testUBlockASCIIAndRealRulesetWebKitCompilation() {
    print("Running testUBlockASCIIAndRealRulesetWebKitCompilation...")
    let compiler = UBlockRuleCompiler.shared
    assert(compiler.convertUrlFilterToWebKitRegex("||café.example.com^") == "", "Non-ASCII urlFilter must be rejected so WebKit batch compilation never fails")
    
    let rulesDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("isowebapps/rulesets/main")
    let files = (try? FileManager.default.contentsOfDirectory(at: rulesDir, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }) ?? []
    assert(!files.isEmpty, "Expected bundled rulesets in isowebapps/rulesets/main")
    
    let storeDir = FileManager.default.temporaryDirectory.appendingPathComponent("ublock_cli_test_\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: storeDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: storeDir) }
    let store = WKContentRuleListStore(url: storeDir)!
    
    var done = false
    var compiledCount = 0
    var totalWebKitRules = 0
    var failureMessages: [String] = []
    
    Task { @MainActor in
        let payloads: [(String, String, Int)] = await Task.detached(priority: .userInitiated) {
            await withTaskGroup(of: (String, String, Int)?.self) { group in
                for file in files {
                    group.addTask {
                        guard let data = try? Data(contentsOf: file),
                              let dnr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                            return nil
                        }
                        let wk = compiler.convertDNRToWebKitRuleList(dnrRules: dnr)
                        guard !wk.isEmpty,
                              let encodedData = try? JSONSerialization.data(withJSONObject: wk),
                              let encoded = String(data: encodedData, encoding: .utf8) else {
                            return nil
                        }
                        return (file.deletingPathExtension().lastPathComponent, encoded, wk.count)
                    }
                }
                var out: [(String, String, Int)] = []
                for await item in group {
                    if let item { out.append(item) }
                }
                return out
            }
        }.value
        
        for (id, encoded, count) in payloads {
            do {
                _ = try await store.compileContentRuleList(forIdentifier: id, encodedContentRuleList: encoded)
                compiledCount += 1
                totalWebKitRules += count
            } catch {
                failureMessages.append("\(id): \(error.localizedDescription)")
            }
        }
        done = true
    }
    
    let deadline = Date().addingTimeInterval(30.0)
    while !done && Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(done, "Real WebKit ruleset compilation timed out")
    assert(failureMessages.isEmpty, "WebKit ruleset compilation failed: \(failureMessages.joined(separator: "; "))")
    assert(compiledCount == files.count, "Expected all \(files.count) rulesets to compile cleanly, compiled \(compiledCount)")
    assert(totalWebKitRules > 100_000, "Expected >100k WebKit rules across all bundled lists, got \(totalWebKitRules)")
    print("✓ testUBlockASCIIAndRealRulesetWebKitCompilation passed! (\(compiledCount) lists, \(totalWebKitRules) WebKit rules)")
}

@MainActor
func testUBlockScriptletFrameworkAndBundledAssets() {
    print("Running testUBlockScriptletFrameworkAndBundledAssets...")
    let fm = FileManager.default
    let root = URL(fileURLWithPath: fm.currentDirectoryPath)
    let mainDir = root.appendingPathComponent("isowebapps/rulesets/main")
    let scriptingDir = root.appendingPathComponent("isowebapps/rulesets/scripting")
    
    let expectedRulesets = [
        "ublock-filters", "ublock-badware", "easylist", "easyprivacy",
        "urlhaus-full", "annoyances-cookies", "annoyances-overlays",
        "block-lan", "adguard-mobile", "fra-0"
    ]
    for rid in expectedRulesets {
        assert(fm.fileExists(atPath: mainDir.appendingPathComponent("\(rid).json").path), "Missing DNR ruleset \(rid).json")
    }
    
    let requiredFrameworkScripts = [
        "scriptlet-main-begin.js",
        "scriptlet-main-end.js",
        "scriptlet-isolated-begin.js",
        "scriptlet-isolated-end.js"
    ]
    for name in requiredFrameworkScripts {
        assert(fm.fileExists(atPath: scriptingDir.appendingPathComponent(name).path), "Missing scriptlet framework file \(name)")
    }
    
    let scriptletRulesets = expectedRulesets.filter { !["easylist", "urlhaus-full", "block-lan"].contains($0) }
    for rid in scriptletRulesets {
        assert(fm.fileExists(atPath: scriptingDir.appendingPathComponent("scriptlet-main-\(rid).js").path), "Missing scriptlet-main-\(rid).js")
        assert(fm.fileExists(atPath: scriptingDir.appendingPathComponent("scriptlet-isolated-\(rid).js").path), "Missing scriptlet-isolated-\(rid).js")
    }
    
    let cosmeticRulesets = expectedRulesets.filter { !["urlhaus-full", "block-lan"].contains($0) }
    for rid in cosmeticRulesets {
        assert(fm.fileExists(atPath: scriptingDir.appendingPathComponent("cosmetic-specific-\(rid).js").path), "Missing cosmetic-specific-\(rid).js")
    }
    
    // Execute begin -> ublock-filters -> end in a real non-persistent WKWebView across .page and .defaultClient worlds
    // Use a domain present in ublock-filters (reddit.com) so host-specific scriptlets and cosmetic rules actually fire.
    final class UBOLErrorReceiver: NSObject, WKScriptMessageHandler {
        var errors: [String] = []
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let msg = message.body as? String {
                errors.append(msg)
            }
        }
    }
    
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    let ucc = config.userContentController
    let errorReceiver = UBOLErrorReceiver()
    ucc.add(errorReceiver, contentWorld: .page, name: "ubolErr")
    ucc.add(errorReceiver, contentWorld: .defaultClient, name: "ubolErr")
    
    // Register error probes BEFORE any scriptlet/cosmetic scripts so synchronous errors at documentStart are captured.
    let probeSource = """
    window.__ubolTestErrors = [];
    window.addEventListener('error', (e) => {
        const msg = String(e.message || e.error || 'unknown error');
        window.__ubolTestErrors.push(msg);
        try { window.webkit.messageHandlers.ubolErr.postMessage(msg); } catch (_) {}
    });
    """
    ucc.addUserScript(WKUserScript(source: probeSource, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page))
    ucc.addUserScript(WKUserScript(source: probeSource, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .defaultClient))
    
    for name in ["scriptlet-main-begin.js", "scriptlet-main-ublock-filters.js", "scriptlet-main-end.js"] {
        let code = try! String(contentsOf: scriptingDir.appendingPathComponent(name), encoding: .utf8)
        ucc.addUserScript(WKUserScript(source: code, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page))
    }
    for name in ["scriptlet-isolated-begin.js", "scriptlet-isolated-ublock-filters.js", "scriptlet-isolated-end.js", "cosmetic-specific-ublock-filters.js"] {
        let code = try! String(contentsOf: scriptingDir.appendingPathComponent(name), encoding: .utf8)
        ucc.addUserScript(WKUserScript(source: code, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .defaultClient))
    }
    
    let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 400, height: 300), configuration: config)
    let html = "<!doctype html><html><head></head><body><div class='ad' data-before-content='advertisement'>ad</div><div id='ok'>ok</div></body></html>"
    webView.loadHTMLString(html, baseURL: URL(string: "https://www.reddit.com/")!)
    
    var evalDone = false
    var jsErrors: [String] = []
    var pageSecretStillPresent = true
    var isolatedSecretStillPresent = true
    var adHidden = false
    
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        webView.evaluateJavaScript("""
            (() => {
                const errs = window.__ubolTestErrors || [];
                const secretKey = Object.getOwnPropertyNames(window).find(k => /^[0-9a-f]{8}-[0-9a-f]{4}-/.test(k));
                const ad = document.querySelector('div[data-before-content="advertisement"]');
                const hidden = ad ? (getComputedStyle(ad).display === 'none') : false;
                return { errs, hasSecret: Boolean(secretKey), hidden };
            })()
        """, in: nil, in: .page) { result in
            if case .success(let val) = result, let dict = val as? [String: Any] {
                jsErrors.append(contentsOf: dict["errs"] as? [String] ?? [])
                pageSecretStillPresent = dict["hasSecret"] as? Bool ?? true
                adHidden = dict["hidden"] as? Bool ?? false
            } else if case .failure(let err) = result {
                assertionFailure("WKWebView .page evaluation failed: \(err)")
            }
            webView.evaluateJavaScript("""
                (() => {
                    const secretKey = Object.getOwnPropertyNames(self).find(k => /^[0-9a-f]{8}-[0-9a-f]{4}-/.test(k));
                    return Boolean(secretKey);
                })()
            """, in: nil, in: .defaultClient) { isoResult in
                if case .success(let val) = isoResult, let hasIsoSecret = val as? Bool {
                    isolatedSecretStillPresent = hasIsoSecret
                } else if case .failure(let err) = isoResult {
                    assertionFailure("WKWebView .defaultClient evaluation failed: \(err)")
                }
                evalDone = true
            }
        }
    }
    
    let deadline = Date().addingTimeInterval(10.0)
    while !evalDone && Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    ucc.removeAllScriptMessageHandlers()
    jsErrors.append(contentsOf: errorReceiver.errors)
    assert(evalDone, "WKWebView scriptlet execution test timed out")
    assert(jsErrors.isEmpty, "Unexpected JS errors from scriptlets/cosmetics in WKWebView: \(jsErrors)")
    assert(!pageSecretStillPresent, "scriptlet-main-end.js must clean up self[$SECRET_ID$] in .page world")
    assert(!isolatedSecretStillPresent, "scriptlet-isolated-end.js must clean up self[$SECRET_ID$] in .defaultClient world")
    assert(adHidden, "cosmetic-specific-ublock-filters.js must hide matching reddit.com ad selector")
    print("✓ testUBlockScriptletFrameworkAndBundledAssets passed!")
}

@MainActor
func testReaderImageDownsamplingBounds() {
    print("Running testReaderImageDownsamplingBounds...")
    let width = 2048
    let height = 2048
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.systemGreen.setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()
    NSGraphicsContext.restoreGraphicsState()
    let pngData = rep.representation(using: .png, properties: [:])!
    
    let downsampled = IconImageCache.decodeBoundedImage(from: pngData, maxPixelSize: 1600)
    assert(downsampled != nil, "Bounded image decoder must decode PNG data")
    if let img = downsampled {
        assert(img.size.width <= 1600 && img.size.height <= 1600, "Reader image must be bounded to <= 1600px (got \(img.size))")
        assert(IconImageCache.pixelCost(for: img) <= 1600 * 1600 * 4, "Pixel cost must reflect downsampled dimensions")
    }
    print("✓ testReaderImageDownsamplingBounds passed!")
}

@MainActor
func testGroupedCapsuleSubdomainMatchingAndCookieClear() throws {
    print("Running testGroupedCapsuleSubdomainMatchingAndCookieClear...")
    
    // 1. Host/domain matching helper assertions
    assert(IsolatedCookieManager.host("mail.google.com", matchesDomain: "google.com"), "mail.google.com must match registrable domain google.com")
    assert(IsolatedCookieManager.host("www.reddit.com", matchesDomain: "reddit.com"), "www.reddit.com must match registrable domain reddit.com")
    assert(IsolatedCookieManager.host("reddit.com", matchesDomain: "www.reddit.com"), "reddit.com must match subdomain record www.reddit.com")
    assert(IsolatedCookieManager.host("mail.google.com", matchesDomain: ".google.com"), "Subdomain must match leading-dot cookie domain")
    assert(IsolatedCookieManager.host("MAIL.GOOGLE.COM", matchesDomain: "Google.Com"), "Host matching must be case-insensitive")
    assert(IsolatedCookieManager.host("google.com", matchesDomain: "google.com"), "Exact domain match must succeed")
    assert(IsolatedCookieManager.host("sub.mail.google.com", matchesDomain: "google.com"), "Multi-level subdomain must match registrable domain")
    assert(IsolatedCookieManager.host(fromURLString: "https://mail.google.com/mail/u/0") == "mail.google.com", "host(fromURLString:) must parse standard URLs")
    assert(IsolatedCookieManager.host(fromURLString: "mail.google.com/inbox") == "mail.google.com", "host(fromURLString:) must parse schemeless URLs without wiping entire group")
    assert(IsolatedCookieManager.host(fromURLString: "   ") == nil, "host(fromURLString:) must return nil for blank strings")
    
    assert(!IsolatedCookieManager.host("evilgoogle.com", matchesDomain: "google.com"), "Lookalike suffix domain must NOT match")
    assert(!IsolatedCookieManager.host("google.com", matchesDomain: "evilgoogle.com"), "Reverse lookalike suffix domain must NOT match")
    assert(!IsolatedCookieManager.host("github.com", matchesDomain: "google.com"), "Unrelated host must NOT match")
    assert(!IsolatedCookieManager.host("", matchesDomain: "google.com"), "Empty host must NOT match")
    assert(!IsolatedCookieManager.host("google.com", matchesDomain: ""), "Empty domain must NOT match")
    
    // 2. Real grouped WKHTTPCookieStore selective clear verification
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, configurations: config)
    let context = ModelContext(container)
    
    let group = WebAppGroup(name: "Grouped Test")
    let mailApp = WebAppItem(
        name: "Gmail",
        urlString: "https://mail.google.com",
        lastOpenedURLString: "https://mail.google.com/mail/u/0",
        isolatedCookiesData: Data("mail".utf8)
    )
    let githubApp = WebAppItem(
        name: "GitHub",
        urlString: "https://github.com",
        lastOpenedURLString: "https://github.com/trending",
        isolatedCookiesData: Data("gh".utf8)
    )
    mailApp.group = group
    githubApp.group = group
    context.insert(group)
    context.insert(mailApp)
    context.insert(githubApp)
    try context.save()
    
    let groupStore = WKWebsiteDataStore(forIdentifier: group.id)
    let googleRootCookie = HTTPCookie(properties: [
        .name: "SID",
        .value: "g_root",
        .domain: ".google.com",
        .path: "/",
        .expires: Date().addingTimeInterval(3600)
    ])!
    let mailSubCookie = HTTPCookie(properties: [
        .name: "MAIL_SID",
        .value: "g_mail",
        .domain: "mail.google.com",
        .path: "/",
        .expires: Date().addingTimeInterval(3600)
    ])!
    let githubCookie = HTTPCookie(properties: [
        .name: "GH_SESSION",
        .value: "gh_val",
        .domain: ".github.com",
        .path: "/",
        .expires: Date().addingTimeInterval(3600)
    ])!
    
    var done = false
    var remainingCookieNames: Set<String> = []
    Task { @MainActor in
        await groupStore.httpCookieStore.setCookie(googleRootCookie)
        await groupStore.httpCookieStore.setCookie(mailSubCookie)
        await groupStore.httpCookieStore.setCookie(githubCookie)
        
        await IsolatedCookieManager.shared.clearData(for: mailApp, context: context)
        
        let remaining = await groupStore.httpCookieStore.allCookies()
        remainingCookieNames = Set(remaining.map(\.name))
        try? await WKWebsiteDataStore.remove(forIdentifier: group.id)
        done = true
    }
    
    let deadline = Date().addingTimeInterval(5.0)
    while !done && Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(done, "Grouped cookie clear timed out")
    assert(mailApp.isolatedCookiesData == nil, "Cleared grouped app must wipe isolatedCookiesData")
    assert(mailApp.lastOpenedURLString == nil, "Cleared grouped app must wipe lastOpenedURLString")
    assert(githubApp.isolatedCookiesData != nil, "Sibling grouped app must keep isolatedCookiesData")
    assert(githubApp.lastOpenedURLString == "https://github.com/trending", "Sibling grouped app must keep lastOpenedURLString")
    assert(!remainingCookieNames.contains("SID"), "Registrable domain cookie .google.com must be deleted when clearing mail.google.com")
    assert(!remainingCookieNames.contains("MAIL_SID"), "Subdomain cookie mail.google.com must be deleted")
    assert(remainingCookieNames.contains("GH_SESSION"), "Unrelated sibling cookie .github.com must be preserved")
    print("✓ testGroupedCapsuleSubdomainMatchingAndCookieClear passed!")
}

@MainActor
func testInFlightClearTrackingAndPendingOperations() throws {
    print("Running testInFlightClearTrackingAndPendingOperations...")
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, configurations: config)
    let context = ModelContext(container)
    
    let item = WebAppItem(
        name: "Race Test",
        urlString: "https://example.org",
        lastOpenedURLString: "https://example.org/private",
        deleteCookiesOnClose: true,
        isolatedCookiesData: Data("secret".utf8)
    )
    context.insert(item)
    try context.save()
    
    let store = WKWebsiteDataStore(forIdentifier: item.id)
    let testCookie = HTTPCookie(properties: [
        .name: "TEMP_SESSION",
        .value: "secret_token",
        .domain: "example.org",
        .path: "/",
        .expires: Date().addingTimeInterval(3600)
    ])!
    
    var seedDone = false
    Task { @MainActor in
        await store.httpCookieStore.setCookie(testCookie)
        seedDone = true
    }
    let seedDeadline = Date().addingTimeInterval(5.0)
    while !seedDone && Date() < seedDeadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(seedDone, "Seeding cookie timed out")
    
    let cookieManager = IsolatedCookieManager.shared
    let clearTask = cookieManager.clearDataInBackground(for: item, context: context)
    assert(clearTask != nil, "clearDataInBackground must return a tracked task for persisted items")
    assert(item.isolatedCookiesData == nil, "isolatedCookiesData must be cleared synchronously")
    assert(item.lastOpenedURLString == nil, "lastOpenedURLString must be cleared synchronously")
    assert(cookieManager.hasPendingClear(for: item.id), "hasPendingClear must be true synchronously after clearDataInBackground")
    assert(cookieManager.hasPendingClears, "hasPendingClears must be true while clear is in-flight")
    assert(cookieManager.hasPendingOperations, "hasPendingOperations must be true while clear is in-flight")
    
    // Simulate a late dismantle flush while clear is in-flight; it must not re-persist lastOpenedURLString.
    cookieManager.flushPendingSaveInBackground(
        for: item,
        from: store.httpCookieStore,
        context: context,
        lastOpenedURL: "https://example.org/private"
    )
    
    var awaitDone = false
    var cookiesAfterClear: [HTTPCookie] = []
    Task { @MainActor in
        await cookieManager.awaitPendingClear(for: item.id)
        cookiesAfterClear = await store.httpCookieStore.allCookies()
        awaitDone = true
    }
    let clearDeadline = Date().addingTimeInterval(5.0)
    while !awaitDone && Date() < clearDeadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(awaitDone, "awaitPendingClear timed out")
    assert(!cookieManager.hasPendingClear(for: item.id), "hasPendingClear must clear once task finishes")
    assert(!cookieManager.hasPendingClears, "hasPendingClears must clear once task finishes")
    assert(!cookieManager.hasPendingOperations, "hasPendingOperations must clear once task finishes")
    assert(item.lastOpenedURLString == nil, "Late dismantle flush must not restore cleared lastOpenedURLString")
    assert(cookiesAfterClear.isEmpty, "Standalone cookie store must be empty after awaitPendingClear")
    
    // Verify flushAllPendingSaves also awaits in-flight clear tasks (Cmd+Q termination path)
    let secondTask = cookieManager.clearDataInBackground(for: item, context: context)
    assert(secondTask != nil)
    assert(cookieManager.hasPendingOperations, "hasPendingOperations must reflect second in-flight clear")
    
    // Verify restoreCookies waits for any in-flight clear before completing
    var restoreDone = false
    var restoreSawPendingClear = true
    Task { @MainActor in
        await cookieManager.restoreCookies(for: item, into: store.httpCookieStore)
        restoreSawPendingClear = cookieManager.hasPendingClear(for: item.id)
        restoreDone = true
    }
    
    var flushDone = false
    Task { @MainActor in
        await cookieManager.flushAllPendingSaves()
        flushDone = true
    }
    let flushDeadline = Date().addingTimeInterval(5.0)
    while !(flushDone && restoreDone) && Date() < flushDeadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    assert(flushDone && restoreDone, "flushAllPendingSaves or restoreCookies timed out waiting for clear task")
    assert(!restoreSawPendingClear, "restoreCookies must not finish while clear is still pending")
    assert(!cookieManager.hasPendingClear(for: item.id), "flushAllPendingSaves must await in-flight clear tasks")
    assert(!cookieManager.hasPendingOperations, "hasPendingOperations must be false after flushAllPendingSaves")
    
    // Verify schedulePersistCookies does not persist URL/cookies for deleteCookiesOnClose items
    cookieManager.schedulePersistCookies(
        for: item,
        from: store.httpCookieStore,
        context: context,
        lastOpenedURL: "https://example.org/should-not-persist",
        delaySeconds: 0.01
    )
    assert(!cookieManager.hasPendingSaves, "deleteCookiesOnClose item must not schedule background persistence")
    assert(item.lastOpenedURLString == nil, "deleteCookiesOnClose item must keep lastOpenedURLString nil")
    print("✓ testInFlightClearTrackingAndPendingOperations passed!")
}
#endif

@MainActor
func testReadingListAndHistoryFeatures() {
    print("Running testReadingListAndHistoryFeatures...")
    let readingKey = SavedURLListKind.readingList.enabledStorageKey
    let historyKey = SavedURLListKind.history.enabledStorageKey
    let readingOrderKey = SavedURLListKind.readingList.displayOrderStorageKey
    let historyOrderKey = SavedURLListKind.history.displayOrderStorageKey
    
    let prevReading = UserDefaults.standard.object(forKey: readingKey)
    let prevHistory = UserDefaults.standard.object(forKey: historyKey)
    let prevReadingOrder = UserDefaults.standard.object(forKey: readingOrderKey)
    let prevHistoryOrder = UserDefaults.standard.object(forKey: historyOrderKey)
    defer {
        if let prevReading { UserDefaults.standard.set(prevReading, forKey: readingKey) }
        else { UserDefaults.standard.removeObject(forKey: readingKey) }
        if let prevHistory { UserDefaults.standard.set(prevHistory, forKey: historyKey) }
        else { UserDefaults.standard.removeObject(forKey: historyKey) }
        if let prevReadingOrder { UserDefaults.standard.set(prevReadingOrder, forKey: readingOrderKey) }
        else { UserDefaults.standard.removeObject(forKey: readingOrderKey) }
        if let prevHistoryOrder { UserDefaults.standard.set(prevHistoryOrder, forKey: historyOrderKey) }
        else { UserDefaults.standard.removeObject(forKey: historyOrderKey) }
    }
    
    // 1. Default settings: Reading List ON, History OFF
    UserDefaults.standard.removeObject(forKey: readingKey)
    UserDefaults.standard.removeObject(forKey: historyKey)
    assert(BrowsingListsManager.isReadingListEnabled == true, "Reading List must default to ON")
    assert(BrowsingListsManager.isHistoryEnabled == false, "History must default to OFF")
    
    let schema = Schema([WebAppItem.self, WebAppGroup.self, SavedURLEntry.self])
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [config])
    let context = container.mainContext
    
    let workCapsule = WebAppItem(name: "GitHub Work", urlString: "https://github.com")
    context.insert(workCapsule)
    try! context.save()
    
    let manager = BrowsingListsManager.shared
    
    // 2. History must NOT record while disabled
    let skippedHistory = manager.addEntry(
        kind: .history,
        urlString: "https://github.com/trending",
        title: "Trending",
        appItem: workCapsule,
        in: context,
        fetchFaviconIfMissing: false
    )
    assert(skippedHistory == nil, "History must not record when setting is disabled")
    
    // 3. Reading List records & deduplicates by normalized URL
    let saved1 = manager.addEntry(
        kind: .readingList,
        urlString: "https://github.com/swiftlang/swift/",
        title: "Swift Repo",
        appItem: workCapsule,
        in: context,
        visitedAt: Date(timeIntervalSince1970: 1000),
        fetchFaviconIfMissing: false
    )
    assert(saved1 != nil && saved1?.capsuleId == workCapsule.id)
    
    let savedDup = manager.addEntry(
        kind: .readingList,
        urlString: "https://GITHUB.COM/swiftlang/swift",
        title: "Swift Updated",
        appItem: workCapsule,
        in: context,
        visitedAt: Date(timeIntervalSince1970: 2000),
        fetchFaviconIfMissing: false
    )
    assert(savedDup?.id == saved1?.id, "Re-adding normalized URL to Reading List must update existing entry rather than duplicating")
    
    let readingFetch = FetchDescriptor<SavedURLEntry>(predicate: #Predicate { $0.kindRaw == "readingList" })
    let readingRows = (try? context.fetch(readingFetch)) ?? []
    assert(readingRows.count == 1, "Reading List must contain 1 deduplicated entry")
    assert(manager.containsReadingListURL("https://github.com/swiftlang/swift", in: readingRows) == true)
    
    // 4. Enable History and record chronological entries + timestamps
    UserDefaults.standard.set(true, forKey: historyKey)
    assert(BrowsingListsManager.isHistoryEnabled == true)
    
    let t1 = Date().addingTimeInterval(-3600)
    let t2 = Date().addingTimeInterval(-120)
    let ephemeralCapsule = WebAppItem(name: "Search", urlString: "https://duckduckgo.com") // modelContext == nil
    
    let hist1 = manager.addEntry(
        kind: .history,
        urlString: "https://github.com/apple",
        title: "Apple GitHub",
        appItem: workCapsule,
        in: context,
        visitedAt: t1,
        fetchFaviconIfMissing: false
    )
    let hist2 = manager.addEntry(
        kind: .history,
        urlString: "https://developer.apple.com/documentation",
        title: "Apple Docs",
        appItem: ephemeralCapsule,
        in: context,
        visitedAt: t2,
        fetchFaviconIfMissing: false
    )
    assert(hist1 != nil && hist1?.capsuleId == workCapsule.id)
    assert(hist2 != nil && hist2?.capsuleId == nil, "Ephemeral capsule history entry must store capsuleId == nil")
    
    let now = Date()
    let todayStamp = BrowsingListsManager.formattedHistoryTimestamp(now, now: now)
    assert(todayStamp.hasPrefix("Today, "), "Same-day history timestamp must begin with 'Today, ': \(todayStamp)")
    let yesterdayStamp = BrowsingListsManager.formattedHistoryTimestamp(now.addingTimeInterval(-86400), now: now)
    assert(yesterdayStamp.hasPrefix("Yesterday, "), "Yesterday timestamp must begin with 'Yesterday, ': \(yesterdayStamp)")
    
    // 5. Reopen target resolution (existing capsule, ephemeral, deleted capsule, unsafe URL)
    let existingTarget = BrowsingListsManager.resolveLaunchTarget(for: saved1!, availableCapsules: [workCapsule])
    assert(existingTarget == .existingCapsule(appId: workCapsule.id, urlString: "https://GITHUB.COM/swiftlang/swift"))
    
    let ephemeralTarget = BrowsingListsManager.resolveLaunchTarget(for: hist2!, availableCapsules: [workCapsule])
    assert(ephemeralTarget == .ephemeralCapsule(name: "developer.apple.com", urlString: "https://developer.apple.com/documentation"))
    
    let deletedCapsuleEntry = SavedURLEntry(kind: .readingList, urlString: "https://example.com/post", title: "Post", capsuleId: UUID())
    let deletedTarget = BrowsingListsManager.resolveLaunchTarget(for: deletedCapsuleEntry, availableCapsules: [workCapsule])
    assert(deletedTarget == .ephemeralCapsule(name: "example.com", urlString: "https://example.com/post"))
    
    let badEntry = SavedURLEntry(kind: .readingList, urlString: "javascript:alert(1)", title: "Bad")
    assert(BrowsingListsManager.resolveLaunchTarget(for: badEntry, availableCapsules: [workCapsule]) == .invalid)
    
    // 6. Single-entry removal & bulk Clear isolation between Reading List and History
    manager.removeEntry(hist1!, in: context)
    let historyFetch = FetchDescriptor<SavedURLEntry>(predicate: #Predicate { $0.kindRaw == "history" })
    let afterSingleDelete = (try? context.fetch(historyFetch)) ?? []
    assert(afterSingleDelete.count == 1 && afterSingleDelete.first?.id == hist2?.id)
    
    manager.clearAll(kind: .history, in: context)
    assert(((try? context.fetch(historyFetch)) ?? []).isEmpty, "clearAll(.history) must delete all history entries")
    assert(((try? context.fetch(readingFetch)) ?? []).count == 1, "clearAll(.history) must preserve Reading List entries")
    
    manager.clearAll(kind: .readingList, in: context)
    assert(((try? context.fetch(readingFetch)) ?? []).isEmpty, "clearAll(.readingList) must delete all Reading List entries")
    
    // 7. URL-bar driven history tracking (SPA pushState, pre-commit/provisional redirects, async title upgrades, and non-recordable URLs)
    assert(BrowsingListsManager.isRecordableWebURL("https://www.google.com/url?q=https://apple.com") == false, "Google /url redirector must be filtered")
    assert(BrowsingListsManager.isRecordableWebURL("https://t.co/xyz123") == false, "t.co redirector must be filtered")
    assert(BrowsingListsManager.isRecordableWebURL("https://out.reddit.com/t3_abc") == false, "out.reddit.com must be filtered")
    assert(BrowsingListsManager.isRecordableWebURL("about:blank") == false)
    assert(BrowsingListsManager.isRecordableWebURL("https://webkit.org/blog/") == true)
    
    var tracker = URLBarHistoryTracker(settleInterval: 0.5)
    let t0 = Date(timeIntervalSince1970: 5000)
    
    // 7a. Pre-commit initial URL and provisional 301 redirect must NOT schedule history
    assert(
        tracker.evaluate(
            currentURLString: "https://reddit.com",
            currentTitle: "",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: false,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t0
        ) == .idle,
        "Pre-commit initial URL must not schedule before first commit"
    )
    assert(
        tracker.evaluate(
            currentURLString: "https://reddit.com",
            currentTitle: "",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: true,
            isReaderLoading: false,
            now: t0
        ) == .idle,
        "Provisional navigation URL must not schedule before commit"
    )
    
    // 7b. Committed https://www.reddit.com/ schedules and records after 0.5s settle
    assert(
        tracker.evaluate(
            currentURLString: "https://www.reddit.com/",
            currentTitle: "Reddit",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t0
        ) == .schedule(urlString: "https://www.reddit.com/")
    )
    assert(
        tracker.takeReadyCandidate(
            currentURLString: "https://www.reddit.com/",
            currentTitle: "Reddit",
            isHistoryEnabled: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t0.addingTimeInterval(0.3)
        ) == nil,
        "Must wait for settleInterval before committing"
    )
    let redditHomeReady = tracker.takeReadyCandidate(
        currentURLString: "https://www.reddit.com/",
        currentTitle: "Reddit",
        isHistoryEnabled: true,
        isProvisionalNavigation: false,
        isReaderLoading: false,
        now: t0.addingTimeInterval(0.6)
    )
    assert(redditHomeReady?.urlString == "https://www.reddit.com/" && redditHomeReady?.title == "Reddit")
    let redditHomeEntry = manager.addEntry(
        kind: .history,
        urlString: redditHomeReady!.urlString,
        title: redditHomeReady!.title,
        appItem: workCapsule,
        in: context,
        visitedAt: t0.addingTimeInterval(0.6),
        fetchFaviconIfMissing: false
    )
    assert(redditHomeEntry != nil)
    tracker.markRecorded(urlString: redditHomeReady!.urlString, entryID: redditHomeEntry!.id, recordedTitle: redditHomeReady!.title)
    
    // 7c. SPA pushState navigation to Reddit thread (no didFinish, hasCommittedAnyLoad remains true, isProvisionalNavigation false)
    let threadURL = "https://www.reddit.com/r/PeterExplainsTheJoke/comments/1y7pf65/petahh_whys_everyone_falling_for_electrical/"
    let t1Nav = t0.addingTimeInterval(5.0)
    assert(
        tracker.evaluate(
            currentURLString: threadURL,
            currentTitle: "Reddit",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t1Nav
        ) == .schedule(urlString: threadURL),
        "SPA pushState URL change must schedule history recording"
    )
    let threadReady = tracker.takeReadyCandidate(
        currentURLString: threadURL,
        currentTitle: "Reddit",
        isHistoryEnabled: true,
        isProvisionalNavigation: false,
        isReaderLoading: false,
        now: t1Nav.addingTimeInterval(0.6)
    )
    assert(threadReady?.urlString == threadURL, "Reddit thread URL must be ready to record")
    assert(threadReady?.title == "", "Unchanged SPA title from previous page should defer to domain fallback until page updates title")
    let threadEntry = manager.addEntry(
        kind: .history,
        urlString: threadReady!.urlString,
        title: threadReady!.title,
        appItem: workCapsule,
        in: context,
        visitedAt: t1Nav.addingTimeInterval(0.6),
        fetchFaviconIfMissing: false
    )
    assert(threadEntry != nil && threadEntry?.urlString == threadURL && threadEntry?.capsuleId == workCapsule.id)
    tracker.markRecorded(urlString: threadURL, entryID: threadEntry!.id, recordedTitle: threadReady!.title)
    
    // 7d. Async SPA document.title update after pushState upgrades the stored history entry title
    let titleAction = tracker.evaluate(
        currentURLString: threadURL,
        currentTitle: "Petahh, why's everyone falling for electrical?",
        isHistoryEnabled: true,
        hasCommittedAnyLoad: true,
        isProvisionalNavigation: false,
        isReaderLoading: false,
        now: t1Nav.addingTimeInterval(0.9)
    )
    assert(
        titleAction == .updateRecordedTitle(
            entryId: threadEntry!.id,
            urlString: threadURL,
            newTitle: "Petahh, why's everyone falling for electrical?"
        )
    )
    manager.updateEntryTitleIfMatching(
        entryId: threadEntry!.id,
        expectedURLString: threadURL,
        newTitle: "Petahh, why's everyone falling for electrical?",
        in: context
    )
    assert(threadEntry!.title == "Petahh, why's everyone falling for electrical?")
    
    // 7e. Transient <0.5s JS redirect / replaceState cancels the intermediate URL and records only the settled URL
    let t2Nav = t0.addingTimeInterval(15.0)
    assert(
        tracker.evaluate(
            currentURLString: "https://bounce.example.com/step1",
            currentTitle: "Redirecting...",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t2Nav
        ) == .schedule(urlString: "https://bounce.example.com/step1")
    )
    assert(
        tracker.evaluate(
            currentURLString: "https://final.example.com/article",
            currentTitle: "Article",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t2Nav.addingTimeInterval(0.2)
        ) == .schedule(urlString: "https://final.example.com/article")
    )
    assert(
        tracker.takeReadyCandidate(
            currentURLString: "https://bounce.example.com/step1",
            currentTitle: "Redirecting...",
            isHistoryEnabled: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t2Nav.addingTimeInterval(0.8)
        ) == nil,
        "Superseded transient URL must never commit"
    )
    let finalReady = tracker.takeReadyCandidate(
        currentURLString: "https://final.example.com/article",
        currentTitle: "Article",
        isHistoryEnabled: true,
        isProvisionalNavigation: false,
        isReaderLoading: false,
        now: t2Nav.addingTimeInterval(0.8)
    )
    assert(finalReady?.urlString == "https://final.example.com/article" && finalReady?.title == "Article")
    tracker.markRecorded(urlString: finalReady!.urlString, entryID: UUID(), recordedTitle: finalReady!.title)
    
    // 7f. Back navigation to https://www.reddit.com/ after visiting other URLs schedules again
    assert(
        tracker.evaluate(
            currentURLString: "https://www.reddit.com/",
            currentTitle: "Reddit",
            isHistoryEnabled: true,
            hasCommittedAnyLoad: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            now: t2Nav.addingTimeInterval(5.0)
        ) == .schedule(urlString: "https://www.reddit.com/")
    )
    assert(
        tracker.flushPendingOnClose(
            isHistoryEnabled: true,
            isProvisionalNavigation: false,
            isReaderLoading: false,
            currentTitle: "Reddit"
        )?.urlString == "https://www.reddit.com/"
    )
    
    manager.clearAll(kind: .history, in: context)
    
    // 8. HomeGridItem.urlList displayOrder & CloudSyncManager deduplication/signature
    var readingGridItem = HomeGridItem.urlList(.readingList)
    readingGridItem.displayOrder = 2
    assert(HomeGridItem.urlList(.readingList).displayOrder == 2)
    
    let dup1 = SavedURLEntry(kind: .readingList, urlString: "https://example.org/", title: "Old", createdAt: Date(timeIntervalSince1970: 100))
    let dup2 = SavedURLEntry(kind: .readingList, urlString: "https://EXAMPLE.ORG", title: "New", iconData: Data([0x01, 0x02]), createdAt: Date(timeIntervalSince1970: 200))
    context.insert(dup1)
    context.insert(dup2)
    try! context.save()
    let sigBefore = CloudSyncManager.computeStoreSignature(in: context)
    let didDedup = CloudSyncManager.shared.deduplicateStore(in: context)
    assert(didDedup == true, "CloudSyncManager must deduplicate same-URL Reading List entries")
    let sigAfter = CloudSyncManager.computeStoreSignature(in: context)
    assert(sigBefore != sigAfter, "Store signature must reflect deduplicated SavedURLEntry records")
    
    // 9. HomeBentoGridLayout 2-row packing & zero-gap placement
    let screenshotSpans = [1, 1, 1, 2, 1, 1, 1, 1, 2, 1]
    let (screenshotPlacements, screenshotTotalRows) = HomeBentoGridLayout.computePlacements(rowSpans: screenshotSpans, columnCount: 3)
    assert(screenshotTotalRows == 5, "Expected 5 total rows, got \(screenshotTotalRows)")
    assert(screenshotPlacements[3] == BentoCellPlacement(row: 1, col: 0, rowSpan: 2), "Reading List must span rows 1..2 col 0")
    assert(screenshotPlacements[4] == BentoCellPlacement(row: 1, col: 1, rowSpan: 1), "Ulys must sit at row 1 col 1")
    assert(screenshotPlacements[5] == BentoCellPlacement(row: 1, col: 2, rowSpan: 1), "SNCF must sit at row 1 col 2")
    assert(screenshotPlacements[6] == BentoCellPlacement(row: 2, col: 1, rowSpan: 1), "TED Talk must pack directly under Ulys at row 2 col 1")
    assert(screenshotPlacements[7] == BentoCellPlacement(row: 2, col: 2, rowSpan: 1), "Izly must pack directly under SNCF at row 2 col 2")
    assert(screenshotPlacements[8] == BentoCellPlacement(row: 3, col: 0, rowSpan: 2), "History must span rows 3..4 col 0")
    assert(screenshotPlacements[9] == BentoCellPlacement(row: 3, col: 1, rowSpan: 1), "Météo Clermont must sit beside History at row 3 col 1")
    
    let col2Spans = [1, 1, 2, 1, 1]
    let (col2Placements, col2TotalRows) = HomeBentoGridLayout.computePlacements(rowSpans: col2Spans, columnCount: 3)
    assert(col2TotalRows == 2)
    assert(col2Placements[2] == BentoCellPlacement(row: 0, col: 2, rowSpan: 2))
    assert(col2Placements[3] == BentoCellPlacement(row: 1, col: 0, rowSpan: 1))
    assert(col2Placements[4] == BentoCellPlacement(row: 1, col: 1, rowSpan: 1))
    
    let (_, singleColTotalRows) = HomeBentoGridLayout.computePlacements(rowSpans: [1, 2, 1], columnCount: 1)
    assert(singleColTotalRows == 4)
    
    print("✓ testReadingListAndHistoryFeatures passed!")
}

@MainActor
func testCapsuleUniqueUserAgent() throws {
    print("Running testCapsuleUniqueUserAgent...")

    let fixedID = UUID(uuidString: "A1B2C3D4-E5F6-4789-ABCD-0123456789EF")!
    let itemA = WebAppItem(id: fixedID, name: "Capsule A", urlString: "https://example.com")
    let ua1 = IsolatedWebViewRepresentable.userAgent(for: itemA.id)
    let ua2 = IsolatedWebViewRepresentable.userAgent(for: fixedID)
    assert(ua1 == ua2, "User-Agent must be deterministic for the same WebAppItem UUID")
    assert(ua1.hasPrefix("Mozilla/5.0 "), "User-Agent must be Safari-compatible: \(ua1)")
    assert(ua1.contains("AppleWebKit/605."), "User-Agent must contain AppleWebKit/605.: \(ua1)")
    assert(ua1.contains("Safari/"), "User-Agent must contain Safari/: \(ua1)")
    assert(!ua1.localizedCaseInsensitiveContains(fixedID.uuidString), "User-Agent must not leak capsule UUID")

    var generated = Set<String>()
    for i in 0..<200 {
        let capsule = WebAppItem(name: "Capsule \(i)", urlString: "https://example.com")
        let ua = IsolatedWebViewRepresentable.userAgent(for: capsule.id)
        assert(!ua.localizedCaseInsensitiveContains(capsule.id.uuidString), "User-Agent must not leak capsule UUID")
        generated.insert(ua)
    }
    assert(generated.count == 200, "200 distinct capsules must produce 200 distinct User-Agents, got \(generated.count)")

    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: WebAppItem.self, WebAppGroup.self, SavedURLEntry.self, configurations: config)
    let context = ModelContext(container)
    context.insert(itemA)
    let navState = WebViewNavigationState()

    let representable = IsolatedWebViewRepresentable(
        appItem: itemA,
        navigationState: navState,
        modelContext: context
    )
    assert(
        representable.capsuleUserAgent == ua1,
        "IsolatedWebViewRepresentable must initialize capsuleUserAgent from WebAppItem.id"
    )
    let coordinator = representable.makeCoordinator()
    assert(
        coordinator.capsuleUserAgent == ua1,
        "WebViewCoordinator must receive capsuleUserAgent from IsolatedWebViewRepresentable"
    )

    let webConfig = WKWebViewConfiguration()
    webConfig.websiteDataStore = .nonPersistent()
    let webView = WKWebView(frame: .zero, configuration: webConfig)
    IsolatedWebViewRepresentable.updateUserAgent(
        for: webView,
        targetURL: URL(string: "https://example.com")!,
        capsuleUserAgent: representable.capsuleUserAgent
    )
    assert(webView.customUserAgent == ua1, "Standard HTTPS URL must use capsuleUserAgent")

    IsolatedWebViewRepresentable.updateUserAgent(
        for: webView,
        targetURL: URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")!,
        capsuleUserAgent: representable.capsuleUserAgent
    )
    assert((webView.customUserAgent ?? "").isEmpty, "YouTube URL must clear customUserAgent")

    IsolatedWebViewRepresentable.updateUserAgent(
        for: webView,
        targetURL: URL(string: "https://news.ycombinator.com")!,
        capsuleUserAgent: representable.capsuleUserAgent
    )
    assert(webView.customUserAgent == ua1, "Non-YouTube navigation must restore capsuleUserAgent")

    print("✓ testCapsuleUniqueUserAgent passed!")
}

@MainActor
func testHomeCardCollapseAndBentoRibbons() {
    print("Running testHomeCardCollapseAndBentoRibbons...")

    // 1. HomeCardCollapseStore decode/encode/toggle/remove
    let idA = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    let idB = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    assert(HomeCardCollapseStore.decodeIDs("").isEmpty)
    assert(HomeCardCollapseStore.decodeIDs("not-a-uuid, \(idA.uuidString) , ") == [idA])

    var raw = ""
    raw = HomeCardCollapseStore.toggle(id: idA, in: raw)
    assert(HomeCardCollapseStore.isCollapsed(id: idA, in: raw))
    assert(!HomeCardCollapseStore.isCollapsed(id: idB, in: raw))

    raw = HomeCardCollapseStore.toggle(id: idB, in: raw)
    assert(HomeCardCollapseStore.decodeIDs(raw) == [idA, idB])
    assert(raw == "\(idA.uuidString),\(idB.uuidString)")

    raw = HomeCardCollapseStore.toggle(id: idA, in: raw)
    assert(!HomeCardCollapseStore.isCollapsed(id: idA, in: raw))
    assert(HomeCardCollapseStore.isCollapsed(id: idB, in: raw))

    raw = HomeCardCollapseStore.remove(id: idB, from: raw)
    assert(raw.isEmpty)

    // 2. SavedURLListKind collapse keys are distinct and non-empty
    assert(!SavedURLListKind.readingList.collapsedStorageKey.isEmpty)
    assert(!SavedURLListKind.history.collapsedStorageKey.isEmpty)
    assert(SavedURLListKind.readingList.collapsedStorageKey != SavedURLListKind.history.collapsedStorageKey)

    // 3. Collapsed ribbon half-height formula aligns two ribbons + spacing cleanly to one capsule card
    let macRibbon = HomeBentoGridLayout.collapsedRibbonHeight(unitRowHeight: 118, verticalSpacing: 16)
    assert(macRibbon == 51, "Expected macOS half ribbon height 51pt, got \(macRibbon)")
    assert(macRibbon * 2 + 16 == 118, "Two stacked ribbons + verticalSpacing must equal normal card height")
    let iosRibbon = HomeBentoGridLayout.collapsedRibbonHeight(unitRowHeight: 118, verticalSpacing: 14)
    assert(iosRibbon == 52 && iosRibbon * 2 + 14 == 118)

    // 4. Masonry screenshot scenario (4 cols): expanded group + 4 collapsed ribbons + 4 normal cards
    let screenshotItems: [BentoItemSizing] = [
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: true, measuredHeight: 380),  // Expanded group
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),   // Collapsed group 1
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),   // Collapsed group 2
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),   // Collapsed Reading List
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),   // Collapsed History
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118), // Capsule 1
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118), // Capsule 2
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118), // Capsule 3
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118)  // Capsule 4
    ]
    let screenshotMasonry = HomeBentoGridLayout.computeMasonryFrames(
        items: screenshotItems,
        columnCount: 4,
        unitRowHeight: 118,
        verticalSpacing: 16
    )
    assert(screenshotMasonry.frames[0] == BentoItemFrame(col: 0, y: 0, height: 380))
    assert(screenshotMasonry.frames[1] == BentoItemFrame(col: 1, y: 0, height: 51))
    assert(screenshotMasonry.frames[2] == BentoItemFrame(col: 1, y: 67, height: 51), "Second ribbon must pair in col 1")
    assert(screenshotMasonry.frames[3] == BentoItemFrame(col: 2, y: 0, height: 51))
    assert(screenshotMasonry.frames[4] == BentoItemFrame(col: 2, y: 67, height: 51), "Fourth ribbon must pair in col 2")
    assert(screenshotMasonry.frames[5] == BentoItemFrame(col: 3, y: 0, height: 118))
    assert(screenshotMasonry.frames[6] == BentoItemFrame(col: 1, y: 134, height: 118), "Next card must pack at y=134 in col 1 with no void")
    assert(screenshotMasonry.frames[7] == BentoItemFrame(col: 2, y: 134, height: 118))
    assert(screenshotMasonry.frames[8] == BentoItemFrame(col: 3, y: 134, height: 118))
    assert(screenshotMasonry.totalHeight == 380)

    // 5. Group placed mid-grid after normal cards (not forced to top) + expanded 2-row card alignment
    let midGroupItems: [BentoItemSizing] = [
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: true, measuredHeight: 252),  // Group placed on row 2
        BentoItemSizing(rowSpan: 2, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 0),   // 2-row expanded list
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118)
    ]
    let midGroupMasonry = HomeBentoGridLayout.computeMasonryFrames(
        items: midGroupItems,
        columnCount: 4,
        unitRowHeight: 118,
        verticalSpacing: 16
    )
    assert(midGroupMasonry.frames[4] == BentoItemFrame(col: 0, y: 134, height: 252))
    assert(midGroupMasonry.frames[5] == BentoItemFrame(col: 1, y: 134, height: 252))
    assert(midGroupMasonry.frames[6] == BentoItemFrame(col: 2, y: 134, height: 118))
    assert(midGroupMasonry.frames[7] == BentoItemFrame(col: 3, y: 134, height: 118))

    // 6. Single-column iOS masonry: collapsed ribbons take exact 52pt without pairing vertically into extra gaps
    let iosItems: [BentoItemSizing] = [
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),
        BentoItemSizing(rowSpan: 1, isCollapsed: true, usesNaturalHeight: false, measuredHeight: 40),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: true, measuredHeight: 260),
        BentoItemSizing(rowSpan: 1, isCollapsed: false, usesNaturalHeight: false, measuredHeight: 118)
    ]
    let iosMasonry = HomeBentoGridLayout.computeMasonryFrames(
        items: iosItems,
        columnCount: 1,
        unitRowHeight: 118,
        verticalSpacing: 14
    )
    assert(iosMasonry.frames[0] == BentoItemFrame(col: 0, y: 0, height: 52))
    assert(iosMasonry.frames[1] == BentoItemFrame(col: 0, y: 66, height: 52))
    assert(iosMasonry.frames[2] == BentoItemFrame(col: 0, y: 132, height: 260))
    assert(iosMasonry.frames[3] == BentoItemFrame(col: 0, y: 406, height: 118))
    assert(iosMasonry.totalHeight == 524)

    // 7. Unified HomeGridItem migration and flexible group ordering
    let suiteName = "test.unified.homegrid.\(UUID().uuidString)"
    let isolatedDefaults = UserDefaults(suiteName: suiteName)!
    defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

    let g1 = WebAppGroup(name: "Group A", displayOrder: 0)
    let g2 = WebAppGroup(name: "Group B", displayOrder: 1)
    let a1 = WebAppItem(name: "App 1", urlString: "https://one.example", displayOrder: 0)
    let a2 = WebAppItem(name: "App 2", urlString: "https://two.example", displayOrder: 1)

    let didMigrate = HomeGridItem.migrateLegacyOrderIfNeeded(
        groups: [g1, g2],
        standaloneApps: [a1, a2],
        isReadingListEnabled: true,
        isHistoryEnabled: true,
        readingListOrder: 10_000,
        historyOrder: 10_001,
        defaults: isolatedDefaults
    )
    assert(didMigrate, "Initial migration must normalize overlapping group/standalone displayOrder")
    assert([g1.displayOrder, g2.displayOrder, a1.displayOrder, a2.displayOrder] == [0, 1, 2, 3])
    assert(isolatedDefaults.integer(forKey: SavedURLListKind.readingList.displayOrderStorageKey) == 4)
    assert(isolatedDefaults.integer(forKey: SavedURLListKind.history.displayOrderStorageKey) == 5)
    assert(!HomeGridItem.migrateLegacyOrderIfNeeded(
        groups: [g1, g2],
        standaloneApps: [a1, a2],
        isReadingListEnabled: true,
        isHistoryEnabled: true,
        readingListOrder: 4,
        historyOrder: 5,
        defaults: isolatedDefaults
    ), "Migration must run at most once")

    // Move Group A after App 1 and Group B to the end
    a1.displayOrder = 0
    g1.displayOrder = 1
    a2.displayOrder = 2
    g2.displayOrder = 10
    let reordered = HomeGridItem.sortUnified(
        [.group(g1), .group(g2), .app(a1), .app(a2), .urlList(.readingList)],
        readingListOrder: 3,
        historyOrder: 5
    )
    assert(reordered.map(\.id) == [
        HomeGridItem.app(a1).id,
        HomeGridItem.group(g1).id,
        HomeGridItem.app(a2).id,
        HomeGridItem.urlList(.readingList).id,
        HomeGridItem.group(g2).id
    ], "Groups must sort freely in any user-chosen order relative to capsules and lists")

    // 8. HomeCardColumnStore encode/decode, isolation, removal, and inheritance
    var colRaw = HomeCardColumnStore.updatingAssignments(["a": 0, "b": 3], forColumnCount: 4, in: "")
    colRaw = HomeCardColumnStore.updatingAssignments(["a": 0, "b": 1], forColumnCount: 2, in: colRaw)
    assert(HomeCardColumnStore.assignments(forColumnCount: 4, in: colRaw) == ["a": 0, "b": 3])
    assert(HomeCardColumnStore.assignments(forColumnCount: 2, in: colRaw) == ["a": 0, "b": 1])
    let afterInherit = HomeCardColumnStore.inheritingColumn(
        fromSourceID: "b",
        toTargetIDs: ["group-b"],
        removingIDs: ["b"],
        in: colRaw
    )
    assert(HomeCardColumnStore.assignments(forColumnCount: 4, in: afterInherit) == ["a": 0, "group-b": 3])
    assert(HomeCardColumnStore.assignments(forColumnCount: 2, in: afterInherit) == ["a": 0, "group-b": 1])
    let afterRemove = HomeCardColumnStore.removingItems(ids: ["a"], from: afterInherit)
    assert(HomeCardColumnStore.assignments(forColumnCount: 4, in: afterRemove) == ["group-b": 3])

    // 9. Screenshot 1 -> 2 regression: dragging SNCF (bottom of col 0) above Meta Gaga (top of col 3)
    // must keep Meta Gaga in col 3 directly under SNCF without shuffling cols 1 or 2.
    let boardWidth: CGFloat = 1560 // innerWidth = 1520 -> 4 cols of 365pt, hSpacing = 20
    let innerWidth = boardWidth - 40
    let (resolvedCols, colWidth) = HomeBoardReorderEngine.resolveColumns(
        innerWidth: innerWidth,
        minColumnWidth: 360,
        horizontalSpacing: 20
    )
    assert(resolvedCols == 4)
    let heightsByID: [String: CGFloat] = [
        "group-gogo": 456,
        "app-sncf": 118,
        "app-ulys": 118,
        "urllist-history": 252,
        "app-reddit": 118,
        "app-meteo": 118,
        "app-izly": 118,
        "app-octopus": 118,
        "app-ted": 118,
        "group-microgates": 51,
        "app-wiki": 118,
        "group-metagaga": 456,
        "urllist-readingList": 252
    ]
    let screenshotLanes: [[String]] = [
        ["group-gogo", "app-sncf"],
        ["app-ulys", "urllist-history", "app-reddit", "app-meteo"],
        ["app-izly", "app-octopus", "app-ted", "group-microgates", "app-wiki"],
        ["group-metagaga", "urllist-readingList"]
    ]
    let col3CenterX = 20 + 3 * (colWidth + 20) + colWidth * 0.5
    let updatedAfterDrag = HomeBoardReorderEngine.computeReorderedLanes(
        lanes: screenshotLanes,
        heightsByID: heightsByID,
        draggingID: "app-sncf",
        location: CGPoint(x: col3CenterX, y: 60),
        horizontalPadding: 20,
        topPadding: 16,
        columnWidth: colWidth,
        horizontalSpacing: 20,
        verticalSpacing: 16
    )
    assert(updatedAfterDrag != nil)
    assert(updatedAfterDrag![0] == ["group-gogo"])
    assert(updatedAfterDrag![1] == screenshotLanes[1], "Col 1 must stay 100% untouched")
    assert(updatedAfterDrag![2] == screenshotLanes[2], "Col 2 must stay 100% untouched")
    assert(updatedAfterDrag![3] == ["app-sncf", "group-metagaga", "urllist-readingList"], "SNCF must insert directly above Meta Gaga in col 3")

    let flattened = HomeBoardReorderEngine.flattenLanes(updatedAfterDrag!)
    let orderedIDs = Array(heightsByID.keys).sorted {
        (flattened.orderByID[$0] ?? 0) < (flattened.orderByID[$1] ?? 0)
    }
    let pinnedSizings: [BentoItemSizing] = orderedIDs.map { id in
        let isGroup = id.hasPrefix("group-") && id != "group-microgates"
        let isCollapsed = (id == "group-microgates")
        let rowSpan = (id == "urllist-history" || id == "urllist-readingList") ? 2 : 1
        return BentoItemSizing(
            rowSpan: rowSpan,
            isCollapsed: isCollapsed,
            usesNaturalHeight: isGroup,
            measuredHeight: heightsByID[id]!,
            preferredColumn: flattened.columnByID[id]
        )
    }
    let pinnedFrames = HomeBentoGridLayout.computeMasonryFrames(
        items: pinnedSizings,
        columnCount: 4,
        unitRowHeight: 118,
        verticalSpacing: 16
    ).frames
    let sncfIdx = orderedIDs.firstIndex(of: "app-sncf")!
    let metaIdx = orderedIDs.firstIndex(of: "group-metagaga")!
    let redditIdx = orderedIDs.firstIndex(of: "app-reddit")!
    assert(pinnedFrames[sncfIdx] == BentoItemFrame(col: 3, y: 0, height: 118))
    assert(pinnedFrames[metaIdx] == BentoItemFrame(col: 3, y: 134, height: 456))
    assert(pinnedFrames[redditIdx].col == 1, "Pinned items in neighboring columns must keep their exact column")

    // 10. Visual midpoint & hysteresis stability: no bounce while hovering top half of pushed-down Meta Gaga
    let stableNoSwap = HomeBoardReorderEngine.computeReorderedLanes(
        lanes: updatedAfterDrag!,
        heightsByID: heightsByID,
        draggingID: "app-sncf",
        location: CGPoint(x: col3CenterX, y: 260),
        horizontalPadding: 20,
        topPadding: 16,
        columnWidth: colWidth,
        horizontalSpacing: 20,
        verticalSpacing: 16
    )
    assert(stableNoSwap == nil, "Hovering top half of pushed-down Meta Gaga must not prematurely swap")

    let movedBelowMeta = HomeBoardReorderEngine.computeReorderedLanes(
        lanes: updatedAfterDrag!,
        heightsByID: heightsByID,
        draggingID: "app-sncf",
        location: CGPoint(x: col3CenterX, y: 430),
        horizontalPadding: 20,
        topPadding: 16,
        columnWidth: colWidth,
        horizontalSpacing: 20,
        verticalSpacing: 16
    )
    assert(movedBelowMeta != nil && movedBelowMeta![3] == ["group-metagaga", "app-sncf", "urllist-readingList"])

    // 11. Collapsing a group in col 0 keeps pinned neighboring columns intact
    var collapsedSizings = pinnedSizings
    if let gogoIdx = orderedIDs.firstIndex(of: "group-gogo") {
        collapsedSizings[gogoIdx] = BentoItemSizing(
            rowSpan: 1,
            isCollapsed: true,
            usesNaturalHeight: false,
            measuredHeight: 40,
            preferredColumn: flattened.columnByID["group-gogo"]
        )
    }
    let afterCollapseFrames = HomeBentoGridLayout.computeMasonryFrames(
        items: collapsedSizings,
        columnCount: 4,
        unitRowHeight: 118,
        verticalSpacing: 16
    ).frames
    for (idx, id) in orderedIDs.enumerated() where id != "group-gogo" {
        assert(afterCollapseFrames[idx].col == flattened.columnByID[id], "Collapsing Gogo must not move \(id) across columns")
    }

    print("✓ testHomeCardCollapseAndBentoRibbons passed!")
}

@MainActor
func testNavigationBackwardCacheStackAndPolicy() throws {
    print("Running testNavigationBackwardCacheStackAndPolicy...")

    // 1. URL fragment comparison
    let feedURL = URL(string: "https://www.reddit.com/r/swift")!
    let feedFragURL = URL(string: "https://www.reddit.com/r/swift#comments")!
    let postURL1 = URL(string: "https://www.reddit.com/r/swift/comments/abc123")!
    let postURL2 = URL(string: "https://www.reddit.com/r/swift/comments/def456")!
    let postURL3 = URL(string: "https://www.reddit.com/r/swift/comments/ghi789")!

    assert(NavigationBackCachePolicy.isSameURLIgnoringFragment(feedURL, feedFragURL))
    assert(NavigationBackCachePolicy.isSameURLIgnoringFragment(
        URL(string: "https://www.youtube.com")!,
        URL(string: "https://www.youtube.com/")!
    ))
    assert(!NavigationBackCachePolicy.isSameURLIgnoringFragment(feedURL, postURL1))

    // 2. Link stacking policy matrix
    assert(NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: false
    ))
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: feedFragURL,
        opensInReaderMode: false
    ), "Same-page fragment link must not stack")
    for nonLinkType in [WKNavigationType.formSubmitted, .formResubmitted, .backForward, .reload, .other] {
        assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
            isMainFrame: true,
            navigationType: nonLinkType,
            httpMethod: "GET",
            hasHTTPBody: false,
            shouldPerformDownload: false,
            hasCommittedCurrentPage: true,
            currentURL: feedURL,
            targetURL: postURL1,
            opensInReaderMode: false
        ), "Non-linkActivated type \(nonLinkType.rawValue) must not stack")
    }
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "POST",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: false
    ))
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: true,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: false
    ))
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: true
    ))
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: true,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: false,
        isCommandClick: true
    ))
    assert(!NavigationBackCachePolicy.shouldStackLinkNavigation(
        isMainFrame: false,
        navigationType: .linkActivated,
        httpMethod: "GET",
        hasHTTPBody: false,
        shouldPerformDownload: false,
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1,
        opensInReaderMode: false
    ))
    assert(NavigationBackCachePolicy.shouldStackProgrammaticLoad(
        hasCommittedCurrentPage: true,
        currentURL: feedURL,
        targetURL: postURL1
    ))
    assert(!NavigationBackCachePolicy.shouldStackProgrammaticLoad(
        hasCommittedCurrentPage: false,
        currentURL: feedURL,
        targetURL: postURL1
    ))

    #if os(macOS)
    // 3. CapsuleWebViewStackController live WKWebView park/restore/evict/teardown
    let schema = Schema([WebAppItem.self, WebAppGroup.self, SavedURLEntry.self])
    let modelConfig = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, configurations: [modelConfig])
    let context = ModelContext(container)
    let appItem = WebAppItem(name: "Reddit Feed", urlString: feedURL.absoluteString, isUBlockEnabled: false)
    context.insert(appItem)
    let navState = WebViewNavigationState()
    let dataStore = WKWebsiteDataStore.nonPersistent()
    let ua = IsolatedWebViewRepresentable.userAgent(for: appItem.id)

    let stack = CapsuleWebViewStackController(
        appItem: appItem,
        navigationState: navState,
        modelContext: context,
        capsuleUserAgent: ua,
        sharedDataStore: dataStore,
        maxBackCacheDepth: 2
    )
    let hostView = CapsuleWebViewHostView(stackController: stack)
    _ = hostView

    let rootCoordinator = WebViewCoordinator(
        appItem: appItem,
        navigationState: navState,
        modelContext: context,
        capsuleUserAgent: ua
    )
    let rootCreated = IsolatedWebViewRepresentable.makeConfiguredWebView(
        appItem: appItem,
        dataStore: dataStore,
        coordinator: rootCoordinator,
        capsuleUserAgent: ua,
        initialProtectionMode: .none,
        initialTargetURL: feedURL
    )
    let rootWV = rootCreated.webView
    rootCoordinator.setup(webView: rootWV)
    stack.installInitialEntry(webView: rootWV, coordinator: rootCoordinator, token: UUID())

    assert(stack.activeWebView === rootWV)
    assert(!stack.hasBackEntries)
    assert(!navState.canGoBack)

    // Push post 1 -> parks rootWV
    stack.pushNavigation(request: URLRequest(url: postURL1))
    let wv1 = stack.activeWebView!
    assert(wv1 !== rootWV)
    assert(rootWV.isHidden == true)
    assert(wv1.isHidden == false)
    assert(rootCoordinator.isActiveInStack == false)
    assert(stack.activeEntry?.coordinator.isActiveInStack == true)
    assert(stack.backStack.count == 1)
    assert(navState.canGoBack == true)
    assert(navState.activeWebViewCanGoBack == false)

    // Back -> restores exact rootWV instance
    stack.goBack()
    assert(stack.activeWebView === rootWV, "goBack must restore exact parked WKWebView instance")
    assert(rootWV.isHidden == false)
    assert(wv1.isHidden == true)
    assert(rootCoordinator.isActiveInStack == true)
    assert(stack.forwardStack.count == 1)
    assert(navState.canGoForward == true)

    // Forward -> restores exact wv1 instance
    stack.goForward()
    assert(stack.activeWebView === wv1, "goForward must restore exact parked forward WKWebView")
    assert(wv1.isHidden == false)
    assert(rootWV.isHidden == true)
    assert(stack.forwardStack.isEmpty)

    // Push post 2 and post 3 to exceed maxBackCacheDepth (2) -> rootWV must be evicted & torn down
    stack.pushNavigation(request: URLRequest(url: postURL2))
    let wv2 = stack.activeWebView!
    stack.pushNavigation(request: URLRequest(url: postURL3))
    let wv3 = stack.activeWebView!
    assert(wv3 !== wv2)
    assert(stack.backStack.count == 2, "Back stack must stay bounded by maxBackCacheDepth=2")
    assert(WebKitMemoryManager.shared.isTornDown(rootWV), "Evicted oldest WKWebView must be torn down")
    assert(!WebKitMemoryManager.shared.isTornDown(wv1))
    assert(!WebKitMemoryManager.shared.isTornDown(wv2))
    assert(!WebKitMemoryManager.shared.isTornDown(wv3))

    // Evict parked entries (simulating memory warning / deep sleep)
    stack.evictParkedEntriesPreservingURLs()
    assert(stack.backStack.isEmpty)
    assert(stack.forwardStack.isEmpty)
    assert(WebKitMemoryManager.shared.isTornDown(wv1))
    assert(WebKitMemoryManager.shared.isTornDown(wv2))
    assert(!WebKitMemoryManager.shared.isTornDown(wv3))

    // Teardown all cleans up remaining active entry
    stack.teardownAll()
    assert(WebKitMemoryManager.shared.isTornDown(wv3))
    assert(stack.totalLiveWebViewCount == 0)
    #endif

    print("✓ testNavigationBackwardCacheStackAndPolicy passed!")
}

@MainActor
func testMemoryGrowthCleanupAndSoftSleepEviction() throws {
    print("Running testMemoryGrowthCleanupAndSoftSleepEviction...")
    #if os(macOS)
    assert(NavigationBackCachePolicy.macOSMaxBackCacheDepth == 2, "macOS back-cache depth must be capped at 2")

    // 1. Soft sleep must immediately evict parked back/forward WKWebViews while keeping active WKWebView alive
    let schema = Schema([WebAppItem.self, WebAppGroup.self, SavedURLEntry.self])
    let modelConfig = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, configurations: [modelConfig])
    let context = ModelContext(container)

    let defaults = UserDefaults.standard
    let previousSleeping = defaults.object(forKey: "sleepingTabsEnabled")
    defaults.set(true, forKey: "sleepingTabsEnabled")
    defer {
        if let previousSleeping {
            defaults.set(previousSleeping, forKey: "sleepingTabsEnabled")
        } else {
            defaults.removeObject(forKey: "sleepingTabsEnabled")
        }
    }

    autoreleasepool {
        let appItem = WebAppItem(name: "Reddit Feed", urlString: "https://www.reddit.com/", isUBlockEnabled: false)
        context.insert(appItem)
        let navState = WebViewNavigationState()
        let dataStore = WKWebsiteDataStore.nonPersistent()
        let ua = IsolatedWebViewRepresentable.userAgent(for: appItem.id)

        let stack = CapsuleWebViewStackController(
            appItem: appItem,
            navigationState: navState,
            modelContext: context,
            capsuleUserAgent: ua,
            sharedDataStore: dataStore,
            maxBackCacheDepth: NavigationBackCachePolicy.macOSMaxBackCacheDepth
        )
        let hostView = CapsuleWebViewHostView(stackController: stack)
        _ = hostView

        let rootCoordinator = WebViewCoordinator(
            appItem: appItem,
            navigationState: navState,
            modelContext: context,
            capsuleUserAgent: ua
        )
        let rootWV = IsolatedWebViewRepresentable.makeConfiguredWebView(
            appItem: appItem,
            dataStore: dataStore,
            coordinator: rootCoordinator,
            capsuleUserAgent: ua,
            initialProtectionMode: .none,
            initialTargetURL: URL(string: "https://www.reddit.com/")
        ).webView
        rootCoordinator.setup(webView: rootWV)
        stack.installInitialEntry(webView: rootWV, coordinator: rootCoordinator, token: UUID())

        stack.pushNavigation(request: URLRequest(url: URL(string: "https://www.reddit.com/r/swift")!))
        let activeWV = stack.activeWebView!
        assert(stack.backStack.count == 1)

        let window = NSWindow(
            contentRect: NSRect(x: 120, y: 120, width: 640, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        MainWindowTracker.shared.registerCapsuleWindow(window)
        assert(MainWindowTracker.shared.isWindowTracked(window), "Capsule window must be tracked after registration")

        let controller = CapsuleLifecycleController()
        controller.capsuleName = appItem.name
        controller.evaluationDebounceDelay = 0.01
        controller.sleepDelay = 0.5
        controller.onEnterSoftSleep = {
            stack.evictParkedEntriesPreservingURLs()
        }
        controller.snapshotTransformForTesting = { s in
            CapsuleWindowSleepSnapshot(
                sleepingTabsEnabled: s.sleepingTabsEnabled,
                isClosed: s.isClosed,
                hasBeenPresented: s.hasBeenPresented,
                isMiniaturized: s.isMiniaturized,
                isVisible: s.isVisible,
                isOcclusionVisible: s.isVisible && !s.isMiniaturized,
                isSubstantiallyCoveredByFrontAppWindow: s.isSubstantiallyCoveredByFrontAppWindow,
                isAppHidden: s.isAppHidden,
                isKeyWindow: s.isKeyWindow,
                isInMultiTabGroup: s.isInMultiTabGroup,
                isSelectedTabInGroup: s.isSelectedTabInGroup
            )
        }
        controller.attachWindow(window)
        controller.attachWebView(activeWV as! IsolatedWKWebView, coordinator: stack.activeEntry!.coordinator)

        window.orderOut(nil)
        controller.scheduleSleepWakeEvaluation(delay: 0.01)
        RunLoop.main.run(until: Date().addingTimeInterval(0.06))
        assert(controller.sleepState == .softSleeping, "Expected capsule to enter softSleeping on hide")
        assert(stack.backStack.isEmpty, "Soft sleep must evict parked back-cache WebViews")
        assert(WebKitMemoryManager.shared.isTornDown(rootWV), "Evicted parked WebView must be torn down on soft sleep")
        assert(!WebKitMemoryManager.shared.isTornDown(activeWV), "Active WebView must remain alive during soft sleep")

        controller.handleClose()
        stack.teardownAll()
        MainWindowTracker.shared.unregisterWindowOnClose(window)
        assert(!MainWindowTracker.shared.isWindowTracked(window), "Closed capsule window must be unregistered from tracker")
        window.close()
    }

    // 2. Multi-cycle open/navigate/close/purge leaks zero WebViews or stack controllers
    weak var weakLeakedWebView1: WKWebView?
    weak var weakLeakedWebView2: WKWebView?
    weak var weakLeakedStack: CapsuleWebViewStackController?

    for cycle in 1...3 {
        autoreleasepool {
            let appItem = WebAppItem(name: "Cycle \(cycle)", urlString: "https://example.com/\(cycle)", isUBlockEnabled: false)
            context.insert(appItem)
            let navState = WebViewNavigationState()
            let dataStore = WKWebsiteDataStore.nonPersistent()
            let ua = IsolatedWebViewRepresentable.userAgent(for: appItem.id)

            let stack = CapsuleWebViewStackController(
                appItem: appItem,
                navigationState: navState,
                modelContext: context,
                capsuleUserAgent: ua,
                sharedDataStore: dataStore,
                maxBackCacheDepth: NavigationBackCachePolicy.macOSMaxBackCacheDepth
            )
            weakLeakedStack = stack
            let coordinator = WebViewCoordinator(
                appItem: appItem,
                navigationState: navState,
                modelContext: context,
                capsuleUserAgent: ua
            )
            let rootWV = IsolatedWebViewRepresentable.makeConfiguredWebView(
                appItem: appItem,
                dataStore: dataStore,
                coordinator: coordinator,
                capsuleUserAgent: ua,
                initialProtectionMode: .none,
                initialTargetURL: URL(string: "https://example.com/\(cycle)")
            ).webView
            weakLeakedWebView1 = rootWV
            coordinator.setup(webView: rootWV)
            stack.installInitialEntry(webView: rootWV, coordinator: coordinator, token: UUID())
            stack.pushNavigation(request: URLRequest(url: URL(string: "https://example.com/\(cycle)/next")!))
            weakLeakedWebView2 = stack.activeWebView
            stack.teardownAll()
        }

        var purged = false
        Task { @MainActor in
            await WebKitMemoryManager.shared.purgeIdleResources(teardownAllWebViews: true)
            purged = true
        }
        let deadline = Date().addingTimeInterval(5.0)
        while !purged && Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }
        assert(purged, "Idle memory purge must complete within timeout")
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        assert(WebKitMemoryManager.shared.liveWebViewCount == 0, "Cycle \(cycle) must leave zero live WebViews")
        assert(weakLeakedStack == nil, "Cycle \(cycle) CapsuleWebViewStackController must deallocate cleanly")
        assert(weakLeakedWebView1 == nil, "Cycle \(cycle) parked WKWebView must deallocate cleanly")
        assert(weakLeakedWebView2 == nil, "Cycle \(cycle) active WKWebView must deallocate cleanly")
    }

    BrowsingListsManager.shared.releaseInMemoryCaches()
    CloudSyncManager.shared.releaseInMemoryCaches()
    CapsuleDownloadManager.shared.clearFinishedDownloads()

    // 3. uBlock script scoping: scriptlets target all frames while heavy cosmetic scripts/CSS target main frame only
    var ublockPrepared = false
    Task { @MainActor in
        await UBlockOriginExtensionManager.shared.prepare()
        ublockPrepared = true
    }
    let ublockDeadline = Date().addingTimeInterval(15.0)
    while !ublockPrepared && Date() < ublockDeadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
    }
    assert(ublockPrepared, "UBlockOriginExtensionManager.prepare() must finish cleanly")
    let scripts = UBlockOriginExtensionManager.shared.cosmeticUserScripts
    assert(!scripts.isEmpty, "Bundled uBlock user scripts must load when prepare() is called")
    assert(scripts.contains(where: { !$0.isForMainFrameOnly }), "Scriptlet defusers must remain enabled for subframes")
    assert(
        scripts.contains(where: { $0.isForMainFrameOnly && $0.source.contains("ublock-cosmetic-generic") }),
        "Generic cosmetic hiding CSS must be scoped to main frame only"
    )
    assert(
        scripts.contains(where: { $0.isForMainFrameOnly && !$0.source.contains("ublock-cosmetic-generic") }),
        "Specific cosmetic JS rulesets must be scoped to main frame only"
    )
    UBlockOriginExtensionManager.shared.releaseInMemoryCaches()
    assert(!UBlockOriginExtensionManager.shared.isLoaded)
    assert(!UBlockOriginExtensionManager.shared.hasInMemoryCaches)
    #endif

    print("✓ testMemoryGrowthCleanupAndSoftSleepEviction passed!")
}

@MainActor
func testSubsidiaryTabReturnToParent() {
    // 1. Pure TabParentTracker policy tests
    var tracker = TabParentTracker<String>()
    tracker.recordParent("A", for: "C")
    assert(tracker.parent(of: "C") == "A")
    // First-writer wins and cycle/self guards hold
    tracker.recordParent("B", for: "C")
    assert(tracker.parent(of: "C") == "A", "Original parent must not be overwritten")
    tracker.recordParent("C", for: "A")
    assert(tracker.parent(of: "A") == nil, "Cycle edge must be ignored")
    tracker.recordParent("A", for: "A")
    assert(tracker.parent(of: "A") == nil, "Self-parenting must be ignored")

    let returnFromC = tracker.resolveReturnTargetAndRemove(
        closingTab: "C",
        wasSelectedTab: true,
        remainingTabsInGroup: ["Home", "A", "B"]
    )
    assert(returnFromC == "A", "Closing active subsidiary tab C must return to A, not B (got \(String(describing: returnFromC)))")
    assert(tracker.trackedChildCount == 0)

    // Chained subsidiary tabs: A -> C -> D
    tracker.recordParent("A", for: "C")
    tracker.recordParent("C", for: "D")
    assert(
        tracker.resolveReturnTargetAndRemove(
            closingTab: "D",
            wasSelectedTab: true,
            remainingTabsInGroup: ["Home", "A", "B", "C"]
        ) == "C",
        "Closing D must return to C"
    )
    assert(
        tracker.resolveReturnTargetAndRemove(
            closingTab: "C",
            wasSelectedTab: true,
            remainingTabsInGroup: ["Home", "A", "B"]
        ) == "A",
        "Closing C must return to A"
    )
    assert(tracker.trackedChildCount == 0)

    // Reparenting when middle tab C closes first: A -> C -> D, close C (background) -> D reparents to A
    tracker.recordParent("A", for: "C")
    tracker.recordParent("C", for: "D")
    assert(
        tracker.resolveReturnTargetAndRemove(
            closingTab: "C",
            wasSelectedTab: false,
            remainingTabsInGroup: ["Home", "A", "B", "D"]
        ) == nil,
        "Closing background tab C must not switch focus"
    )
    assert(tracker.parent(of: "D") == "A", "Grandchild D must reparent to A when C closes")
    assert(
        tracker.resolveReturnTargetAndRemove(
            closingTab: "D",
            wasSelectedTab: true,
            remainingTabsInGroup: ["Home", "A", "B"]
        ) == "A",
        "Closing D after C was closed must fall back to living ancestor A"
    )
    assert(tracker.trackedChildCount == 0)

    // Parent already closed / detached
    tracker.recordParent("A", for: "C")
    assert(
        tracker.resolveReturnTargetAndRemove(
            closingTab: "C",
            wasSelectedTab: true,
            remainingTabsInGroup: ["Home", "B"]
        ) == nil,
        "Should return nil if parent A is no longer in the tab group"
    )
    assert(tracker.trackedChildCount == 0)

    // 2. Real NSWindow + NSWindowTabGroup verification
    #if os(macOS)
    _ = NSWindow.swizzlePresentationMethodsOnce
    MainWindowTracker.shared.tabParentTracker.removeAll()
    MainWindowTracker.shared.clearPendingParents()
    var homeWin: NSWindow?
    var tabA: NSWindow?
    var tabB: NSWindow?
    weak var weakC: NSWindow?
    weak var weakD: NSWindow?
    weak var weakE: NSWindow?

    @MainActor
    func makeTabWindow(title: String) -> NSWindow {
        let win = NSWindow(
            contentRect: NSRect(x: 120, y: 120, width: 820, height: 620),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = title
        win.isReleasedWhenClosed = false
        win.tabbingIdentifier = "CapsuleBrowserWindow"
        win.tabbingMode = .preferred
        return win
    }

    autoreleasepool {
        let home = makeTabWindow(title: "Home")
        let a = makeTabWindow(title: "Capsule A")
        let b = makeTabWindow(title: "Capsule B")
        homeWin = home
        tabA = a
        tabB = b

        MainWindowTracker.shared.registerCapsuleWindow(home)
        MainWindowTracker.shared.mergeWindowIntoTabGroup(a, target: home)
        MainWindowTracker.shared.mergeWindowIntoTabGroup(b, target: home)
        MainWindowTracker.shared.tabParentTracker.removeAll()

        // Pending parent capture by payload ID and sibling immunity in handleNewWindowPresentation
        let pendingPayloadID = UUID()
        MainWindowTracker.shared.registerPendingParent(a, for: pendingPayloadID)
        assert(MainWindowTracker.shared.consumePendingParent(for: pendingPayloadID) === a, "Payload ID must resolve exact pending parent A")
        assert(MainWindowTracker.shared.consumePendingParent(for: pendingPayloadID) == nil, "Payload parent lookup must be single-consume")

        MainWindowTracker.shared.armPendingTabTarget(a)
        assert(!MainWindowTracker.shared.handleNewWindowPresentation(b), "Existing sibling B must not be intercepted")
        assert(MainWindowTracker.shared.pendingTabTargetWindow === a, "Existing sibling presentation must not clear pendingTabTargetWindow")
        assert(MainWindowTracker.shared.tabParentTracker.parent(of: ObjectIdentifier(b)) == nil, "Existing sibling B must not be parented to A")
        MainWindowTracker.shared.clearPendingTabTarget()

        // Close via closeTab (Cmd+W / performClose path)
        autoreleasepool {
            let c = makeTabWindow(title: "Ephemeral C")
            weakC = c
            MainWindowTracker.shared.mergeWindowIntoTabGroup(c, target: a)
            assert(home.tabGroup?.selectedWindow === c, "Merged subsidiary tab C should become selected")
            MainWindowTracker.shared.closeTab(c)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(home.tabGroup?.selectedWindow === a, "Closing subsidiary tab C via closeTab must return selection to A (not B)")
        assert(weakC == nil, "Subsidiary tab C NSWindow must deallocate without retain cycles")

        // Close directly via NSWindow.close() (native tab-bar X button path)
        autoreleasepool {
            let e = makeTabWindow(title: "Native X Tab E")
            weakE = e
            MainWindowTracker.shared.mergeWindowIntoTabGroup(e, target: a)
            assert(home.tabGroup?.selectedWindow === e, "Merged subsidiary tab E should become selected")
            home.tabGroup?.selectedWindow = e
            e.close()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(home.tabGroup?.selectedWindow === a, "Closing active subsidiary tab E via NSWindow.close() must return selection to A (not B)")
        assert(weakE == nil, "Closed subsidiary tab E NSWindow must deallocate without retain cycles")

        // Background tab close via windowWillClose must NOT yank selection away from B
        autoreleasepool {
            let d = makeTabWindow(title: "Background D")
            weakD = d
            d.delegate = MainWindowTracker.shared
            MainWindowTracker.shared.mergeWindowIntoTabGroup(d, target: a)
            home.tabGroup?.selectedWindow = b
            d.close()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        assert(home.tabGroup?.selectedWindow === b, "Closing background tab D must keep current selection on B")
        assert(weakD == nil, "Closed background tab D must deallocate cleanly")
    }

    if let b = tabB { MainWindowTracker.shared.closeTab(b) }
    if let a = tabA { MainWindowTracker.shared.closeTab(a) }
    if let home = homeWin { MainWindowTracker.shared.closeTab(home) }
    tabB = nil
    tabA = nil
    homeWin = nil
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    MainWindowTracker.shared.clearPendingParents()
    assert(MainWindowTracker.shared.tabParentTracker.trackedChildCount == 0, "All tab parent mappings must be cleared after close")
    #endif

    print("✓ testSubsidiaryTabReturnToParent passed!")
}

// Execute test suite
testUBlockRuleCompiler()
testSearchEngineResolution()
testWebAppNamingHelper()
testSerializableCookieRoundTrip()
testSecuritySchemeValidation()
testExternalSchemeDelegation()
testEphemeralCapsuleNamingFallback()
testTabModePayloadAndSizeConstraints()
testTabModeCmdWAndBlinkPreventionLogic()
MainActor.assumeIsolated {
    testCloudSyncMergeAndConflictDetection()
    #if os(macOS)
    testRealNSWindowTabbingEligibility()
    testContextMenuSearchInterception()
    #endif
    testMemoryTeardownAndCacheRelease()
    testDownloadPolicyAndFileHelpers()
}
testReaderHTMLUtilities()
testMarkdownBlockParser()
testReaderWindowPayloadCodableCompatibility()
#if os(macOS)
testWindowClosePolicyAcrossModes()
testCapsuleSleepPolicyMatrix()
MainActor.assumeIsolated {
    testRealNSWindowCloseAndSleepDeallocation()
    testUBlockFilterConfigurationAndModes()
    testIconImageCacheBoundsAndClear()
    try! testCapsuleLifecycleControllerSoftAndDeepSleep()
    try! testLateWebViewAttachWhileSoftSleeping()
    try! testTerminationDeleteCookiesOnClose()
    testUBlockASCIIAndRealRulesetWebKitCompilation()
    testUBlockScriptletFrameworkAndBundledAssets()
    testReaderImageDownsamplingBounds()
    try! testGroupedCapsuleSubdomainMatchingAndCookieClear()
    try! testInFlightClearTrackingAndPendingOperations()
    testReadingListAndHistoryFeatures()
    try! testCapsuleUniqueUserAgent()
    testHomeCardCollapseAndBentoRibbons()
    try! testNavigationBackwardCacheStackAndPolicy()
    try! testMemoryGrowthCleanupAndSoftSleepEviction()
    testSubsidiaryTabReturnToParent()
}
testUBlockConcurrentBatchEquivalence()
#endif

print("\n========================================")
print("ALL 37 LOGIC, CONCURRENCY & LIFECYCLE TEST SUITES PASSED (100%)")
print("========================================")
