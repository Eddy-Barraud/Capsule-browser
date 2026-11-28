//
//  WebAppContainerView+Lifecycle.swift
//  isowebapps
//
//  Description:
//  Shared capsule lifecycle, teardown, navigation helpers, and AI summary orchestration
//  for `WebAppContainerView`.
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

extension WebAppContainerView {
    func configureCommonOnAppear() {
        isSummarizationAvailable = AISummarizer.isAvailable
        navigationState.isUBlockEnabled = appItem.isUBlockEnabled
        if !hasRegisteredCapsuleInstance && appItem.modelContext != nil {
            hasRegisteredCapsuleInstance = true
            WebKitMemoryManager.shared.registerOpenCapsule(appItem: appItem)
        }
        let initialURL = initialURLString ?? appItem.lastOpenedURLString ?? appItem.urlString
        navigationState.currentURLString = initialURL
        editableURLString = initialURL
        onActiveDomainChange?(WebAppNamingHelper.domainName(from: initialURL) ?? activeDomainTitle)
    }
    
    #if os(macOS)
    func handleOpenNewWindowOrTab(url: URL) {
        let mode = MainWindowTracker.shared.currentPresentationMode
        if mode == .singleWindow {
            navigationState.onLoadURL?(url)
            return
        }
        MainWindowTracker.shared.presentCapsuleWindow(
            appId: appItem.modelContext != nil ? appItem.id : nil,
            urlString: url.absoluteString,
            name: appItem.name,
            preferredSourceWindow: hostingWindow,
            openAsTab: (mode == .tabs),
            openWindowFallback: { payload in
                openWindow(id: "capsuleWindow", value: payload)
            }
        )
    }
    
    func handleSearchInNewEphemeralCapsule(url: URL) {
        let mode = MainWindowTracker.shared.currentPresentationMode
        MainWindowTracker.shared.presentCapsuleWindow(
            appId: nil,
            urlString: url.absoluteString,
            name: "Search",
            preferredSourceWindow: hostingWindow,
            openAsTab: (mode == .tabs),
            openWindowFallback: { payload in
                openWindow(id: "capsuleWindow", value: payload)
            }
        )
    }
    #endif
    
    func handleDismiss() {
        #if os(macOS)
        if isSecondaryWindow {
            MainWindowTracker.shared.focusMainWindow()
            return
        }
        lifecycleController.handleClose()
        performFullCapsuleTeardown()
        onDismiss()
        #else
        performFullCapsuleTeardown()
        onDismiss()
        #endif
    }
    
    func performFullCapsuleTeardown() {
        guard !hasPerformedFullTeardown else { return }
        hasPerformedFullTeardown = true
        
        pendingURLBarHistoryTask?.cancel()
        pendingURLBarHistoryTask = nil
        if let flushed = urlBarHistoryTracker.flushPendingOnClose(
            isHistoryEnabled: BrowsingListsManager.isHistoryEnabled,
            isProvisionalNavigation: navigationState.isProvisionalNavigation,
            isReaderLoading: isReaderCurrentlyLoading,
            currentTitle: navigationState.currentTitle
        ) {
            let saved = BrowsingListsManager.shared.addEntry(
                kind: .history,
                urlString: flushed.urlString,
                title: flushed.title,
                appItem: appItem,
                in: modelContext
            )
            urlBarHistoryTracker.markRecorded(
                urlString: flushed.urlString,
                entryID: saved?.id,
                recordedTitle: flushed.title
            )
        }
        
        summaryTask?.cancel()
        summaryTask = nil
        summaryText = ""
        summaryErrorMessage = nil
        isGeneratingSummary = false
        
        #if os(macOS)
        isAwaitingRobotCheckVerification = false
        readerTask?.cancel()
        readerTask = nil
        readerCache.removeAll()
        if !isSecondaryWindow {
            MainWindowTracker.shared.mainWindowContentDismissAction = nil
        }
        #endif
        
        navigationState.onStopLoading?()
        navigationState.clearCallbacks()
        
        var remainingInstances = 0
        if hasRegisteredCapsuleInstance {
            hasRegisteredCapsuleInstance = false
            if appItem.modelContext != nil {
                remainingInstances = WebKitMemoryManager.shared.unregisterOpenCapsule(appId: appItem.id)
            }
        }
        
        if remainingInstances == 0 && appItem.deleteCookiesOnClose && appItem.modelContext != nil {
            IsolatedCookieManager.shared.clearDataInBackground(for: appItem, context: modelContext)
        }
    }
    
