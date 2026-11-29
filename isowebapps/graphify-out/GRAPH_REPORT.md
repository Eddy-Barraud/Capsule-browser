# Graph Report - isowebapps  (2026-11-29)

## Corpus Check
- 118 files · ~131,167 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: .entitlements 2, .plist 1)

## Summary
- 1795 nodes · 3746 edges · 305 communities (57 shown, 248 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 396 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `f3621f0f`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- WebAppContainerView
- GeneralSettingsView
- IsolatedWebViewRepresentable
- IOSFolderPickerCoordinator
- ReaderModeError
- IsolatedCookieManager
- CapsuleLifecyclePolicy.swift
- IsolatedWKWebView
- .reorderable
- ReaderHTMLUtilities
- View
- CapsuleLifecycleController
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
- WebAppGroupTileView
- PendingDownloadPrompt
- GroupSettingsSheet
- .startDownload
- .resetICloudData
- scriptlet-isolated-begin.js
- .desiredProtectionMode
- .enterSleepIfEligible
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
- WebAppGroupTileView
- String
- .macOSContent
- SavedURLEntryRowView
- WindowAccessor
- ReaderViewState
- Image
- SavedURLEntry
- safeSelf
- parsePropertiesToMatchFn
- .persistWindowSize
- CapsuleWindowHostView
- jsonEditFetchResponseFn
- URL
- CapsuleWindowPayload
- ArglistParser
- isowebappsApp
- .createConfiguredWebView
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
6. `CapsuleDownloadManager` - 49 edges
7. `WebAppContainerView` - 48 edges
8. `WebViewCoordinator` - 42 edges
9. `CapsuleLifecycleController` - 40 edges
10. `ContentView` - 39 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `Image`  [INFERRED]
  Views/Capsule/TopControlsBar.swift → Utilities/PlatformAdapters.swift
- `.emptyStateView` --calls--> `Image`  [INFERRED]
  Views/Home/ContentView+HomeScreen.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `Image`  [INFERRED]
  Views/Reader/MarkdownBlockViews.swift → Utilities/PlatformAdapters.swift
- `.imageContent` --calls--> `Image`  [INFERRED]
  Views/Reader/ReaderImageViews.swift → Utilities/PlatformAdapters.swift
- `.body` --calls--> `ContentView`  [INFERRED]
  App/isowebappsApp.swift → Views/Home/ContentView.swift

## Import Cycles
- None detected.

## Communities (305 total, 248 thin omitted)

### Community 1 - "WebAppContainerView"
Cohesion: 0.08
Nodes (12): .displayTitle, WebAppNamingHelper, IdentifiableURL, .activeRecordableURLString, .isCurrentURLInReadingList, .isReaderCurrentlyLoading, WebAppContainerView, .activeDomainTitle (+4 more)

### Community 2 - "GeneralSettingsView"
Cohesion: 0.05
Nodes (34): WindowPresentationMode, .iconName, .id, .next, separateWindows, singleWindow, tabs, .title (+26 more)

### Community 4 - "IOSFolderPickerCoordinator"
Cohesion: 0.09
Nodes (3): AppDelegate, WeakScriptMessageHandler, IOSFolderPickerCoordinator

### Community 5 - "ReaderModeError"
Cohesion: 0.11
Nodes (18): HTMLToMarkdown, ReaderDocument, .shouldShowHeaderTitle, ReaderDocumentSource, fastHTMLFetch, liveWebView, ReaderModeError, conversionFailed (+10 more)

### Community 6 - "IsolatedCookieManager"
Cohesion: 0.14
Nodes (4): IsolatedCookieManager, .hasPendingClears, .hasPendingOperations, .hasPendingSaves

### Community 7 - "CapsuleLifecyclePolicy.swift"
Cohesion: 0.16
Nodes (10): CoreGraphics, CapsuleSleepEvaluation, awake, ignoreNotYetPresented, sleep, CapsuleWindowClosePolicy, WindowClosePolicyAction, closeAllAppWindows (+2 more)

### Community 9 - "IsolatedWKWebView"
Cohesion: 0.13
Nodes (3): IsolatedWKWebView, .hasActiveAudioPlayback, .isInHTMLFullscreen

### Community 17 - "View"
Cohesion: 0.20
Nodes (4): MarkdownReaderView, .body, .bodyFontDesign, .clampedScale

### Community 18 - "CapsuleLifecycleController"
Cohesion: 0.13
Nodes (3): CapsuleLifecycleController, .isClosed, .isDeepSleeping

### Community 25 - "MarkdownBlockParser"
Cohesion: 0.09
Nodes (23): ParsedImageMatch, ListKind, ordered, unordered, ParsedListMarker, MarkdownBlock, MarkdownBlockKind, blockquote (+15 more)

### Community 29 - "TopControlsBar"
Cohesion: 0.21
Nodes (5): ReaderToggleButtonStyleModifier, SleepingCapsulePlaceholderView, .body, TopControlsBar, .body

### Community 30 - "AISummarizer"
Cohesion: 0.14
Nodes (8): AISummarizer, .isAvailable, WebPageSummaryError, emptyContent, .errorDescription, generationFailed, modelUnavailable, webViewUnavailable

### Community 36 - "UBlockOriginExtensionManager"
Cohesion: 0.06
Nodes (18): LoadedScriptPayload, PreparedRulesetPayload, ScriptLoadSpec, UBlockFilterConfiguration, .activeRulesetIDs, .anyFilterListEnabled, .effectiveAnnoyances, .effectiveCosmeticHiding (+10 more)

### Community 38 - "MarkdownImageView"
Cohesion: 0.08
Nodes (10): IconImageCache, MarkdownImageView, .body, .candidateURLs, .imageContent, .linkURL, .resolvedCaption, .taskIdentity (+2 more)

### Community 47 - "CodingKeys"
Cohesion: 0.18
Nodes (10): CodingKeys, appId, instanceId, isSecondaryWindow, name, openAsTab, sourceFrame, sourceWindowNumber (+2 more)

### Community 52 - "WebKitMemoryManager"
Cohesion: 0.27
Nodes (3): WebKitMemoryManager, .hasOpenDeleteOnCloseCapsules, .liveWebViewCount

### Community 55 - "SwiftUI"
Cohesion: 0.06
Nodes (18): AppKit, AVFoundation, AVKit, CloudKit, Combine, CoreData, CryptoKit, Foundation (+10 more)

### Community 57 - "ICloudSyncConflictAlertModifier"
Cohesion: 0.12
Nodes (7): ICloudSyncConflictAlertModifier, .conflictAlertTitle, .isPresentedBinding, View, LiquidGlassButtonModifier, LiquidGlassCardModifier, View

### Community 58 - "MainWindowTracker"
Cohesion: 0.14
Nodes (3): .savedWindowSize, MainWindowTracker, .currentPresentationMode

### Community 70 - "SavedURLListKind"
Cohesion: 0.10
Nodes (18): SavedURLListKind, .clearConfirmationMessage, .clearConfirmationTitle, .clearDestructiveActionTitle, .defaultDisplayOrder, .defaultEnabled, .displayOrderStorageKey, .emptyStateIcon (+10 more)

### Community 71 - "WebViewNavigationState"
Cohesion: 0.15
Nodes (7): IOSSolidBottomBar, .body, MacOSSolidBottomBar, .body, .resolvedCanGoBack, .resolvedCanGoForward, WebViewNavigationState

### Community 72 - "CloudSyncManager"
Cohesion: 0.11
Nodes (4): CloudSyncManager, .cloudStoreURL, .currentConflict, .localStoreURL

### Community 73 - "ContentView"
Cohesion: 0.15
Nodes (8): ContentView, .body, .deleteDialogTitle, .hostingWindow, .emptyStateView, .homeScreenView, .isDragDropEnabled, .standaloneBentoLayout

### Community 74 - "CapsuleSnapshot"
Cohesion: 0.19
Nodes (4): CapsuleSnapshot, CapsuleSyncConflict, GroupSnapshot, SavedURLEntrySnapshot

### Community 75 - "MarkdownBlockRow"
Cohesion: 0.18
Nodes (9): MarkdownBlockRow, .body, MarkdownCodeBlockView, .body, MarkdownInlineText, .body, .renderedText, MarkdownTableView (+1 more)

### Community 76 - "WebAppItem"
Cohesion: 0.13
Nodes (7): WebAppItem, WeakWebAppItemBox, HomeScreenLayoutSnapshot, OpenURLSheet, .body, .matchingApps, .otherApps

### Community 77 - "CapsuleDownloadItem"
Cohesion: 0.16
Nodes (7): .activeBannerItem, .hasActiveDownloads, CapsuleDownloadItem, .isActive, .isFinished, DownloadsListView, .body

### Community 78 - "State"
Cohesion: 0.24
Nodes (3): FaviconFetcher, AddWebAppSheet, .body

### Community 79 - "WebAppGroupTileView"
Cohesion: 0.33
Nodes (5): WebAppTileSettingsMenu, .body, .readerLinksToggleTitle, WebAppTileView, .body

### Community 81 - "GroupSettingsSheet"
Cohesion: 0.21
Nodes (5): GroupSettingsSheet, .appsInOtherGroups, .availableStandaloneApps, .body, .groupItems

### Community 84 - "scriptlet-isolated-begin.js"
Cohesion: 0.11
Nodes (40): RFC-2616, RFC-6265, closeWindow(), getAllCookiesFn(), getAllLocalStorageFn(), getCookieFn(), getRandomTokenFn(), getSafeCookieValuesFn() (+32 more)

### Community 87 - ".desiredProtectionMode"
Cohesion: 0.27
Nodes (3): YouTubeFreeSupport, .isDisplayingYouTube, .isYouTube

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

### Community 125 - "HomeGridItem"
Cohesion: 0.20
Nodes (6): HomeGridItem, app, .displayOrder, group, .id, urlList

### Community 138 - "String"
Cohesion: 0.20
Nodes (6): URLBarHistoryTracker, Action, cancelPending, idle, schedule, updateRecordedTitle

### Community 169 - "WebAppGroupTileView"
Cohesion: 0.40
Nodes (3): WebAppGroupTileView, .body, .uniqueSortedItems

### Community 194 - "SavedURLEntryRowView"
Cohesion: 0.27
Nodes (5): SavedURLEntryRowView, .body, .iconDataToRender, SavedURLListCardView, .body

### Community 236 - "ReaderViewState"
Cohesion: 0.40
Nodes (5): ReaderViewState, failed, idle, loaded, loading

### Community 237 - "Image"
Cohesion: 0.13
Nodes (11): Image, DownloadBannerView, .body, .statusIcon, .subtitleText, CapsuleActionRow, .body, MacOSSectionCard (+3 more)

### Community 238 - "SavedURLEntry"
Cohesion: 0.36
Nodes (3): SavedURLEntry, .displayURL, .listKind

### Community 241 - "safeSelf"
Cohesion: 0.11
Nodes (29): abortCurrentScriptFn(), abortOnPropertyRead(), abortOnPropertyWrite(), abortOnStackTrace(), adjustSetInterval(), adjustSetTimeout(), editObjectOnSetterFn(), evaldataPrune() (+21 more)

### Community 242 - "parsePropertiesToMatchFn"
Cohesion: 0.13
Nodes (23): collateFetchArgumentsFn(), generateContentFn(), jsonEditFetchRequest(), jsonEditFetchRequestFn(), jsonEditFetchResponse(), jsonEditFetchResponseFn(), jsonlEditFetchResponse(), jsonlEditFetchResponseFn() (+15 more)

### Community 245 - "CapsuleWindowHostView"
Cohesion: 0.15
Nodes (6): WeakWindowBox, CapsuleWindowCloseObserver, CapsuleWindowHostView, .hostingWindow, .initialDomainTitle, .resolvedAppItem

### Community 246 - "jsonEditFetchResponseFn"
Cohesion: 0.22
Nodes (7): editInboundObjectFn(), jsonEdit(), jsonEditFn(), jsonlEditXhrResponse(), jsonlEditXhrResponseFn(), trustedEditInboundObject(), trustedJsonEdit()

### Community 247 - "URL"
Cohesion: 0.19
Nodes (8): YouTubeAVKitOverlayView, .body, ReaderHistoryStack, .canGoBack, .canGoForward, .currentURL, URL, .rootDomain

### Community 250 - "CapsuleWindowPayload"
Cohesion: 0.21
Nodes (3): CapsuleWindowPayload, .id, .sourceFrameRect

### Community 254 - "ArglistParser"
Cohesion: 0.21
Nodes (6): ArglistParser, parseReplaceFn(), setConstant(), trustedOverrideElementMethod(), trustedReplaceArgument(), validateConstantFn()

### Community 255 - "isowebappsApp"
Cohesion: 0.31
Nodes (3): isowebappsApp, .body, TerminationBackgroundTaskHolder

### Community 258 - ".createConfiguredWebView"
Cohesion: 0.16
Nodes (4): ContentProtectionMode, none, uBlock, youTubeAdFree

### Community 259 - "Image"
Cohesion: 0.22
Nodes (4): CapsuleIconView, .body, AddGroupSheet, .body

### Community 260 - "preventSetInterval"
Cohesion: 0.60
Nodes (3): preventSetInterval(), preventSetTimeout(), RangeParser

### Community 262 - "State"
Cohesion: 0.33
Nodes (6): State, awaitingPermission, cancelled, completed, downloading, failed

### Community 288 - "SavedURLLaunchTarget"
Cohesion: 0.40
Nodes (4): SavedURLLaunchTarget, ephemeralCapsule, existingCapsule, invalid

## Knowledge Gaps
- **184 isolated node(s):** `.deleteDialogTitle`, `.hostingWindow`, `.isReaderCurrentlyLoading`, `.hostingWindow`, `.shouldShowReaderOverlay` (+179 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 667 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **248 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `URL` connect `URL` to `WebAppContainerView`, `GeneralSettingsView`, `IsolatedWebViewRepresentable`, `.createConfiguredWebView`, `IOSFolderPickerCoordinator`, `ReaderModeError`, `IsolatedWKWebView`, `ReaderHTMLUtilities`, `View`, `.uniqueDestinationURL`, `WebViewCoordinator`, `UBlockOriginExtensionManager`, `MarkdownImageView`, `.macOSContent`, `SwiftUI`, `WebViewNavigationState`, `CloudSyncManager`, `ContentView`, `MarkdownBlockRow`, `CapsuleDownloadItem`, `State`, `PendingDownloadPrompt`, `.startDownload`, `.desiredProtectionMode`, `BrowsingListsManager`, `ReaderViewState`?**
  _High betweenness centrality (0.123) - this node is a cross-community bridge._
- **Are the 11 inferred relationships involving `WebAppItem` (e.g. with `.migrateLegacyDefaultStoreIfNeeded()` and `.body`) actually correct?**
  _`WebAppItem` has 11 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.deleteDialogTitle`, `.hostingWindow`, `.isReaderCurrentlyLoading` to the rest of the system?**
  _184 weakly-connected nodes found - possible missing edges._
- **Should `.handleCloudKitEvent` be split into smaller, more focused modules?**
  _Cohesion score 0.11904761904761904 - nodes in this community are weakly interconnected._
- **Why does `CloudSyncManager` connect `CloudSyncManager` to `.handleCloudKitEvent`, `IOSFolderPickerCoordinator`, `ContentView`, `CapsuleSnapshot`, `WebAppItem`, `CapsuleLifecycleController`, `.resetICloudData`, `.buildCoreDataMirrorModel`, `CapsuleWindowHostView`, `SwiftUI`, `.deduplicateStore`, `URL`, `ICloudSyncConflictAlertModifier`?**
  _High betweenness centrality (0.070) - this node is a cross-community bridge._
- **Should `WebAppContainerView` be split into smaller, more focused modules?**
  _Cohesion score 0.07692307692307693 - nodes in this community are weakly interconnected._
- **Why does `WebAppItem` connect `WebAppItem` to `WebAppContainerView`, `IsolatedWebViewRepresentable`, `Image`, `IsolatedCookieManager`, `WebViewCoordinator`, `TopControlsBar`, `SavedURLLaunchTarget`, `WebAppGroupTileView`, `WebAppGroup`, `String`, `CloudSyncManager`, `ContentView`, `CapsuleSnapshot`, `State`, `WebAppGroupTileView`, `GroupSettingsSheet`, `BrowsingListsManager`, `Image`, `CapsuleWindowHostView`, `HomeGridItem`?**
  _High betweenness centrality (0.069) - this node is a cross-community bridge._