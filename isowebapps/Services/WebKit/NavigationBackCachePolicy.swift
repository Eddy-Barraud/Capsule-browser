//
//  NavigationBackCachePolicy.swift
//  isowebapps
//
//  Description:
//  Policy and diagnostic helpers for capsule navigation relying on native
//  single-`WKWebView` Safari/WebKit Back-Forward Cache (BFCache) and SPA history.
//

import Foundation
import WebKit

nonisolated enum NavigationBackCachePolicy {
    static let usesNativeBFCacheOnly = true
    static let maxCachedWebViewsPerCapsule = 1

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

    static func navigationTypeDescription(_ type: WKNavigationType) -> String {
        switch type {
        case .linkActivated: return "linkActivated"
        case .formSubmitted: return "formSubmitted"
        case .backForward: return "backForward"
        case .reload: return "reload"
        case .formResubmitted: return "formResubmitted"
        case .other: return "other"
        @unknown default: return "unknown(\(type.rawValue))"
        }
    }
}