    func prefilledTitleForCurrentURL(_ urlString: String) -> String {
        guard let domain = WebAppNamingHelper.domainName(from: urlString) else { return "" }
        let existingNames = ((try? modelContext.fetch(FetchDescriptor<WebAppItem>())) ?? []).map { $0.name }
        return WebAppNamingHelper.uniqueTitle(for: domain, existingNames: existingNames)
    }
    
    func navigateToConfiguredHome() {
        if let rawHomeURL = URL(string: appItem.urlString) {
            let homeURL = YouTubeFreeSupport.isYouTubeURL(rawHomeURL) ? YouTubeFreeSupport.normalizedInitialYouTubeURL(rawHomeURL) : rawHomeURL
            #if os(macOS)
            if isReaderModeActive {
                if startInReaderMode {
                    navigateReaderInPlace(url: homeURL)
                } else {
                    exitReaderModeAndLoadFullWebpage(overrideURL: homeURL)
                }
                return
            }
            #endif
            navigationState.onLoadURL?(homeURL)
        }
    }
    
    func toggleUBlockProtection() {
        let newState = !navigationState.isUBlockEnabled
        navigationState.isUBlockEnabled = newState
        appItem.isUBlockEnabled = newState
        try? modelContext.save()
        navigationState.onToggleUBlock?(newState)
    }
    
    #if os(iOS)
    func openCurrentInSafariReader() {
        let activeURLString = navigationState.currentURLString.isEmpty ? appItem.urlString : navigationState.currentURLString
        guard let url = URL(string: activeURLString), url.scheme?.hasPrefix("http") == true else { return }
        safariURL = IdentifiableURL(url: url, entersReader: true)
    }
    #endif
    
