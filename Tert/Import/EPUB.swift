import Foundation
import Compression

// Read only the entries needed for the book. Never unpack files onto disk or fetch external resources.
private struct BookArchive {
    let bytes: Data
    private var entries: [String: (Int, Int, Int, Int)] = [:]
    static let invalid = ReadError("Tert supports unencrypted EPUB books with readable XHTML text.")

    init(_ url: URL) throws {
        bytes = try Data(contentsOf: url, options: .mappedIfSafe)
        guard bytes.count >= 22,
              let eocd = bytes.range(of: Data([80,75,5,6]), options: .backwards,
                                     in: max(0, bytes.count - 65557)..<bytes.count),
              eocd.lowerBound <= bytes.count - 22 else { throw Self.invalid }
        let end = eocd.lowerBound
        var k = int(end + 16, 4)
        for _ in 0..<int(end + 10, 2) {
            guard k + 46 <= end, int(k, 4) == 0x02014b50 else { throw Self.invalid }
            let n = int(k + 28, 2)
            guard k + 46 + n <= end else { throw Self.invalid }
            let key = String(decoding: bytes[k+46..<k+46+n], as: UTF8.self)
            if int(k + 8, 2) & 1 == 0 {
                entries[key] = (int(k+42,4), int(k+20,4), int(k+24,4), int(k+10,2))
            }
            k += 46 + n + int(k+30,2) + int(k+32,2)
        }
    }

    private func int(_ p: Int, _ count: Int) -> Int {
        var result = 0
        for i in 0..<count { result |= Int(bytes[p+i]) << (8*i) }
        return result
    }

    func read(_ key: String) throws -> Data {
        guard let (offset, compressed, length, method) = entries[key], offset + 30 <= bytes.count,
              int(offset,4) == 0x04034b50, length > 0, length <= 8_388_608, compressed > 0 else { throw Self.invalid }
        let start = offset + 30 + int(offset+26,2) + int(offset+28,2)
        guard start + compressed <= bytes.count else { throw Self.invalid }
        if method == 0, compressed == length { return bytes.subdata(in: start..<start+length) }
        guard method == 8 else { throw Self.invalid }
        var result = Data(count: length + 1)
        let size = result.withUnsafeMutableBytes { dst in
            bytes.withUnsafeBytes { src in
                compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, length+1,
                    src.bindMemory(to: UInt8.self).baseAddress! + start, compressed, nil, COMPRESSION_ZLIB)
            }
        }
        guard size == length else { throw Self.invalid }
        result.count = length
        return result
    }
}

final class EPUB: NSObject, XMLParserDelegate {
    private var root = ""
    private var manifest = [String:String]()
    private var order = [String]()
    private var body = false
    private var ignore = 0
    private var chapter = ""
    private let blocks = ["p", "h1", "h2", "h3", "h4", "h5", "h6", "div", "li", "br", "blockquote", "tr"]

    static func text(from url: URL) throws -> NSAttributedString {
        let zip = try BookArchive(url)
        let index = EPUB()
        try index.parse(zip.read("META-INF/container.xml"))
        try index.parse(zip.read(index.root))
        let base = URL(fileURLWithPath: "/" + index.root).deletingLastPathComponent()
        var chapters = [String]()
        var total = 0
        for id in index.order {
            guard let href = index.manifest[id], let file = URL(string: href, relativeTo: base), file.isFileURL else { continue }
            let path = String(file.standardizedFileURL.path.dropFirst())
            let data = try zip.read(path)
            total += data.count
            guard total < 24_000_000 else { throw ReadError("This book is too large for text preview.") }
            let section = EPUB()
            try section.parse(data)
            let clean = section.chapter.components(separatedBy: .newlines).map {
                $0.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            }.filter { !$0.isEmpty }.joined(separator: "\n")
            if !clean.isEmpty { chapters.append(clean) }
        }
        guard !chapters.isEmpty else { throw BookArchive.invalid }
        return Importer.styled(chapters.joined(separator: "\n\n"), markdown: false)
    }

    private func parse(_ data: Data) throws {
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.delegate = self
        guard parser.parse() else { throw BookArchive.invalid }
    }
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes a: [String:String]) {
        switch name {
        case "rootfile": if root.isEmpty { root = a["full-path"] ?? "" }
        case "item": if let id = a["id"] { manifest[id] = a["href"] }
        case "itemref": if let id = a["idref"], a["linear"] != "no" { order.append(id) }
        case "body": body = true
        case "style", "script": ignore += 1
        default: if body && blocks.contains(name) { chapter += "\n" }
        }
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "body" { body = false }
        if name == "script" || name == "style" { ignore -= 1 }
        if body && blocks.contains(name) { chapter += "\n" }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if body && ignore == 0 { chapter += string.replacingOccurrences(of: "\n", with: " ") }
    }
}
