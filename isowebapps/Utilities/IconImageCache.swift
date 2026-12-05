//
//  IconImageCache.swift
//  isowebapps
//
//  Description:
//  Cost-bounded in-memory cache of decoded capsule icon images keyed by capsule UUID
//  and icon byte count, downsampling oversized favicons to keep RAM minimal.
//

import Foundation
import ImageIO

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// In-memory cache of decoded `PlatformImage` icons keyed by capsule UUID + icon byte count.
enum IconImageCache {
    private nonisolated static let maxIconPixelSize: CGFloat = 256
    private nonisolated static let maxFailedKeyCount = 512
    private nonisolated static let failedLock = NSLock()
    private nonisolated(unsafe) static var failedKeys = Set<String>()
    
    private static let cache: NSCache<NSString, PlatformImage> = {
        let cache = NSCache<NSString, PlatformImage>()
        cache.countLimit = 256
        cache.totalCostLimit = 16 * 1024 * 1024 // 16 MB cap for decoded home screen icons
        return cache
    }()
    
    static func image(for id: UUID, data: Data?) -> PlatformImage? {
        guard let data, !data.isEmpty else { return nil }
        let rawKey = "\(id.uuidString)-\(data.count)"
        let key = rawKey as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        failedLock.lock()
        let alreadyFailed = failedKeys.contains(rawKey)
        failedLock.unlock()
        if alreadyFailed {
            return nil
        }

        guard let decoded = decodeBoundedImage(from: data, maxPixelSize: maxIconPixelSize) else {
            failedLock.lock()
            if failedKeys.count >= maxFailedKeyCount {
                failedKeys.removeAll(keepingCapacity: false)
            }
            failedKeys.insert(rawKey)
            failedLock.unlock()
            return nil
        }
        cache.setObject(decoded, forKey: key, cost: pixelCost(for: decoded))
        return decoded
    }
    
    static func clear() {
        cache.removeAllObjects()
        failedLock.lock()
        failedKeys.removeAll(keepingCapacity: false)
        failedLock.unlock()
    }

    /// Returns `true` when `data` is empty, corrupt, or not directly decodable by ImageIO
    /// (for example raw SVG XML bytes stored by older fetches).
    nonisolated static func needsIconSanitization(_ data: Data) -> Bool {
        guard !data.isEmpty else { return true }
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return true
        }
        return CGImageSourceGetStatus(source) != .statusComplete
            || CGImageSourceGetType(source) == nil
            || CGImageSourceGetCount(source) == 0
    }
    
    nonisolated static func decodeBoundedImage(from data: Data, maxPixelSize: CGFloat) -> PlatformImage? {
        guard !data.isEmpty else { return nil }
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        if let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary),
           CGImageSourceGetStatus(source) == .statusComplete,
           CGImageSourceGetType(source) != nil,
           CGImageSourceGetCount(source) > 0 {
            let thumbnailOptions: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) {
                #if os(macOS)
                return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
                #else
                return UIImage(cgImage: cgImage)
                #endif
            }
        }

        // Fallback for non-ImageIO vector formats (e.g. legacy SVG favicons) or validate-and-reject corrupt blobs
        guard let rawImage = PlatformImage(data: data),
              rawImage.size.width > 0,
              rawImage.size.height > 0 else {
            return nil
        }
        return rasterizePlatformImage(rawImage, maxPixelSize: maxPixelSize)
    }

    /// Converts any decodable bitmap or vector icon into bounded PNG bytes so ImageIO can
    /// render thumbnails reliably without `CGImageSourceCreateThumbnailAtIndex` errors.
    nonisolated static func normalizedPNGData(from rawData: Data, maxPixelSize: CGFloat) -> Data? {
        guard let image = decodeBoundedImage(from: rawData, maxPixelSize: maxPixelSize),
              image.size.width > 0,
              image.size.height > 0 else {
            return nil
        }
        let maxSide = max(image.size.width, image.size.height)
        let scale = maxSide > maxPixelSize ? (maxPixelSize / maxSide) : 1.0
        let targetW = max(1, Int((image.size.width * scale).rounded()))
        let targetH = max(1, Int((image.size.height * scale).rounded()))

        #if os(macOS)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetW,
            pixelsHigh: targetH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ),
        let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        image.draw(
            in: NSRect(x: 0, y: 0, width: targetW, height: targetH),
            from: .zero,
            operation: .copy,
            fraction: 1.0
        )
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
        #else
        let targetSize = CGSize(width: targetW, height: targetH)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.pngData { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        #endif
    }

    private nonisolated static func rasterizePlatformImage(_ image: PlatformImage, maxPixelSize: CGFloat) -> PlatformImage? {
        let maxSide = max(image.size.width, image.size.height)
        let scale = maxSide > maxPixelSize ? (maxPixelSize / maxSide) : 1.0
        let targetW = max(1, Int((image.size.width * scale).rounded()))
        let targetH = max(1, Int((image.size.height * scale).rounded()))

        #if os(macOS)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetW,
            pixelsHigh: targetH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ),
        let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            return image
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        image.draw(
            in: NSRect(x: 0, y: 0, width: targetW, height: targetH),
            from: .zero,
            operation: .copy,
            fraction: 1.0
        )
        NSGraphicsContext.restoreGraphicsState()
        if let cgImage = rep.cgImage {
            return NSImage(cgImage: cgImage, size: NSSize(width: targetW, height: targetH))
        }
        return image
        #else
        if scale >= 1.0 { return image }
        let targetSize = CGSize(width: targetW, height: targetH)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        #endif
    }
    
    static func pixelCost(for image: PlatformImage) -> Int {
        #if os(macOS)
        if let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return max(1, cgImage.bytesPerRow * cgImage.height)
        }
        return max(1, Int(image.size.width * image.size.height * 4))
        #else
        if let cgImage = image.cgImage {
            return max(1, cgImage.bytesPerRow * cgImage.height)
        }
        return max(1, Int(image.size.width * image.size.height * 4))
        #endif
    }
}
