//
//  ScreenshotWatcher.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import AppKit
import Combine

class ScreenshotWatcher: ObservableObject {
    @Published var latestScreenshots: [ScreenshotItem] = []

    private var streamRef: FSEventStreamRef?

    // MARK: - Folder Resolution

    func resolvedScreenshotFolder() -> URL {
        let home = Self.realHomeDirectory

        // 1. Check macOS screencapture preference
        if let customPath = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            let expanded = (customPath as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: expanded)
            }
        }

        // 2. Common Screenshots folder locations
        let candidates = [
            home.appendingPathComponent("Screenshots"),
            home.appendingPathComponent("Pictures/Screenshots"),
            home.appendingPathComponent("Desktop/Screenshots"),
        ]
        for candidate in candidates {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDir), isDir.boolValue {
                return candidate
            }
        }

        // 3. Final fallback to ~/Desktop
        return home.appendingPathComponent("Desktop")
    }

    /// Real user home directory, bypassing sandbox container redirection.
    private static var realHomeDirectory: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir))
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    // MARK: - FSEvents

    func startWatching() {
        let folder = resolvedScreenshotFolder()
        refreshScreenshots(in: folder)

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let pathsToWatch = [folder.path] as CFArray

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            ScreenshotWatcher.fsEventCallback,
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            1.0,
            UInt32(kFSEventStreamCreateFlagFileEvents)
        ) else { return }

        streamRef = stream
        FSEventStreamScheduleWithRunLoop(stream, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        FSEventStreamStart(stream)
    }

    func stopWatching() {
        guard let stream = streamRef else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        streamRef = nil
    }

    deinit {
        if let stream = streamRef {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }

    // MARK: - C Callback

    private static let fsEventCallback: FSEventStreamCallback = {
        (streamRef, clientCallBackInfo, numEvents, eventPaths, eventFlags, eventIds) in

        guard let info = clientCallBackInfo else { return }
        let watcher = Unmanaged<ScreenshotWatcher>.fromOpaque(info).takeUnretainedValue()
        let folder = watcher.resolvedScreenshotFolder()

        MainActor.assumeIsolated {
            watcher.refreshScreenshots(in: folder)
        }
    }

    // MARK: - Scanning

    func refreshScreenshots(in folder: URL) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.creationDateKey, .isRegularFileKey]
        let allowedExtensions: Set<String> = ["png", "jpg", "jpeg", "heic"]

        guard let contents = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return }

        let screenshotFiles = contents.compactMap { url -> (URL, Date)? in
            guard allowedExtensions.contains(url.pathExtension.lowercased()) else { return nil }
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true,
                  let created = values.creationDate else { return nil }
            return (url, created)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(3)

        let newItems: [ScreenshotItem] = screenshotFiles.compactMap { (url, date) in
            // Reuse existing item if URL and date match (thumbnail cache)
            if let existing = latestScreenshots.first(where: { $0.url == url && $0.createdAt == date }) {
                return existing
            }
            guard let thumbnail = generateThumbnail(for: url) else { return nil }
            return ScreenshotItem(url: url, createdAt: date, thumbnail: thumbnail)
        }

        latestScreenshots = newItems
    }

    // MARK: - Thumbnail Generation

    private func generateThumbnail(for url: URL) -> NSImage? {
        guard let original = NSImage(contentsOf: url) else { return nil }

        let originalSize = original.size
        guard originalSize.width > 0, originalSize.height > 0 else { return nil }

        let maxDimension: CGFloat = 300
        let scale = min(maxDimension / originalSize.width, maxDimension / originalSize.height, 1.0)
        let targetSize = NSSize(
            width: round(originalSize.width * scale),
            height: round(originalSize.height * scale)
        )

        let thumbnail = NSImage(size: targetSize, flipped: false) { drawRect in
            original.draw(in: drawRect)
            return true
        }

        return thumbnail
    }
}