    func handleSummarizeTap() {
        if isShowingSummary && !isGeneratingSummary && summaryErrorMessage == nil && !summaryText.isEmpty {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isShowingSummary = false
            }
            return
        }
        startSummarization()
    }
    
    func startSummarization() {
        summaryTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            isShowingSummary = true
            isGeneratingSummary = true
            summaryText = ""
            summaryErrorMessage = nil
        }
        
        summaryTask = Task { @MainActor in
            do {
                var readerDocument: ReaderDocument? = nil
                #if os(macOS)
                if isReaderModeActive, case .loaded(let doc) = readerState {
                    readerDocument = doc
                }
                #endif

                let document: ReaderDocument
                if let readerDocument {
                    document = readerDocument
                } else {
                    guard let captureBlock = navigationState.onCaptureLiveHTML else {
                        throw WebPageSummaryError.webViewUnavailable
                    }
                    let capture = try await captureBlock()
                    document = try await ReaderModeService.convertLiveCapture(capture)
                }

                let result = try await AISummarizer.shared.summarize(
                    title: document.title,
                    url: document.url.absoluteString,
                    markdownContent: document.markdown,
                    onPartialUpdate: { partial in
                        withAnimation(.easeInOut(duration: 0.15)) {
                            self.summaryText = partial
                        }
                    }
                )

                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    self.summaryText = result
                    self.isGeneratingSummary = false
                }
            } catch is CancellationError {
                // Ignore cancellation
            } catch {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    self.summaryErrorMessage = error.localizedDescription
                    self.isGeneratingSummary = false
                }
            }
        }
    }
    
    var activeRecordableURLString: String? {
        let candidate = !navigationState.currentURLString.isEmpty && navigationState.currentURLString != "about:blank"
            ? navigationState.currentURLString
            : (initialURLString ?? appItem.lastOpenedURLString ?? appItem.urlString)
        return BrowsingListsManager.isRecordableWebURL(candidate) ? candidate : nil
    }
    
    var isCurrentURLInReadingList: Bool {
        guard let urlString = activeRecordableURLString else { return false }
        return BrowsingListsManager.shared.containsReadingListURL(urlString, in: readingListEntries)
    }
    
    func addCurrentURLToReadingList() {
        guard let urlString = activeRecordableURLString else { return }
        let title = navigationState.currentTitle.isEmpty ? activeDomainTitle : navigationState.currentTitle
        BrowsingListsManager.shared.addEntry(
            kind: .readingList,
            urlString: urlString,
            title: title,
            appItem: appItem,
            in: modelContext
        )
    }
    
    private var isReaderCurrentlyLoading: Bool {
        #if os(macOS)
        return isReaderModeActive && (navigationState.isLoading || isAwaitingRobotCheckVerification)
        #else
        return false
        #endif
    }
    
    func evaluateURLBarHistory() {
        let action = urlBarHistoryTracker.evaluate(
            currentURLString: navigationState.currentURLString,
            currentTitle: navigationState.currentTitle,
            isHistoryEnabled: BrowsingListsManager.isHistoryEnabled,
            hasCommittedAnyLoad: navigationState.hasCommittedAnyLoad,
            isProvisionalNavigation: navigationState.isProvisionalNavigation,
            isReaderLoading: isReaderCurrentlyLoading
        )
        switch action {
        case .idle:
            break
        case .cancelPending:
            pendingURLBarHistoryTask?.cancel()
            pendingURLBarHistoryTask = nil
        case .updateRecordedTitle(let entryId, let urlString, let newTitle):
            BrowsingListsManager.shared.updateEntryTitleIfMatching(
                entryId: entryId,
                expectedURLString: urlString,
                newTitle: newTitle,
                in: modelContext
            )
        case .schedule:
            pendingURLBarHistoryTask?.cancel()
            let delayNanos = UInt64(urlBarHistoryTracker.settleInterval * 1_000_000_000)
            pendingURLBarHistoryTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: delayNanos)
                guard !Task.isCancelled else { return }
                commitSettledURLBarHistoryIfNeeded()
            }
        }
    }
    
    func commitSettledURLBarHistoryIfNeeded(overrideNow: Date = Date()) {
        guard let ready = urlBarHistoryTracker.takeReadyCandidate(
            currentURLString: navigationState.currentURLString,
            currentTitle: navigationState.currentTitle,
            isHistoryEnabled: BrowsingListsManager.isHistoryEnabled,
            isProvisionalNavigation: navigationState.isProvisionalNavigation,
            isReaderLoading: isReaderCurrentlyLoading,
            now: overrideNow
        ) else {
            return
        }
        let saved = BrowsingListsManager.shared.addEntry(
            kind: .history,
            urlString: ready.urlString,
            title: ready.title,
            appItem: appItem,
            in: modelContext
        )
        urlBarHistoryTracker.markRecorded(
            urlString: ready.urlString,
            entryID: saved?.id,
            recordedTitle: ready.title
        )
    }
    
    func shareCurrentURL() {
        let activeURLString = navigationState.currentURLString.isEmpty ? appItem.urlString : navigationState.currentURLString
        guard let url = URL(string: activeURLString) else { return }
        
        #if os(iOS)
        isShowingShareSheet = true
        #else
        let picker = NSSharingServicePicker(items: [url])
        if let window = NSApp.keyWindow, let contentView = window.contentView {
            picker.show(relativeTo: .zero, of: contentView, preferredEdge: .minY)
        }
        #endif
    }
}
