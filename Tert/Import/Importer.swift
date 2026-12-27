import AppKit
import PDFKit
import ImageIO
import UniformTypeIdentifiers
import CoreText

struct ReadError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

final class Book {
    let url: URL
    let pdf: PDFDocument
    var name: String { url.lastPathComponent }
    /// The name without its extension, for tabs.
    var title: String { url.deletingPathExtension().lastPathComponent }
    /// Width over height of the first page, for its cover in the library.
    var aspect: CGFloat {
        guard let page = pdf.page(at: 0) else { return ReadingHistory.usualAspect }
        let box = page.bounds(for: .cropBox)
        let isSideways = page.rotation % 180 != 0
        guard box.width > 0, box.height > 0 else { return ReadingHistory.usualAspect }
        return isSideways ? box.height / box.width : box.width / box.height
    }
    /// The document's own contents list, or the headings found in its text.
    private(set) var contents: [ContentsEntry]
    private var lookedForHeadings = false
    /// Posted with the book when its headings turn up after it opened.
    static let contentsFound = Notification.Name("Tert.BookContentsFound")

    init(url: URL, pdf: PDFDocument) {
        self.url = url
        self.pdf = pdf
        contents = DocumentContents.entries(of: pdf)
    }

    /// Call when the document is first shown. Many PDFs carry no contents list, so look for
    /// headings in the background and post `contentsFound` if there are any.
    func findContents() {
        guard !lookedForHeadings, !pdf.isLocked else { return }
        lookedForHeadings = true
        // An encrypted document had nothing to read before its password was entered.
        if contents.isEmpty { contents = DocumentContents.entries(of: pdf) }
        guard contents.isEmpty, !pdf.isEncrypted else { return }
        let isPDF = url.pathExtension.lowercased() == "pdf"
        let converted = isPDF ? nil : pdf.dataRepresentation()
        HeadingFinder.queue.async { [url, weak self] in
            // PDFKit draws from `pdf` on the main thread, so read a copy.
            guard let copy = converted.flatMap(PDFDocument.init(data:)) ?? (isPDF ? PDFDocument(url: url) : nil) else { return }
            let found = HeadingFinder.entries(of: copy)
            guard !found.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                self.contents = found
                NotificationCenter.default.post(name: Self.contentsFound, object: self)
            }
        }
    }
}

enum Importer {
    private static let textLimit = 24 * 1024 * 1024
    static let images = ["png", "jpg", "jpeg", "heic", "heif", "tiff", "tif", "gif", "webp", "bmp"]
    static let rich: [String: NSAttributedString.DocumentType] = [
        "doc": .docFormat, "docx": .officeOpenXML, "rtf": .rtf, "odt": .openDocument
    ]
    static let extensions = ["pdf", "txt", "tex", "md", "markdown", "epub"] + images + Array(rich.keys)
    static let types = extensions.compactMap { UTType(filenameExtension: $0) }
    static func canOpen(_ url: URL) -> Bool { extensions.contains(url.pathExtension.lowercased()) }
    static let queue = DispatchQueue(label: "Tert.Import", qos: .userInitiated)

    static func load(_ url: URL) throws -> Book {
        let ext = url.pathExtension.lowercased()
        let document: PDFDocument?
        if ext == "pdf" {
            document = PDFDocument(url: url)
        } else if images.contains(ext) {
            document = try imageDocument(url)
        } else if ext == "tex" {
            document = try LaTeX.preview(url, byteLimit: textLimit)
        } else {
            guard extensions.contains(ext) else { throw ReadError("This file format is unsupported.") }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= (ext == "epub" ? 128 * 1024 * 1024 : textLimit) else {
                throw ReadError("This file is too large for text preview. Try exporting it as a PDF.")
            }
            let text: NSAttributedString
            if let type = rich[ext] {
                text = try NSAttributedString(url: url, options: [.documentType: type], documentAttributes: nil)
            } else if ext == "epub" {
                text = try EPUB.text(from: url)
            } else {
                var encoding = String.Encoding.utf8
                let source = try String(contentsOf: url, usedEncoding: &encoding)
                text = styled(source, markdown: ext != "txt")
            }
            document = try paginate(text)
        }
        guard let pdf = document, pdf.isLocked || pdf.pageCount > 0 else {
            throw ReadError("No readable pages were found. Check the file format and try again.")
        }
        return Book(url: url, pdf: pdf)
    }

