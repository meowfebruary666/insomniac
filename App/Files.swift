import CoreText
import CoreTransferable
import UIKit
import UniformTypeIdentifiers

/// The user's own pictures, videos and fonts. They stay on this iPhone.
enum Files {
    static let home: URL = {
        let url = URL.applicationSupportDirectory.appending(path: "insomniac")
        try? FileManager.default.createDirectory(at: url.appending(path: "files"), withIntermediateDirectories: true)
        return url
    }()
    static func url(_ name: String) -> URL { home.appending(path: "files").appending(path: name) }

    static func keep(_ source: URL) throws -> String {
        let name = "\(UUID().uuidString).\(source.pathExtension.lowercased())"
        try FileManager.default.copyItem(at: source, to: url(name))
        return name
    }
    static func isVideo(_ name: String) -> Bool {
        UTType(filenameExtension: (name as NSString).pathExtension)?.conforms(to: .audiovisualContent) == true
    }
    /// Removes files no layout uses any more. Only safe at launch, while there is nothing to undo.
    static func sweep(keeping used: Set<String>) {
        let folder = home.appending(path: "files")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where !used.contains(name) {
            try? FileManager.default.removeItem(at: url(name))
        }
    }

    @MainActor private static var fonts: [String: String] = [:]
    /// Family name of an imported font file.
    @MainActor static func family(ofFont name: String) -> String? {
        if let known = fonts[name] { return known }
        let address = url(name) as CFURL
        CTFontManagerRegisterFontsForURL(address, .process, nil)
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(address) as? [CTFontDescriptor], let first = descriptors.first,
              let family = CTFontDescriptorCopyAttribute(first, kCTFontFamilyNameAttribute) as? String else { return nil }
        fonts[name] = family
        return family
    }
}

/// A photo or video from the photo library, copied without loading it into memory.
struct PickedMedia: Transferable {
    let name: String
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { PickedMedia(name: try Files.keep($0.file)) }
        FileRepresentation(importedContentType: .image) { PickedMedia(name: try Files.keep($0.file)) }
    }
}
