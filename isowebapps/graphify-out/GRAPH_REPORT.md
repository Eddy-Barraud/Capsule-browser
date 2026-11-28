# Graph Report - isowebapps  (2026-11-28)

## Corpus Check
- 118 files · ~130,712 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: .entitlements 2, .plist 1)

## Summary
- 1788 nodes · 3729 edges · 311 communities (60 shown, 251 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 398 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `4d54ecea`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- WebAppContainerView
- GeneralSettingsView
- IsolatedWebViewRepresentable
- AppDelegate
- ReaderModeError
- IsolatedCookieManager
- CapsuleLifecyclePolicy.swift
- IsolatedWKWebView
- CapsuleLifecycleController
- CapsuleDownloadManager
- MarkdownBlockParser
- WebViewCoordinator
- View
- AISummarizer
- UBlockOriginExtensionManager
- MarkdownImageView
- HomeGridItem
- WebKitMemoryManager
- ReaderHTMLUtilities
- SafariView
- Foundation
- ICloudSyncConflictAlertModifier
- MainWindowTracker
- MacOSSectionCard
- YouTubeContentBlocker
- SavedURLListKind
- WebViewNavigationState
- CloudSyncManager
- ContentView
- CapsuleSnapshot
- MarkdownBlockRow
- WebAppItem
- CapsuleDownloadItem
- State
- WebAppGroupTileView
- PendingDownloadPrompt
- GroupSettingsSheet
- .resetICloudData
- scriptlet-isolated-begin.js
- TopControlsBar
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
- String
- .loadFastReader
- SavedURLEntryRowView
- WindowAccessor
- .body
- SwiftData
- SwiftUI
- SavedURLEntry
- safeSelf
- parsePropertiesToMatchFn
- SearchEngine
- CapsuleWindowHostView
- jsonEditFetchResponseFn
- URL
- proxyApplyFn
- CapsuleWindowPayload
- WindowPresentationMode
- WebViewNavigationState
- ArglistParser
- isowebappsApp
- BlockingMode
- WeakScriptMessageHandler
- DownloadBannerView
- preventSetInterval
- setConstantFn
- State
- OpenURLSheet
- SavedURLLaunchTarget
- YouTubeFreeSupport.swift

## God Nodes (most connected - your core abstractions)
1. `CloudSyncManager` - 85 edges
2. `WebAppItem` - 66 edges
3. `WebAppContainerView` - 63 edges
4. `safeSelf()` - 57 edges
5. `MainWindowTracker` - 54 edges
6. `NSWindow` - 50 edges
7. `CapsuleDownloadManager` - 49 edges
8. `WebViewCoordinator` - 41 edges
9. `CapsuleLifecycleController` - 39 edges
10. `ContentView` - 38 edges

## Surprising Connections (you probably didn't know these)
- `.emptyStateView` --calls--> `Image`  [INFERRED]
  Views/Home/ContentView+HomeScreen.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/TopControlsBar.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Components/MacOSSectionCard.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Reader/MarkdownBlockViews.swift → Utilities/PlatformAdapters.swift
- `.imageContent` --calls--> `Image`  [INFERRED]
  Views/Reader/ReaderImageViews.swift → Utilities/PlatformAdapters.swift

## Import Cycles
- None detected.

## Communities (311 total, 251 thin omitted)

### Community 1 - "WebAppContainerView"
Cohesion: 0.07
Nodes (14): .displayTitle, YouTubeAVKitOverlayView, WebAppNamingHelper, IdentifiableURL, .activeRecordableURLString, .isCurrentURLInReadingList, .isReaderCurrentlyLoading, WebAppContainerView (+6 more)

### Community 2 - "GeneralSettingsView"
Cohesion: 0.14
Nodes (9): GeneralSettingsView, .currentFilterConfiguration, .currentSnapshot, .hasUncompiledChanges, .iCloudToggleBinding, .iOSLayout, .iCloudSyncStatusSubtitle, .macOSLayout (+1 more)

### Community 5 - "ReaderModeError"
Cohesion: 0.11
Nodes (18): HTMLToMarkdown, ReaderDocument, .shouldShowHeaderTitle, ReaderDocumentSource, fastHTMLFetch, liveWebView, ReaderModeError, conversionFailed (+10 more)

### Community 6 - "IsolatedCookieManager"
Cohesion: 0.13
Nodes (4): IsolatedCookieManager, .hasPendingClears, .hasPendingOperations, .hasPendingSaves

### Community 7 - "CapsuleLifecyclePolicy.swift"
Cohesion: 0.16
Nodes (10): CoreGraphics, CapsuleSleepEvaluation, awake, ignoreNotYetPresented, sleep, CapsuleWindowClosePolicy, WindowClosePolicyAction, closeAllAppWindows (+2 more)

### Community 9 - "IsolatedWKWebView"
Cohesion: 0.12
Nodes (4): IsolatedWKWebView, .hasActiveAudioPlayback, .isDisplayingYouTube, .isInHTMLFullscreen

### Community 18 - "CapsuleLifecycleController"
Cohesion: 0.13
Nodes (3): CapsuleLifecycleController, .isClosed, .isDeepSleeping

### Community 25 - "MarkdownBlockParser"
Cohesion: 0.09
Nodes (23): ParsedImageMatch, ListKind, ordered, unordered, ParsedListMarker, MarkdownBlock, MarkdownBlockKind, blockquote (+15 more)

### Community 29 - "View"
Cohesion: 0.12
Nodes (10): Double, MarkdownReaderView, .body, .bodyFontDesign, .clampedScale, ReaderViewState, failed, idle (+2 more)

### Community 30 - "AISummarizer"
Cohesion: 0.14
Nodes (8): AISummarizer, .isAvailable, WebPageSummaryError, emptyContent, .errorDescription, generationFailed, modelUnavailable, webViewUnavailable

### Community 36 - "UBlockOriginExtensionManager"
Cohesion: 0.06
Nodes (13): LoadedScriptPayload, PreparedRulesetPayload, ScriptLoadSpec, UBlockFilterConfiguration, .activeRulesetIDs, .anyFilterListEnabled, .effectiveAnnoyances, .effectiveCosmeticHiding (+5 more)

### Community 38 - "MarkdownImageView"
Cohesion: 0.09
Nodes (10): IconImageCache, MarkdownImageView, .body, .candidateURLs, .imageContent, .linkURL, .resolvedCaption, .taskIdentity (+2 more)

### Community 39 - "HomeGridItem"
Cohesion: 0.08
Nodes (9): HomeGridItem, app, .displayOrder, group, .id, urlList, HomeItemDropDelegate, HomeScreenLayoutSnapshot (+1 more)

### Community 52 - "WebKitMemoryManager"
Cohesion: 0.13
Nodes (3): WebKitMemoryManager, .hasOpenDeleteOnCloseCapsules, .liveWebViewCount

### Community 55 - "Foundation"
Cohesion: 0.20
Nodes (5): CloudKit, Combine, CoreData, Foundation, FoundationModels

### Community 57 - "ICloudSyncConflictAlertModifier"
Cohesion: 0.12
Nodes (7): ICloudSyncConflictAlertModifier, .conflictAlertTitle, .isPresentedBinding, View, LiquidGlassButtonModifier, LiquidGlassCardModifier, View

### Community 58 - "MainWindowTracker"
Cohesion: 0.13
Nodes (3): .savedWindowSize, MainWindowTracker, .currentPresentationMode

### Community 70 - "SavedURLListKind"
Cohesion: 0.10
Nodes (18): SavedURLListKind, .clearConfirmationMessage, .clearConfirmationTitle, .clearDestructiveActionTitle, .defaultDisplayOrder, .defaultEnabled, .displayOrderStorageKey, .emptyStateIcon (+10 more)

### Community 71 - "WebViewNavigationState"
Cohesion: 0.23
Nodes (6): IOSSolidBottomBar, .body, MacOSSolidBottomBar, .body, .resolvedCanGoBack, .resolvedCanGoForward

### Community 72 - "CloudSyncManager"
Cohesion: 0.10
Nodes (4): CloudSyncManager, .cloudStoreURL, .currentConflict, .localStoreURL

### Community 73 - "ContentView"
Cohesion: 0.15
Nodes (7): ContentView, .body, .hostingWindow, .emptyStateView, .homeScreenView, .isDragDropEnabled, .standaloneBentoLayout

### Community 74 - "CapsuleSnapshot"
Cohesion: 0.19
Nodes (4): CapsuleSnapshot, CapsuleSyncConflict, GroupSnapshot, SavedURLEntrySnapshot

### Community 75 - "MarkdownBlockRow"
Cohesion: 0.17
Nodes (9): MarkdownBlockRow, .body, MarkdownCodeBlockView, .body, MarkdownInlineText, .body, .renderedText, MarkdownTableView (+1 more)

### Community 76 - "WebAppItem"
Cohesion: 0.16
Nodes (4): WebAppItem, WeakWebAppItemBox, AddGroupSheet, .body

### Community 77 - "CapsuleDownloadItem"
Cohesion: 0.16
Nodes (7): .activeBannerItem, .hasActiveDownloads, CapsuleDownloadItem, .isActive, .isFinished, DownloadsListView, .body

### Community 78 - "State"
Cohesion: 0.19
Nodes (3): FaviconFetcher, AddWebAppSheet, .body

### Community 79 - "WebAppGroupTileView"
Cohesion: 0.18
Nodes (8): WebAppGroupTileView, .body, .uniqueSortedItems, WebAppTileSettingsMenu, .body, .readerLinksToggleTitle, WebAppTileView, .body

### Community 81 - "GroupSettingsSheet"
Cohesion: 0.14
Nodes (7): CapsuleActionRow, GroupSettingsSheet, .appsInOtherGroups, .availableStandaloneApps, .groupItems, .iOSLayout, .macOSLayout

### Community 84 - "scriptlet-isolated-begin.js"
Cohesion: 0.11
Nodes (40): RFC-2616, RFC-6265, closeWindow(), getAllCookiesFn(), getAllLocalStorageFn(), getCookieFn(), getRandomTokenFn(), getSafeCookieValuesFn() (+32 more)

### Community 85 - "TopControlsBar"
Cohesion: 0.21
Nodes (5): ReaderToggleButtonStyleModifier, SleepingCapsulePlaceholderView, .body, TopControlsBar, .body

### Community 87 - ".desiredProtectionMode"
Cohesion: 0.21
Nodes (6): ContentProtectionMode, none, uBlock, youTubeAdFree, YouTubeFreeSupport, .isYouTube

### Community 91 - "SummaryDropdownView"
Cohesion: 0.28
Nodes (3): SummaryDropdownView, .body, .uiOrNsWindowBackgroundColor

### Community 95 - "scriptlet-main-begin.js"
Cohesion: 0.11
Nodes (14): abortCurrentScript(), freezeElementProperty(), jsonEditXhrResponse(), jsonEditXhrResponseFn(), modifyXhrResponseFn(), mpegdashPrune(), offIdleFn(), onIdleFn() (+6 more)

### Community 96 - "CapsuleSleepState"
Cohesion: 0.40
Nodes (5): CapsuleSleepState, awake, closed, deepSleeping, softSleeping

### Community 98 - "HomeBentoGridLayout"
Cohesion: 0.21
Nodes (5): BentoCellPlacement, BentoGridRowSpanKey, HomeBentoGridLayout, CacheData, View

### Community 99 - "BrowsingListsManager"
Cohesion: 0.18
Nodes (3): BrowsingListsManager, .isHistoryEnabled, .isReadingListEnabled

### Community 138 - "String"
Cohesion: 0.23
Nodes (6): URLBarHistoryTracker, Action, cancelPending, idle, schedule, updateRecordedTitle

### Community 144 - "NSWindow"
Cohesion: 0.24
Nodes (3): NSWindow, .serializedFrame, WeakWindowBox

### Community 180 - ".loadFastReader"
Cohesion: 0.17
Nodes (5): BackgroundCaptureReadiness, notReadyYet, readyImmediately, requiresHumanVerification, usableAfterSettle

### Community 194 - "SavedURLEntryRowView"
Cohesion: 0.22
Nodes (5): SavedURLEntryRowView, .body, .iconDataToRender, SavedURLListCardView, .body

### Community 237 - "SwiftUI"
Cohesion: 0.18
Nodes (6): AppKit, ImageIO, SafariServices, SwiftUI, UIKit, UniformTypeIdentifiers

### Community 238 - "SavedURLEntry"
Cohesion: 0.31
Nodes (3): SavedURLEntry, .displayURL, .listKind

### Community 241 - "safeSelf"
Cohesion: 0.16
Nodes (19): abortCurrentScriptFn(), abortOnPropertyRead(), abortOnPropertyWrite(), abortOnStackTrace(), adjustSetInterval(), adjustSetTimeout(), getExceptionTokenFn(), getRandomTokenFn() (+11 more)

### Community 242 - "parsePropertiesToMatchFn"
Cohesion: 0.16
Nodes (18): collateFetchArgumentsFn(), generateContentFn(), jsonEditFetchRequest(), jsonEditFetchRequestFn(), jsonlEditFetchResponse(), jsonlEditFetchResponseFn(), jsonPruneXhrResponse(), matchObjectPropertiesFn() (+10 more)

### Community 243 - "SearchEngine"
Cohesion: 0.16
Nodes (9): SearchEngine, bing, custom, .defaultQueryPrefix, .displayName, duckDuckGo, google, .id (+1 more)

### Community 245 - "CapsuleWindowHostView"
Cohesion: 0.18
Nodes (5): CapsuleWindowCloseObserver, CapsuleWindowHostView, .hostingWindow, .initialDomainTitle, .resolvedAppItem

### Community 246 - "jsonEditFetchResponseFn"
Cohesion: 0.16
Nodes (13): editInboundObjectFn(), editObjectOnSetter(), editObjectOnSetterFn(), jsonEdit(), jsonEditFetchResponse(), jsonEditFetchResponseFn(), jsonEditFn(), jsonlEditFn() (+5 more)

### Community 247 - "URL"
Cohesion: 0.29
Nodes (6): ReaderHistoryStack, .canGoBack, .canGoForward, .currentURL, URL, .rootDomain

### Community 248 - "proxyApplyFn"
Cohesion: 0.17
Nodes (13): evaldataPrune(), m3uPrune(), noEvalIf(), noWindowOpenIf(), preventAddEventListener(), preventBab(), preventClipboardWrite(), preventRequestAnimationFrame() (+5 more)

### Community 250 - "CapsuleWindowPayload"
Cohesion: 0.08
Nodes (14): CapsuleWindowPayload, CodingKeys, appId, instanceId, isSecondaryWindow, name, openAsTab, sourceFrame (+6 more)

### Community 251 - "WindowPresentationMode"
Cohesion: 0.20
Nodes (10): WindowPresentationMode, .iconName, .id, .next, separateWindows, singleWindow, tabs, .title (+2 more)

### Community 254 - "ArglistParser"
Cohesion: 0.31
Nodes (3): ArglistParser, parseReplaceFn(), trustedReplaceArgument()

### Community 255 - "isowebappsApp"
Cohesion: 0.21
Nodes (3): isowebappsApp, .body, TerminationBackgroundTaskHolder

### Community 256 - "BlockingMode"
Cohesion: 0.25
Nodes (6): BlockingMode, basic, complete, .description, .id, optimal

### Community 259 - "DownloadBannerView"
Cohesion: 0.18
Nodes (8): Image, DownloadBannerView, .body, .statusIcon, .subtitleText, .body, CapsuleIconView, .body

### Community 260 - "preventSetInterval"
Cohesion: 0.60
Nodes (3): preventSetInterval(), preventSetTimeout(), RangeParser

### Community 261 - "setConstantFn"
Cohesion: 0.33
Nodes (6): setConstant(), setConstantFn(), setConstant(), trustedOverrideElementMethod(), trustedSetConstant(), validateConstantFn()

### Community 262 - "State"
Cohesion: 0.33
Nodes (6): State, awaitingPermission, cancelled, completed, downloading, failed

### Community 287 - "OpenURLSheet"
Cohesion: 0.29
Nodes (4): OpenURLSheet, .body, .matchingApps, .otherApps

### Community 288 - "SavedURLLaunchTarget"
Cohesion: 0.33
Nodes (4): SavedURLLaunchTarget, ephemeralCapsule, existingCapsule, invalid

## Knowledge Gaps
- **182 isolated node(s):** `app`, `group`, `urlList`, `.id`, `.displayOrder` (+177 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 666 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **251 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `URL` connect `URL` to `WebAppContainerView`, `IsolatedWebViewRepresentable`, `ReaderModeError`, `IsolatedWKWebView`, `CapsuleDownloadManager`, `WebViewCoordinator`, `View`, `UBlockOriginExtensionManager`, `MarkdownImageView`, `YouTubeAVKitPlayerView`, `.loadFastReader`, `ReaderHTMLUtilities`, `SafariView`, `MainWindowTracker`, `CloudSyncManager`, `ContentView`, `MarkdownBlockRow`, `CapsuleDownloadItem`, `State`, `PendingDownloadPrompt`, `.startDownload`, `.desiredProtectionMode`, `IOSFolderPickerCoordinator`, `BrowsingListsManager`, `SwiftData`, `SearchEngine`, `WebViewNavigationState`?**
  _High betweenness centrality (0.115) - this node is a cross-community bridge._
- **Are the 11 inferred relationships involving `WebAppItem` (e.g. with `.migrateLegacyDefaultStoreIfNeeded()` and `.body`) actually correct?**
  _`WebAppItem` has 11 INFERRED edges - model-reasoned connections that need verification._
- **What connects `app`, `group`, `urlList` to the rest of the system?**
  _182 weakly-connected nodes found - possible missing edges._
- **Should `.handleCloudKitEvent` be split into smaller, more focused modules?**
  _Cohesion score 0.13725490196078433 - nodes in this community are weakly interconnected._
- **Why does `CloudSyncManager` connect `CloudSyncManager` to `.handleCloudKitEvent`, `.buildCoreDataMirrorModel`, `AppDelegate`, `ContentView`, `CapsuleSnapshot`, `WebAppItem`, `SwiftData`, `CapsuleLifecycleController`, `.resetICloudData`, `CapsuleWindowHostView`, `Foundation`, `.deduplicateStore`, `URL`, `ICloudSyncConflictAlertModifier`?**
  _High betweenness centrality (0.078) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `WebAppContainerView` (e.g. with `.body` and `URLBarHistoryTracker`) actually correct?**
  _`WebAppContainerView` has 7 INFERRED edges - model-reasoned connections that need verification._
- **Should `WebAppContainerView` be split into smaller, more focused modules?**
  _Cohesion score 0.0700354609929078 - nodes in this community are weakly interconnected._