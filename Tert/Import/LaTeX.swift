import AppKit
import PDFKit

enum LaTeX {
    // Finder launches do not inherit a Terminal PATH. MacTeX and BasicTeX share this link.
    private static let compiler = "/Library/TeX/texbin/pdflatex"

    static func preview(_ url: URL, byteLimit: Int) throws -> PDFDocument? {
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw ReadError("Choose a LaTeX source file.")
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let data = try file.read(upToCount: byteLimit + 1), !data.isEmpty else {
            throw ReadError("The document is empty.")
        }
        guard data.count <= byteLimit else { throw ReadError("This file is too large for a LaTeX preview.") }
        guard FileManager.default.isExecutableFile(atPath: compiler) else {
            return try sourcePreview(data, reason: "Install MacTeX or BasicTeX for a typeset preview.")
        }

        let project = url.deletingLastPathComponent()
        do {
            return try compile(data, project: project)
        } catch let error as ReadError {
            return try sourcePreview(data, reason: error.localizedDescription)
        } catch {
            return try sourcePreview(data, reason: "pdfLaTeX couldn’t build this document.")
        }
    }

    private static func sourcePreview(_ data: Data, reason: String) throws -> PDFDocument? {
        let text = NSMutableAttributedString(string: "LaTeX source\n", attributes: [
            .font: NSFont.systemFont(ofSize: 18, weight: .semibold)
        ])
        text.append(NSAttributedString(string: reason + "\n\n", attributes: [
            .font: NSFont.systemFont(ofSize: 13)
        ]))
        let source = String(decoding: data, as: UTF8.self)
        text.append(NSAttributedString(string: source, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        ]))
        return try Importer.paginate(text)
    }

    private static func compile(_ data: Data, project: URL) throws -> PDFDocument {
        let files = FileManager.default
        let output = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: output, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: output) }

        // Sandbox paths must include /private even when Foundation returns /var.
        guard let inputPath = try project.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath,
              let outputPath = try output.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath else {
            throw ReadError("Couldn’t locate LaTeX preview folders.")
        }

        // A fixed input name keeps filenames out of TeX's command language.
        try data.write(to: output.appendingPathComponent("preview.tex"))
        try runPass(project: inputPath, output: outputPath)
        // The second pass reads labels and the table of contents from the first.
        try runPass(project: inputPath, output: outputPath)

        let pdfData = try Data(contentsOf: output.appendingPathComponent("preview.pdf"))
        guard let pdf = PDFDocument(data: pdfData), !pdf.isLocked, pdf.pageCount > 0 else {
            throw ReadError("No readable LaTeX pages were produced.")
        }
        return pdf
    }

    private static func runPass(project: String, output: String) throws {
        let process = Process()
        process.currentDirectoryURL = URL(fileURLWithPath: output, isDirectory: true)
        process.environment = [
            "HOME": output, "TEXINPUTS": ".:\(project):",
            "openin_any": "p", "openout_any": "p"
        ]
        // Limit each file to 64 MiB and cap CPU time even if Tert quits mid-pass.
        // The script is fixed. Paths are passed as separate arguments.
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", #"ulimit -f 65536 && ulimit -t 5 && exec "$@""#, "tert-latex",
            "/usr/bin/sandbox-exec", "-D", "PROJECT=\(project)", "-D", "OUTPUT=\(output)",
            "-p", sandbox, compiler, "-no-shell-escape", "-no-parse-first-line",
            "-halt-on-error", "-interaction=batchmode", "preview.tex"
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        // A looping document must not hold up the serial import queue indefinitely.
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        if finished.wait(timeout: .now() + 5) == .timedOut {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            throw ReadError("LaTeX preview timed out.")
        }
        guard process.terminationStatus == 0 else { throw ReadError("pdfLaTeX couldn’t build this document.") }
    }

    // TeX can read and write files even with shell escape disabled. Permit project
    // inputs and the TeX installation, with writes confined to this import.
    private static let sandbox = #"""
    (version 1)
    (deny default)
    (import "dyld-support.sb")
    (allow process-exec (subpath "/usr/local/texlive"))
    (allow sysctl-read)
    (allow file-read-metadata
        (subpath (param "PROJECT"))
        (path-ancestors (param "PROJECT") (param "OUTPUT") "/usr/local/texlive" "/Library/TeX" "/dev/null"))
    (allow file-read* file-map-executable
        (subpath "/System/Library") (subpath "/usr/lib") (subpath "/usr/local/texlive"))
    (allow file-read* (subpath "/Library/TeX") (literal "/dev/null"))
    (allow file-read* (require-all (subpath (param "PROJECT"))
        (regex #"\.(tex|sty|cls|clo|def|cfg|bbl|png|jpg|jpeg|pdf)$")))
    (allow file-read* file-write* (subpath (param "OUTPUT")))
    """#
}