    private static func imageDocument(_ url: URL) throws -> PDFDocument? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = ["tiff", "tif"].contains(url.pathExtension.lowercased()) ? CGImageSourceGetCount(source) : 1
        let buffer = NSMutableData()
        guard let sink = CGDataConsumer(data: buffer), let context = CGContext(consumer: sink, mediaBox: nil, nil) else { return nil }
        for i in 0..<count {
            try autoreleasepool {
                let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4096]
                guard let image = CGImageSourceCreateThumbnailAtIndex(source, i, opts as CFDictionary) else {
                    throw ReadError("The image could not be decoded.")
                }
                var rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
                let media = Data(bytes: &rect, count: MemoryLayout<CGRect>.size)
                context.beginPDFPage([kCGPDFContextMediaBox: media] as CFDictionary)
                context.draw(image, in: rect)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return PDFDocument(data: buffer as Data)
    }

    static func styled(_ source: String, markdown: Bool) -> NSAttributedString {
        let text = NSMutableAttributedString()
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        style.paragraphSpacing = 6
        let body = NSFont.systemFont(ofSize: 15)
        let attrs: [NSAttributedString.Key: Any] = [.font: body, .paragraphStyle: style, .foregroundColor: NSColor.black]
        if !markdown { return NSAttributedString(string: source, attributes: attrs) }
        var code = false
        for line in source.components(separatedBy: .newlines) {
            if line.hasPrefix("```") { code.toggle(); continue }
            var str = line
            var attributes = attrs
            let depth = str.prefix(while: { $0 == "#" }).count
            if !code, (1...6).contains(depth), str.dropFirst(depth).first == " " {
                str.removeFirst(depth + 1)
                attributes[.font] = NSFont.systemFont(ofSize: CGFloat(32 - depth * 3), weight: .semibold)
            } else if code {
                attributes[.font] = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
            } else if str.hasPrefix("- ") || str.hasPrefix("* ") {
                str = "  •  " + str.dropFirst(2)
            }
            if !code, let inline = try? AttributedString(markdown: str, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                for run in inline.runs {
                    let intent = run.inlinePresentationIntent ?? []
                    var a = attributes
                    var font = a[.font] as? NSFont ?? body
                    var traits = font.fontDescriptor.symbolicTraits
                    if intent.contains(.stronglyEmphasized) { traits.insert(.bold) }
                    if intent.contains(.emphasized) { traits.insert(.italic) }
                    if traits != font.fontDescriptor.symbolicTraits {
                        font = NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: font.pointSize) ?? font
                    }
                    if intent.contains(.code) { font = .monospacedSystemFont(ofSize: 13, weight: .regular) }
                    a[.font] = font
                    if run.link != nil { a[.underlineStyle] = 1 }
                    text.append(NSAttributedString(string: String(inline[run.range].characters), attributes: a))
                }
            } else {
                text.append(NSAttributedString(string: str, attributes: attributes))
            }
            text.append(NSAttributedString(string: "\n", attributes: attributes))
        }
        return text
    }

    // One vector PDF for each import. Both panes share it, including selectable text.
    static func paginate(_ text: NSAttributedString) throws -> PDFDocument? {
        guard text.length > 0 else { throw ReadError("The document is empty.") }
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 580, height: 800)
        guard let sink = CGDataConsumer(data: data), let context = CGContext(consumer: sink, mediaBox: &box, nil) else { return nil }
        let setter = CTFramesetterCreateWithAttributedString(text)
        let path = CGPath(rect: box.insetBy(dx: 58, dy: 60), transform: nil)
        var offset = 0
        while offset < text.length {
            try autoreleasepool {
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: offset, length: 0), path, nil)
                let count = CTFrameGetVisibleStringRange(frame).length
                guard count > 0 else { throw ReadError("This layout cannot be displayed as text.") }
                context.beginPDFPage(nil)
                context.textMatrix = .identity
                CTFrameDraw(frame, context)
                context.endPDFPage()
                offset += count
            }
        }
        context.closePDF()
        return PDFDocument(data: data as Data)
    }
}
