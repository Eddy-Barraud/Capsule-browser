# Graph Report - isowebapps  (2026-11-29)

## Corpus Check
- 118 files · ~131,169 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: .entitlements 2, .plist 1)

## Summary
- 1796 nodes · 3746 edges · 310 communities (56 shown, 254 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 396 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9a8661d7`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- WebAppContainerView
- SearchEngine
- IsolatedWebViewRepresentable
- AppDelegate
- ReaderHTMLUtilities
- IsolatedCookieManager
- CapsuleLifecyclePolicy.swift
- IsolatedWKWebView
- GeneralSettingsView
- .domainName
- View
- CapsuleLifecycleController
- CapsuleDownloadManager
- MarkdownBlockParser
- WebViewCoordinator
- TopControlsBar
- AISummarizer
- UBlockOriginExtensionManager
- MarkdownImageView
- HomeGridItem
- CodingKeys
- WebKitMemoryManager
- WebAppGroup
- SwiftUI
- ICloudSyncConflictAlertModifier
- MainWindowTracker
- SerializableCookie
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
- Image
- PendingDownloadPrompt
- GroupSettingsSheet
- .resetICloudData
- scriptlet-isolated-begin.js
- .desiredProtectionMode
- .enterSleepIfEligible
- .handleNewWindowPresentation
- SummaryDropdownView
- Double
- CapsuleSleepPolicy
- HomeSearchBarView
- scriptlet-main-begin.js
- CapsuleSleepState
- HomeBentoGridLayout
- BrowsingListsManager
- JSONPath
- HomeGridItem
- String
- .body
- SafariView
- Combine
- .macOSContent
- SavedURLEntryRowView
- WindowAccessor
- YouTubeAVKitPlayerView
- WindowPresentationMode
- BlockingMode
- safeSelf
- parsePropertiesToMatchFn
- CapsuleWindowHostView
- jsonEditFetchResponseFn
- URL
- Foundation
- ArglistParser
- isowebappsApp
- ContentProtectionMode
- Image
- preventSetInterval
- State
- IOSFolderPickerCoordinator
- WeakScriptMessageHandler

## God Nodes (most connected - your core abstractions)
1. `CloudSyncManager` - 85 edges
2. `WebAppItem` - 67 edges
3. `safeSelf()` - 57 edges
4. `MainWindowTracker` - 54 edges
5. `NSWindow` - 50 edges
6. `CapsuleDownloadManager` - 49 edges
7. `WebAppContainerView` - 48 edges
8. `WebViewCoordinator` - 42 edges
9. `CapsuleLifecycleController` - 40 edges
10. `ContentView` - 39 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/CapsuleDownloadViews.swift → Utilities/PlatformAdapters.swift
- `.statusIcon` --calls--> `Image`  [INFERRED]
  Views/Capsule/CapsuleDownloadViews.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/TopControlsBar.swift → Utilities/PlatformAdapters.swift
- `.emptyStateView` --calls--> `Image`  [INFERRED]
  Views/Home/ContentView+HomeScreen.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Reader/MarkdownBlockViews.swift → Utilities/PlatformAdapters.swift

## Import Cycles
- None detected.

## Communities (310 total, 254 thin omitted)

### Community 1 - "WebAppContainerView"
Cohesion: 0.11
Nodes (7): IdentifiableURL, .activeRecordableURLString, .isCurrentURLInReadingList, .isReaderCurrentlyLoading, WebAppContainerView, .hostingWindow, .shouldShowReaderOverlay

### Community 2 - "SearchEngine"
Cohesion: 0.16
Nodes (9): SearchEngine, bing, custom, .defaultQueryPrefix, .displayName, duckDuckGo, google, .id (+1 more)

### Community 5 - "ReaderHTMLUtilities"
Cohesion: 0.06
Nodes (25): HTMLToMarkdown, BackgroundCaptureReadiness, notReadyYet, readyImmediately, requiresHumanVerification, usableAfterSettle, ReaderHTMLCapture, ReaderHTMLUtilities (+17 more)

### Community 6 - "IsolatedCookieManager"
Cohesion: 0.13
Nodes (4): IsolatedCookieManager, .hasPendingClears, .hasPendingOperations, .hasPendingSaves

### Community 7 - "CapsuleLifecyclePolicy.swift"
Cohesion: 0.16
Nodes (10): CoreGraphics, CapsuleSleepEvaluation, awake, ignoreNotYetPresented, sleep, CapsuleWindowClosePolicy, WindowClosePolicyAction, closeAllAppWindows (+2 more)

### Community 9 - "IsolatedWKWebView"
Cohesion: 0.12
Nodes (4): IsolatedWKWebView, .hasActiveAudioPlayback, .isDisplayingYouTube, .isInHTMLFullscreen

### Community 13 - "GeneralSettingsView"
Cohesion: 0.15
Nodes (7): GeneralSettingsView, .currentFilterConfiguration, .currentSnapshot, .hasUncompiledChanges, .iCloudToggleBinding, .iCloudSyncStatusSubtitle, RuleSettingsSnapshot

### Community 14 - ".domainName"
Cohesion: 0.15
Nodes (5): .displayTitle, WebAppNamingHelper, .initialDomainTitle, .activeDomainTitle, .body

### Community 17 - "View"
Cohesion: 0.12
Nodes (10): Double, MarkdownReaderView, .body, .bodyFontDesign, .clampedScale, ReaderViewState, failed, idle (+2 more)

### Community 18 - "CapsuleLifecycleController"
Cohesion: 0.13
Nodes (3): CapsuleLifecycleController, .isClosed, .isDeepSleeping

### Community 25 - "MarkdownBlockParser"
Cohesion: 0.09
Nodes (24): ParsedImageMatch, ListKind, ordered, unordered, ParsedListMarker, MarkdownBlock, MarkdownBlockKind, blockquote (+16 more)

### Community 29 - "TopControlsBar"
Cohesion: 0.21
Nodes (6): ReaderToggleButtonStyleModifier, SleepingCapsulePlaceholderView, .body, TopControlsBar, .body, .isYouTube

### Community 30 - "AISummarizer"
Cohesion: 0.14
Nodes (8): AISummarizer, .isAvailable, WebPageSummaryError, emptyContent, .errorDescription, generationFailed, modelUnavailable, webViewUnavailable

### Community 36 - "UBlockOriginExtensionManager"
Cohesion: 0.06
Nodes (13): LoadedScriptPayload, PreparedRulesetPayload, ScriptLoadSpec, UBlockFilterConfiguration, .activeRulesetIDs, .anyFilterListEnabled, .effectiveAnnoyances, .effectiveCosmeticHiding (+5 more)

### Community 38 - "MarkdownImageView"
Cohesion: 0.09
Nodes (11): IconImageCache, .body, MarkdownImageView, .body, .candidateURLs, .imageContent, .linkURL, .resolvedCaption (+3 more)

### Community 47 - "CodingKeys"
Cohesion: 0.12
Nodes (13): CapsuleWindowPayload, CodingKeys, appId, instanceId, isSecondaryWindow, name, openAsTab, sourceFrame (+5 more)

### Community 52 - "WebKitMemoryManager"
Cohesion: 0.17
Nodes (3): WebKitMemoryManager, .hasOpenDeleteOnCloseCapsules, .liveWebViewCount

### Community 53 - "WebAppGroup"
Cohesion: 0.19
Nodes (3): WebAppGroup, WebAppGroupTileView, .uniqueSortedItems

### Community 55 - "SwiftUI"
Cohesion: 0.14
Nodes (7): CryptoKit, SafariServices, SwiftData, SwiftUI, UIKit, UniformTypeIdentifiers, View

### Community 57 - "ICloudSyncConflictAlertModifier"
Cohesion: 0.12
Nodes (7): ICloudSyncConflictAlertModifier, .conflictAlertTitle, .isPresentedBinding, View, LiquidGlassButtonModifier, LiquidGlassCardModifier, View

### Community 58 - "MainWindowTracker"
Cohesion: 0.14
Nodes (4): .body, .savedWindowSize, MainWindowTracker, .currentPresentationMode

### Community 70 - "SavedURLListKind"
Cohesion: 0.09
Nodes (21): SavedURLEntry, .displayURL, .listKind, SavedURLListKind, .clearConfirmationMessage, .clearConfirmationTitle, .clearDestructiveActionTitle, .defaultDisplayOrder (+13 more)

### Community 71 - "WebViewNavigationState"
Cohesion: 0.14
Nodes (7): IOSSolidBottomBar, .body, MacOSSolidBottomBar, .body, .resolvedCanGoBack, .resolvedCanGoForward, WebViewNavigationState

### Community 72 - "CloudSyncManager"
Cohesion: 0.11
Nodes (4): CloudSyncManager, .cloudStoreURL, .currentConflict, .localStoreURL

### Community 73 - "ContentView"
Cohesion: 0.16
Nodes (8): ContentView, .body, .deleteDialogTitle, .hostingWindow, .emptyStateView, .homeScreenView, .isDragDropEnabled, .standaloneBentoLayout

### Community 74 - "CapsuleSnapshot"
Cohesion: 0.19
Nodes (4): CapsuleSnapshot, CapsuleSyncConflict, GroupSnapshot, SavedURLEntrySnapshot

### Community 75 - "MarkdownBlockRow"
Cohesion: 0.17
Nodes (9): MarkdownBlockRow, .body, MarkdownCodeBlockView, .body, MarkdownInlineText, .body, .renderedText, MarkdownTableView (+1 more)

### Community 76 - "WebAppItem"
Cohesion: 0.15
Nodes (6): WebAppItem, WeakWebAppItemBox, OpenURLSheet, .body, .matchingApps, .otherApps

### Community 77 - "CapsuleDownloadItem"
Cohesion: 0.15
Nodes (11): .hasActiveDownloads, CapsuleDownloadItem, .isActive, .isFinished, DownloadBannerView, .body, .statusIcon, .subtitleText (+3 more)

### Community 78 - "State"
Cohesion: 0.24
Nodes (3): FaviconFetcher, AddWebAppSheet, .body

### Community 79 - "Image"
Cohesion: 0.14
Nodes (11): Image, MacOSSectionCard, .body, .body, WebAppTileSettingsMenu, .body, .readerLinksToggleTitle, WebAppTileView (+3 more)

### Community 81 - "GroupSettingsSheet"
Cohesion: 0.21
Nodes (7): GroupSettingsSheet, .appsInOtherGroups, .availableStandaloneApps, .body, .groupItems, .iOSLayout, .macOSLayout

### Community 84 - "scriptlet-isolated-begin.js"
Cohesion: 0.11
Nodes (40): RFC-2616, RFC-6265, closeWindow(), getAllCookiesFn(), getAllLocalStorageFn(), getCookieFn(), getRandomTokenFn(), getSafeCookieValuesFn() (+32 more)

### Community 90 - ".handleNewWindowPresentation"
Cohesion: 0.24
Nodes (3): NSWindow, .serializedFrame, WeakWindowBox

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
Cohesion: 0.23
Nodes (5): BentoCellPlacement, BentoGridRowSpanKey, HomeBentoGridLayout, CacheData, View

### Community 99 - "BrowsingListsManager"
Cohesion: 0.15
Nodes (4): BrowsingListsManager, .isHistoryEnabled, .isReadingListEnabled, .body

### Community 125 - "HomeGridItem"
Cohesion: 0.15
Nodes (7): HomeGridItem, app, .displayOrder, group, .id, urlList, HomeScreenLayoutSnapshot

### Community 138 - "String"
Cohesion: 0.14
Nodes (10): SavedURLLaunchTarget, ephemeralCapsule, existingCapsule, invalid, URLBarHistoryTracker, Action, cancelPending, idle (+2 more)

### Community 177 - "Combine"
Cohesion: 0.22
Nodes (4): CloudKit, Combine, CoreData, FoundationModels

### Community 194 - "SavedURLEntryRowView"
Cohesion: 0.33
Nodes (4): SavedURLEntryRowView, .iconDataToRender, SavedURLListCardView, .body

### Community 237 - "WindowPresentationMode"
Cohesion: 0.20
Nodes (10): WindowPresentationMode, .iconName, .id, .next, separateWindows, singleWindow, tabs, .title (+2 more)

### Community 238 - "BlockingMode"
Cohesion: 0.25
Nodes (6): BlockingMode, basic, complete, .description, .id, optimal

### Community 241 - "safeSelf"
Cohesion: 0.11
Nodes (29): abortCurrentScriptFn(), abortOnPropertyRead(), abortOnPropertyWrite(), abortOnStackTrace(), adjustSetInterval(), adjustSetTimeout(), editObjectOnSetterFn(), evaldataPrune() (+21 more)

### Community 242 - "parsePropertiesToMatchFn"
Cohesion: 0.13
Nodes (23): collateFetchArgumentsFn(), generateContentFn(), jsonEditFetchRequest(), jsonEditFetchRequestFn(), jsonEditFetchResponse(), jsonEditFetchResponseFn(), jsonlEditFetchResponse(), jsonlEditFetchResponseFn() (+15 more)

### Community 245 - "CapsuleWindowHostView"
Cohesion: 0.20
Nodes (4): CapsuleWindowCloseObserver, CapsuleWindowHostView, .hostingWindow, .resolvedAppItem

### Community 246 - "jsonEditFetchResponseFn"
Cohesion: 0.22
Nodes (7): editInboundObjectFn(), jsonEdit(), jsonEditFn(), jsonlEditXhrResponse(), jsonlEditXhrResponseFn(), trustedEditInboundObject(), trustedJsonEdit()

### Community 247 - "URL"
Cohesion: 0.19
Nodes (8): YouTubeAVKitOverlayView, .body, ReaderHistoryStack, .canGoBack, .canGoForward, .currentURL, URL, .rootDomain

### Community 250 - "Foundation"
Cohesion: 0.15
Nodes (6): AppKit, AVFoundation, AVKit, Foundation, ImageIO, WebKit

### Community 254 - "ArglistParser"
Cohesion: 0.21
Nodes (6): ArglistParser, parseReplaceFn(), setConstant(), trustedOverrideElementMethod(), trustedReplaceArgument(), validateConstantFn()

### Community 258 - "ContentProtectionMode"
Cohesion: 0.31
Nodes (4): ContentProtectionMode, none, uBlock, youTubeAdFree

### Community 259 - "Image"
Cohesion: 0.14
Nodes (5): CapsuleActionRow, .body, CapsuleIconView, AddGroupSheet, .body

### Community 260 - "preventSetInterval"
Cohesion: 0.60
Nodes (3): preventSetInterval(), preventSetTimeout(), RangeParser

### Community 262 - "State"
Cohesion: 0.33
Nodes (6): State, awaitingPermission, cancelled, completed, downloading, failed

## Knowledge Gaps
- **184 isolated node(s):** `.isReaderCurrentlyLoading`, `.hostingWindow`, `.shouldShowReaderOverlay`, `app`, `.displayOrder` (+179 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 668 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **254 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `URL` connect `URL` to `WebAppContainerView`, `SearchEngine`, `IsolatedWebViewRepresentable`, `ReaderHTMLUtilities`, `IsolatedWKWebView`, `String`, `View`, `CapsuleDownloadManager`, `WebViewCoordinator`, `.webView`, `IOSFolderPickerCoordinator`, `UBlockOriginExtensionManager`, `MarkdownImageView`, `SafariView`, `.macOSContent`, `WebViewNavigationState`, `CloudSyncManager`, `ContentView`, `MarkdownBlockRow`, `CapsuleDownloadItem`, `State`, `PendingDownloadPrompt`, `.startDownload`, `.desiredProtectionMode`, `YouTubeAVKitPlayerView`, `Foundation`?**
  _High betweenness centrality (0.122) - this node is a cross-community bridge._
- **Are the 11 inferred relationships involving `WebAppItem` (e.g. with `.migrateLegacyDefaultStoreIfNeeded()` and `.body`) actually correct?**
  _`WebAppItem` has 11 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.isReaderCurrentlyLoading`, `.hostingWindow`, `.shouldShowReaderOverlay` to the rest of the system?**
  _184 weakly-connected nodes found - possible missing edges._
- **Should `.handleCloudKitEvent` be split into smaller, more focused modules?**
  _Cohesion score 0.11255411255411256 - nodes in this community are weakly interconnected._
- **Why does `WebAppItem` connect `WebAppItem` to `WebAppContainerView`, `BrowsingListsManager`, `IsolatedWebViewRepresentable`, `Image`, `IsolatedCookieManager`, `CloudSyncManager`, `ContentView`, `CapsuleSnapshot`, `.domainName`, `Image`, `State`, `GroupSettingsSheet`, `TopControlsBar`, `WebAppGroup`, `String`, `CapsuleWindowHostView`, `WebViewCoordinator`, `HomeGridItem`?**
  _High betweenness centrality (0.067) - this node is a cross-community bridge._
- **Should `WebAppContainerView` be split into smaller, more focused modules?**
  _Cohesion score 0.10507246376811594 - nodes in this community are weakly interconnected._
- **Why does `CloudSyncManager` connect `CloudSyncManager` to `.handleCloudKitEvent`, `AppDelegate`, `ContentView`, `CapsuleSnapshot`, `WebAppItem`, `Combine`, `CapsuleLifecycleController`, `.resetICloudData`, `.buildCoreDataMirrorModel`, `CapsuleWindowHostView`, `SwiftUI`, `URL`, `.deduplicateStore`, `ICloudSyncConflictAlertModifier`?**
  _High betweenness centrality (0.065) - this node is a cross-community bridge._