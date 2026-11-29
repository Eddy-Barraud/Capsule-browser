# Graph Report - isowebapps  (2026-11-29)

## Corpus Check
- 118 files · ~131,155 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: .entitlements 2, .plist 1)

## Summary
- 1794 nodes · 3746 edges · 299 communities (55 shown, 244 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 397 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `c6b09ca0`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- WebAppContainerView
- GeneralSettingsView
- IsolatedWebViewRepresentable
- AppDelegate
- ReaderHTMLUtilities
- IsolatedCookieManager
- CapsuleLifecyclePolicy.swift
- IsolatedWKWebView
- CapsuleLifecycleController
- CapsuleDownloadManager
- MarkdownBlockParser
- WebViewCoordinator
- IconImageCache
- AISummarizer
- UBlockOriginExtensionManager
- MarkdownImageView
- HomeGridItem
- WebKitMemoryManager
- .body
- SafariView
- Foundation
- ICloudSyncConflictAlertModifier
- MainWindowTracker
- .domainName
- .iOSContent
- YouTubeContentBlocker
- SavedURLListKind
- WebViewNavigationState
- CloudSyncManager
- ContentView
- CapsuleSnapshot
- View
- WebAppItem
- CapsuleDownloadItem
- State
- WebAppGroupTileView
- PendingDownloadPrompt
- GroupSettingsSheet
- .resetICloudData
- scriptlet-isolated-begin.js
- .desiredProtectionMode
- .enterSleepIfEligible
- IOSFolderPickerCoordinator
- SummaryDropdownView
- Double
- CapsuleSleepPolicy
- HomeSearchBarView
- scriptlet-main-begin.js
- CapsuleSleepState
- HomeBentoGridLayout
- BrowsingListsManager
- JSONPath
- WebAppGroup
- String
- NSWindow
- YouTubeAVKitPlayerView
- Equatable
- .macOSContent
- SavedURLEntryRowView
- WindowAccessor
- SwiftData
- SwiftUI
- SavedURLEntry
- safeSelf
- parsePropertiesToMatchFn
- CapsuleWindowHostView
- jsonEditFetchResponseFn
- URL
- CapsuleWindowPayload
- ArglistParser
- isowebappsApp
- YouTubeFreeSupport.swift
- Image
- preventSetInterval
- State
- SavedURLLaunchTarget

## God Nodes (most connected - your core abstractions)
1. `CloudSyncManager` - 85 edges
2. `WebAppItem` - 67 edges
3. `safeSelf()` - 57 edges
4. `MainWindowTracker` - 54 edges
5. `NSWindow` - 50 edges
6. `WebAppContainerView` - 49 edges
7. `CapsuleDownloadManager` - 49 edges
8. `WebViewCoordinator` - 42 edges
9. `CapsuleLifecycleController` - 40 edges
10. `IsolatedCookieManager` - 38 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/CapsuleDownloadViews.swift → Utilities/PlatformAdapters.swift
- `.statusIcon` --calls--> `Image`  [INFERRED]
  Views/Capsule/CapsuleDownloadViews.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/TopControlsBar.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Components/MacOSSectionCard.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Reader/MarkdownBlockViews.swift → Utilities/PlatformAdapters.swift

## Import Cycles
- None detected.

## Communities (299 total, 244 thin omitted)

### Community 1 - "WebAppContainerView"
Cohesion: 0.11
Nodes (7): .activeRecordableURLString, .isCurrentURLInReadingList, .isReaderCurrentlyLoading, WebAppContainerView, .body, .hostingWindow, .shouldShowReaderOverlay

### Community 2 - "GeneralSettingsView"
Cohesion: 0.05
Nodes (34): WindowPresentationMode, .iconName, .id, .next, separateWindows, singleWindow, tabs, .title (+26 more)

### Community 5 - "ReaderHTMLUtilities"
Cohesion: 0.06
Nodes (25): HTMLToMarkdown, BackgroundCaptureReadiness, notReadyYet, readyImmediately, requiresHumanVerification, usableAfterSettle, ReaderHTMLCapture, ReaderHTMLUtilities (+17 more)

### Community 6 - "IsolatedCookieManager"
Cohesion: 0.11
Nodes (4): IsolatedCookieManager, .hasPendingClears, .hasPendingOperations, .hasPendingSaves

### Community 7 - "CapsuleLifecyclePolicy.swift"
Cohesion: 0.16
Nodes (10): CoreGraphics, CapsuleSleepEvaluation, awake, ignoreNotYetPresented, sleep, CapsuleWindowClosePolicy, WindowClosePolicyAction, closeAllAppWindows (+2 more)

### Community 9 - "IsolatedWKWebView"
Cohesion: 0.11
Nodes (4): IsolatedWKWebView, .hasActiveAudioPlayback, .isDisplayingYouTube, .isInHTMLFullscreen

### Community 18 - "CapsuleLifecycleController"
Cohesion: 0.15
Nodes (3): CapsuleLifecycleController, .isClosed, .isDeepSleeping

### Community 25 - "MarkdownBlockParser"
Cohesion: 0.14
Nodes (7): ParsedImageMatch, ListKind, ordered, unordered, ParsedListMarker, MarkdownBlockParser, CodeFenceOpen

### Community 30 - "AISummarizer"
Cohesion: 0.14
Nodes (8): AISummarizer, .isAvailable, WebPageSummaryError, emptyContent, .errorDescription, generationFailed, modelUnavailable, webViewUnavailable

### Community 36 - "UBlockOriginExtensionManager"
Cohesion: 0.06
Nodes (13): LoadedScriptPayload, PreparedRulesetPayload, ScriptLoadSpec, UBlockFilterConfiguration, .activeRulesetIDs, .anyFilterListEnabled, .effectiveAnnoyances, .effectiveCosmeticHiding (+5 more)

### Community 38 - "MarkdownImageView"
Cohesion: 0.13
Nodes (9): MarkdownImageView, .body, .candidateURLs, .imageContent, .linkURL, .resolvedCaption, .taskIdentity, ReaderImageCache (+1 more)

### Community 52 - "WebKitMemoryManager"
Cohesion: 0.18
Nodes (3): WebKitMemoryManager, .hasOpenDeleteOnCloseCapsules, .liveWebViewCount

### Community 54 - "SafariView"
Cohesion: 0.17
Nodes (4): SafariServices, IdentifiableURL, SafariView, ShareSheet

### Community 55 - "Foundation"
Cohesion: 0.17
Nodes (5): CloudKit, Combine, CoreData, Foundation, FoundationModels

### Community 57 - "ICloudSyncConflictAlertModifier"
Cohesion: 0.12
Nodes (7): ICloudSyncConflictAlertModifier, .conflictAlertTitle, .isPresentedBinding, View, LiquidGlassButtonModifier, LiquidGlassCardModifier, View

### Community 58 - "MainWindowTracker"
Cohesion: 0.14
Nodes (3): .savedWindowSize, MainWindowTracker, .currentPresentationMode

### Community 61 - ".domainName"
Cohesion: 0.25
Nodes (3): .displayTitle, WebAppNamingHelper, .activeDomainTitle

### Community 62 - ".iOSContent"
Cohesion: 0.40
Nodes (3): YouTubeAVKitOverlayView, .body, .iOSContent

### Community 70 - "SavedURLListKind"
Cohesion: 0.10
Nodes (18): SavedURLListKind, .clearConfirmationMessage, .clearConfirmationTitle, .clearDestructiveActionTitle, .defaultDisplayOrder, .defaultEnabled, .displayOrderStorageKey, .emptyStateIcon (+10 more)

### Community 71 - "WebViewNavigationState"
Cohesion: 0.15
Nodes (7): IOSSolidBottomBar, .body, MacOSSolidBottomBar, .body, .resolvedCanGoBack, .resolvedCanGoForward, WebViewNavigationState

### Community 72 - "CloudSyncManager"
Cohesion: 0.09
Nodes (4): CloudSyncManager, .cloudStoreURL, .currentConflict, .localStoreURL

### Community 73 - "ContentView"
Cohesion: 0.16
Nodes (6): ContentView, .body, .hostingWindow, .homeScreenView, .isDragDropEnabled, .standaloneBentoLayout

### Community 74 - "CapsuleSnapshot"
Cohesion: 0.19
Nodes (4): CapsuleSnapshot, CapsuleSyncConflict, GroupSnapshot, SavedURLEntrySnapshot

### Community 75 - "View"
Cohesion: 0.06
Nodes (25): ReaderToggleButtonStyleModifier, SleepingCapsulePlaceholderView, .body, TopControlsBar, .body, .isYouTube, MarkdownBlockRow, .body (+17 more)

### Community 76 - "WebAppItem"
Cohesion: 0.16
Nodes (6): WebAppItem, WeakWebAppItemBox, OpenURLSheet, .body, .matchingApps, .otherApps

### Community 77 - "CapsuleDownloadItem"
Cohesion: 0.13
Nodes (11): .activeBannerItem, .hasActiveDownloads, CapsuleDownloadItem, .isActive, .isFinished, DownloadBannerView, .body, .statusIcon (+3 more)

### Community 78 - "State"
Cohesion: 0.19
Nodes (3): FaviconFetcher, AddWebAppSheet, .body

### Community 79 - "WebAppGroupTileView"
Cohesion: 0.18
Nodes (8): WebAppGroupTileView, .body, .uniqueSortedItems, WebAppTileSettingsMenu, .body, .readerLinksToggleTitle, WebAppTileView, .body

### Community 81 - "GroupSettingsSheet"
Cohesion: 0.14
Nodes (8): CapsuleActionRow, GroupSettingsSheet, .appsInOtherGroups, .availableStandaloneApps, .body, .groupItems, .iOSLayout, .macOSLayout

### Community 84 - "scriptlet-isolated-begin.js"
Cohesion: 0.11
Nodes (40): RFC-2616, RFC-6265, closeWindow(), getAllCookiesFn(), getAllLocalStorageFn(), getCookieFn(), getRandomTokenFn(), getSafeCookieValuesFn() (+32 more)

### Community 91 - "SummaryDropdownView"
Cohesion: 0.28
Nodes (3): SummaryDropdownView, .body, .uiOrNsWindowBackgroundColor

### Community 95 - "scriptlet-main-begin.js"
Cohesion: 0.09
Nodes (21): abortCurrentScript(), editObjectOnSetter(), freezeElementProperty(), jsonEditXhrResponse(), jsonEditXhrResponseFn(), modifyXhrResponseFn(), mpegdashPrune(), offIdleFn() (+13 more)

### Community 96 - "CapsuleSleepState"
Cohesion: 0.40
Nodes (5): CapsuleSleepState, awake, closed, deepSleeping, softSleeping

### Community 98 - "HomeBentoGridLayout"
Cohesion: 0.21
Nodes (5): BentoCellPlacement, BentoGridRowSpanKey, HomeBentoGridLayout, CacheData, View

### Community 99 - "BrowsingListsManager"
Cohesion: 0.17
Nodes (3): BrowsingListsManager, .isHistoryEnabled, .isReadingListEnabled

### Community 125 - "WebAppGroup"
Cohesion: 0.11
Nodes (8): HomeGridItem, app, .displayOrder, group, .id, urlList, WebAppGroup, HomeScreenLayoutSnapshot

### Community 138 - "String"
Cohesion: 0.23
Nodes (6): URLBarHistoryTracker, Action, cancelPending, idle, schedule, updateRecordedTitle

### Community 144 - "NSWindow"
Cohesion: 0.17
Nodes (4): NSWindow, .serializedFrame, WeakWindowBox, .body

### Community 177 - "Equatable"
Cohesion: 0.16
Nodes (17): MarkdownBlock, MarkdownBlockKind, blockquote, codeBlock, heading, image, orderedList, paragraph (+9 more)

### Community 194 - "SavedURLEntryRowView"
Cohesion: 0.21
Nodes (5): SavedURLEntryRowView, .body, .iconDataToRender, SavedURLListCardView, .body

### Community 236 - "SwiftData"
Cohesion: 0.26
Nodes (5): CryptoKit, SwiftData, UIKit, UniformTypeIdentifiers, WebKit

### Community 237 - "SwiftUI"
Cohesion: 0.17
Nodes (5): AppKit, ImageIO, SwiftUI, MacOSSectionCard, .body

### Community 238 - "SavedURLEntry"
Cohesion: 0.31
Nodes (3): SavedURLEntry, .displayURL, .listKind

### Community 241 - "safeSelf"
Cohesion: 0.11
Nodes (29): abortCurrentScriptFn(), abortOnPropertyRead(), abortOnPropertyWrite(), abortOnStackTrace(), adjustSetInterval(), adjustSetTimeout(), editObjectOnSetterFn(), evaldataPrune() (+21 more)

### Community 242 - "parsePropertiesToMatchFn"
Cohesion: 0.13
Nodes (23): collateFetchArgumentsFn(), generateContentFn(), jsonEditFetchRequest(), jsonEditFetchRequestFn(), jsonEditFetchResponse(), jsonEditFetchResponseFn(), jsonlEditFetchResponse(), jsonlEditFetchResponseFn() (+15 more)

### Community 245 - "CapsuleWindowHostView"
Cohesion: 0.18
Nodes (5): CapsuleWindowCloseObserver, CapsuleWindowHostView, .hostingWindow, .initialDomainTitle, .resolvedAppItem

### Community 246 - "jsonEditFetchResponseFn"
Cohesion: 0.22
Nodes (7): editInboundObjectFn(), jsonEdit(), jsonEditFn(), jsonlEditXhrResponse(), jsonlEditXhrResponseFn(), trustedEditInboundObject(), trustedJsonEdit()

### Community 247 - "URL"
Cohesion: 0.29
Nodes (6): ReaderHistoryStack, .canGoBack, .canGoForward, .currentURL, URL, .rootDomain

### Community 250 - "CapsuleWindowPayload"
Cohesion: 0.08
Nodes (14): CapsuleWindowPayload, CodingKeys, appId, instanceId, isSecondaryWindow, name, openAsTab, sourceFrame (+6 more)

### Community 254 - "ArglistParser"
Cohesion: 0.21
Nodes (6): ArglistParser, parseReplaceFn(), setConstant(), trustedOverrideElementMethod(), trustedReplaceArgument(), validateConstantFn()

### Community 258 - "YouTubeFreeSupport.swift"
Cohesion: 0.16
Nodes (7): AVFoundation, AVKit, ContentProtectionMode, none, uBlock, youTubeAdFree, WeakScriptMessageHandler

### Community 259 - "Image"
Cohesion: 0.15
Nodes (7): Image, .body, CapsuleIconView, .body, .emptyStateView, AddGroupSheet, .body

### Community 260 - "preventSetInterval"
Cohesion: 0.60
Nodes (3): preventSetInterval(), preventSetTimeout(), RangeParser

### Community 262 - "State"
Cohesion: 0.33
Nodes (6): State, awaitingPermission, cancelled, completed, downloading, failed

### Community 288 - "SavedURLLaunchTarget"
Cohesion: 0.33
Nodes (4): SavedURLLaunchTarget, ephemeralCapsule, existingCapsule, invalid

## Knowledge Gaps
- **183 isolated node(s):** `HTMLToMarkdown`, `liveWebView`, `fastHTMLFetch`, `invalidURL`, `httpError` (+178 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 666 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **244 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `URL` connect `URL` to `WebAppContainerView`, `GeneralSettingsView`, `IsolatedWebViewRepresentable`, `ReaderHTMLUtilities`, `IsolatedWKWebView`, `CapsuleDownloadManager`, `WebViewCoordinator`, `.webView`, `UBlockOriginExtensionManager`, `MarkdownImageView`, `YouTubeAVKitPlayerView`, `.macOSContent`, `SafariView`, `.iOSContent`, `YouTubeContentBlocker`, `WebViewNavigationState`, `CloudSyncManager`, `ContentView`, `View`, `CapsuleDownloadItem`, `State`, `PendingDownloadPrompt`, `.startDownload`, `.desiredProtectionMode`, `IOSFolderPickerCoordinator`, `BrowsingListsManager`, `SwiftData`?**
  _High betweenness centrality (0.129) - this node is a cross-community bridge._
- **Are the 11 inferred relationships involving `WebAppItem` (e.g. with `.migrateLegacyDefaultStoreIfNeeded()` and `.body`) actually correct?**
  _`WebAppItem` has 11 INFERRED edges - model-reasoned connections that need verification._
- **What connects `HTMLToMarkdown`, `liveWebView`, `fastHTMLFetch` to the rest of the system?**
  _183 weakly-connected nodes found - possible missing edges._
- **Should `.handleCloudKitEvent` be split into smaller, more focused modules?**
  _Cohesion score 0.12105263157894737 - nodes in this community are weakly interconnected._
- **Why does `CloudSyncManager` connect `CloudSyncManager` to `.handleCloudKitEvent`, `AppDelegate`, `ContentView`, `CapsuleSnapshot`, `WebAppItem`, `CapsuleLifecycleController`, `.resetICloudData`, `CapsuleWindowHostView`, `Foundation`, `.deduplicateStore`, `URL`, `ICloudSyncConflictAlertModifier`?**
  _High betweenness centrality (0.086) - this node is a cross-community bridge._
- **Should `WebAppContainerView` be split into smaller, more focused modules?**
  _Cohesion score 0.10666666666666667 - nodes in this community are weakly interconnected._
- **Why does `WebAppItem` connect `WebAppItem` to `SavedURLLaunchTarget`, `WebAppContainerView`, `BrowsingListsManager`, `IsolatedWebViewRepresentable`, `Image`, `IsolatedCookieManager`, `CloudSyncManager`, `ContentView`, `CapsuleSnapshot`, `View`, `State`, `WebAppGroupTileView`, `GroupSettingsSheet`, `.domainName`, `CapsuleWindowHostView`, `Foundation`, `WebViewCoordinator`, `WebAppGroup`?**
  _High betweenness centrality (0.057) - this node is a cross-community bridge._