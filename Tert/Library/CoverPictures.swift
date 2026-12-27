import AppKit
import PDFKit
import QuickLookThumbnailing

/// Pictures of first pages for the library. PDFs are drawn here, because Quick Look can take
/// seconds for the first picture after the Mac started. It draws the other formats.
enum CoverPictures {
    /// Longest side in points, enough for the widest cover.
    private static let side: CGFloat = 340
    private static let scale: CGFloat = 2
    private static let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "Tert.Covers"
        queue.qualityOfService = .userInitiated
        queue.maxConcurrentOperationCount = 3
        return queue
    }()
    /// Pictures survive filling the library again after a pin or a search.
    private static let loaded: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 120
        return cache
    }()

    static func cached(_ url: URL) -> NSImage? { loaded.object(forKey: url.path as NSString) }

    /// Calls back on the main thread, with nil when the file has no picture. Cancelling the
    /// operation only helps while it waits; a late picture is still kept for the next time.
    static func load(_ url: URL, completion: @escaping (NSImage?) -> Void) -> Operation {
        let finish: (NSImage?) -> Void = { picture in
            if let picture { loaded.setObject(picture, forKey: url.path as NSString) }
            DispatchQueue.main.async { completion(picture) }
        }
        let operation = BlockOperation {
            if let picture = firstPage(of: url) { return finish(picture) }
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: side, height: side),
                                                       scale: scale, representationTypes: .thumbnail)
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { result, _ in finish(result?.nsImage) }
        }
        queue.addOperation(operation)
        return operation
    }

    private static func firstPage(of url: URL) -> NSImage? {
        // Reading a file that is still in iCloud would download it.
        let status = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus
        guard url.pathExtension.lowercased() == "pdf", status != .notDownloaded,
              let page = PDFDocument(url: url)?.page(at: 0) else { return nil }
        let box = page.bounds(for: .cropBox).size
        let isTurned = page.rotation % 180 != 0
        let size = isTurned ? CGSize(width: box.height, height: box.width) : box
        guard size.width > 0, size.height > 0 else { return nil }
        let fit = side / max(size.width, size.height)
        let points = CGSize(width: size.width * fit, height: size.height * fit)
        let picture = page.thumbnail(of: CGSize(width: points.width * scale, height: points.height * scale), for: .cropBox)
        picture.size = points
        return picture
    }
}
