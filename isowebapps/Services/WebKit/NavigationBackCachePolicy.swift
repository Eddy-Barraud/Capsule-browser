//
//  NavigationBackCachePolicy.swift
//  isowebapps
//
//  Description:
//  Pure decision policy determining when main-frame navigations should stack a new
//  `WKWebView` over the current one so dynamic feeds (e.g. YouTube, LinkedIn, Reddit)
//  preserve their exact DOM, scroll position, and JS state across backward navigation.
//

import Foundation
import WebKit

nonisolated enum NavigationBackCachePolicy {
    static let macOSMaxBackCacheDepth = 2
    static let iOSMaxBackCacheDepth = 2
    static let maxForwardCacheDepth = 1
    static let maxEvictedBackURLs = 20

    static var defaultMaxBackCacheDepth: Int {
        #if os(macOS)
        return macOSMaxBackCacheDepth
        #else
        return iOSMaxBackCacheDepth
        #endif
    }

    static func isWebURL(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    static func isSameURLIgnoringFragment(_ lhs: URL?, _ rhs: URL?) -> Bool {
        guard let lhs, let rhs,
              var lhsComponents = URLComponents(url: lhs, resolvingAgainstBaseURL: true),
              var rhsComponents = URLComponents(url: rhs, resolvingAgainstBaseURL: true) else {
            return false
        }
        lhsComponents.fragment = nil
        rhsComponents.fragment = nil
        lhsComponents.scheme = lhsComponents.scheme?.lowercased()
        rhsComponents.scheme = rhsComponents.scheme?.lowercased()
        lhsComponents.host = lhsComponents.host?.lowercased()
        rhsComponents.host = rhsComponents.host?.lowercased()
        if lhsComponents.path.isEmpty { lhsComponents.path = "/" }
        if rhsComponents.path.isEmpty { rhsComponents.path = "/" }
        return lhsComponents.scheme == rhsComponents.scheme
            && lhsComponents.host == rhsComponents.host
            && lhsComponents.port == rhsComponents.port
            && lhsComponents.path == rhsComponents.path
            && lhsComponents.query == rhsComponents.query
    }

    static func shouldStackLinkNavigation(
        isMainFrame: Bool,
        navigationType: WKNavigationType,
        httpMethod: String?,
        hasHTTPBody: Bool,
        shouldPerformDownload: Bool,
        hasCommittedCurrentPage: Bool,
        currentURL: URL?,
        targetURL: URL?,
        opensInReaderMode: Bool,
        isCommandClick: Bool = false
    ) -> Bool {
        guard isMainFrame,
              navigationType == .linkActivated,
              !shouldPerformDownload,
              !opensInReaderMode,
              !isCommandClick,
              hasCommittedCurrentPage,
              !hasHTTPBody,
              (httpMethod ?? "GET").uppercased() == "GET",
              isWebURL(currentURL),
              isWebURL(targetURL),
              !isSameURLIgnoringFragment(currentURL, targetURL) else {
            return false
        }
        return true
    }

    static func shouldStackProgrammaticLoad(
        hasCommittedCurrentPage: Bool,
        currentURL: URL?,
        targetURL: URL?
    ) -> Bool {
        guard hasCommittedCurrentPage,
              isWebURL(currentURL),
              isWebURL(targetURL),
              !isSameURLIgnoringFragment(currentURL, targetURL) else {
            return false
        }
        return true
    }
}
