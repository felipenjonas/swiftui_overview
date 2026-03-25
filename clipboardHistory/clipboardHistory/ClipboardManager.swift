import Foundation
import AppKit
import Combine
import Darwin

final class ClipboardManager: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    @Published var screenshotsDirectory: URL? {
        didSet {
            persistScreenshotsDirectory()
            reconfigureScreenshotMonitoring()
        }
    }

    @Published var maxItems: Int {
        didSet {
            UserDefaults.standard.set(maxItems, forKey: Self.maxItemsDefaultsKey)
            trimToCapacity()
            saveItems()
        }
    }

    private static let screenshotsDirectoryDefaultsKey = "ScreenshotsDirectoryPath"
    private static let maxItemsDefaultsKey = "MaxClipboardItems"
    private static let preferredScreenshotsPath = "/Users/felipe/Captura de tela"

    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private let fileURL: URL
    private var screenshotsMonitor: DispatchSourceFileSystemObject?
    private var screenshotImportWorkItem: DispatchWorkItem?

    init() {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        self.fileURL = paths[0].appendingPathComponent("clipboard_history.json")
        let storedMax = UserDefaults.standard.integer(forKey: Self.maxItemsDefaultsKey)
        self.maxItems = min(500, max(10, storedMax == 0 ? 50 : storedMax))

        self.screenshotsDirectory = URL(fileURLWithPath: Self.preferredScreenshotsPath, isDirectory: true)

        loadItems()
        startMonitoring()
        startScreenshotMonitoring()
        importAllScreenshotsInFolder()
    }

    deinit {
        timer?.invalidate()
        screenshotsMonitor?.cancel()
        screenshotImportWorkItem?.cancel()
    }

    func copyItemBack(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        if item.type == .text, let text = item.textContent {
            pasteboard.setString(text, forType: .string)
        } else if item.type == .image, let data = item.imageData, let image = NSImage(data: data) {
            pasteboard.writeObjects([image])
        }
    }

    func clearHistory(keepingPinned: Bool = true) {
        if keepingPinned {
            items = items.filter(\.isPinned)
        } else {
            items.removeAll()
        }
        saveItems()
    }

    func deleteItem(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        saveItems()
    }

    func togglePin(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isPinned.toggle()
        sortItems()
        saveItems()
    }

    func setScreenshotsDirectory(path: String) {
        let expandedPath = (path as NSString).expandingTildeInPath
        screenshotsDirectory = URL(fileURLWithPath: expandedPath, isDirectory: true)
    }

    private func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
    }

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        let currentChangeCount = pasteboard.changeCount

        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount

        guard let types = pasteboard.types, !types.isEmpty else { return }

        var newItem: ClipboardItem?

        if types.contains(.png) || types.contains(.tiff) {
            if let data = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff),
               let image = NSImage(data: data),
               let tiffData = image.tiffRepresentation {
                newItem = ClipboardItem(date: Date(), type: .image, imageData: tiffData)
            }
        } else if types.contains(.string), let text = pasteboard.string(forType: .string) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                newItem = ClipboardItem(date: Date(), type: .text, textContent: trimmed)
            }
        }

        guard let item = newItem else { return }
        guard !containsDuplicate(of: item) else { return }

        DispatchQueue.main.async {
            self.items.insert(item, at: 0)
            self.sortItems()
            self.trimToCapacity()
            self.saveItems()
        }
    }

    private func containsDuplicate(of candidate: ClipboardItem) -> Bool {
        items.contains { existing in
            guard existing.type == candidate.type else { return false }
            switch candidate.type {
            case .text:
                return existing.textContent == candidate.textContent
            case .image:
                return existing.imageData == candidate.imageData
            }
        }
    }

    private func saveItems() {
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: fileURL)
        } catch {
            print("Failed to save clipboard history: \(error)")
        }
    }

    private func loadItems() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            items = try JSONDecoder().decode([ClipboardItem].self, from: data)
            sortItems()
            trimToCapacity()
        } catch {
            print("Failed to load clipboard history: \(error)")
        }
    }

    private func sortItems() {
        items.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.date > rhs.date
        }
    }

    private func trimToCapacity() {
        guard items.count > maxItems else { return }
        let pinnedCount = items.filter(\.isPinned).count
        let desiredCount = max(maxItems, pinnedCount)
        if items.count > desiredCount {
            items = Array(items.prefix(desiredCount))
        }
    }

    private func persistScreenshotsDirectory() {
        if let url = screenshotsDirectory {
            UserDefaults.standard.set(url.path, forKey: Self.screenshotsDirectoryDefaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.screenshotsDirectoryDefaultsKey)
        }
    }

    private func startScreenshotMonitoring() {
        guard let folderURL = screenshotsDirectory,
              FileManager.default.fileExists(atPath: folderURL.path) else {
            return
        }
        configureScreenshotMonitoring(for: folderURL)
    }

    private func reconfigureScreenshotMonitoring() {
        screenshotsMonitor?.cancel()
        screenshotsMonitor = nil
        startScreenshotMonitoring()
        importAllScreenshotsInFolder()
    }

    private func configureScreenshotMonitoring(for folderURL: URL) {
        let fd = open(folderURL.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete],
            queue: DispatchQueue.global(qos: .utility)
        )
        screenshotsMonitor = source

        source.setEventHandler { [weak self] in
            self?.handleScreenshotFolderChange(folderURL)
        }

        source.setCancelHandler {
            close(fd)
        }

        source.resume()
    }

    private func handleScreenshotFolderChange(_ folderURL: URL) {
        screenshotImportWorkItem?.cancel()

        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if let latest = self.findLatestScreenshot(in: folderURL) {
                self.importScreenshot(at: latest)
            }
            self.importAllScreenshotsInFolder()
        }

        screenshotImportWorkItem = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private func importAllScreenshotsInFolder() {
        guard let folderURL = screenshotsDirectory ?? resolveScreenshotsDirectory() else { return }
        let fm = FileManager.default

        guard let contents = try? fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let sorted = contents
            .filter { Self.isAllowedImageExtension($0.pathExtension) }
            .sorted { lhs, rhs in
                let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return lDate < rDate
            }

        for url in sorted {
            importScreenshot(at: url)
        }
    }

    private func importScreenshot(at url: URL) {
        guard Self.isAllowedImageExtension(url.pathExtension) else { return }
        guard let data = try? Data(contentsOf: url),
              let image = NSImage(data: data),
              let tiffData = image.tiffRepresentation else {
            return
        }

        let item = ClipboardItem(date: Date(), type: .image, imageData: tiffData)
        guard !containsDuplicate(of: item) else { return }

        DispatchQueue.main.async {
            self.items.insert(item, at: 0)
            self.sortItems()
            self.trimToCapacity()
            self.saveItems()
        }
    }

    private static func isAllowedImageExtension(_ ext: String) -> Bool {
        ["png", "jpg", "jpeg", "tiff", "heic"].contains(ext.lowercased())
    }

    private func resolveScreenshotsDirectory() -> URL? {
        let fm = FileManager.default
        let preferred = URL(fileURLWithPath: Self.preferredScreenshotsPath, isDirectory: true)
        if fm.fileExists(atPath: preferred.path) {
            return preferred
        }
        let key: CFString = "location" as CFString

        if let value = CFPreferencesCopyAppValue(key, "com.apple.screencapture" as CFString) as? String,
           !value.isEmpty {
            let expandedPath = (value as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expandedPath, isDirectory: true)
        }

        return fm.urls(for: .desktopDirectory, in: .userDomainMask).first
    }

    private func findLatestScreenshot(in folder: URL) -> URL? {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        let candidates = contents.filter { Self.isAllowedImageExtension($0.pathExtension) }

        return candidates.max { lhs, rhs in
            let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lDate < rDate
        }
    }
}
