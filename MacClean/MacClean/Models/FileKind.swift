import Foundation
import UniformTypeIdentifiers

/// Coarse file-type buckets for the Large & Old Files filters.
enum FileKind: String, CaseIterable, Identifiable, Sendable {
    case folder
    case video
    case image
    case audio
    case archive
    case diskImage
    case document
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .folder: "Folders"
        case .video: "Video"
        case .image: "Images"
        case .audio: "Audio"
        case .archive: "Archives"
        case .diskImage: "Disk Images"
        case .document: "Documents"
        case .other: "Other"
        }
    }

    var icon: String {
        switch self {
        case .folder: "folder"
        case .video: "film"
        case .image: "photo"
        case .audio: "music.note"
        case .archive: "doc.zipper"
        case .diskImage: "opticaldiscdrive"
        case .document: "doc.text"
        case .other: "doc"
        }
    }

    static func detect(url: URL, isDirectory: Bool) -> FileKind {
        if isDirectory { return .folder }
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty, let type = UTType(filenameExtension: ext) else { return .other }

        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .diskImage) { return .diskImage }
        if type.conforms(to: .archive) { return .archive }
        if type.conforms(to: .text) || type.conforms(to: .pdf)
            || type.conforms(to: .presentation) || type.conforms(to: .spreadsheet) {
            return .document
        }
        return .other
    }
}

/// Age buckets for the Large & Old Files filters.
enum AgeFilter: String, CaseIterable, Identifiable, Sendable {
    case any = "Any age"
    case days30 = "30+ days"
    case days90 = "90+ days"
    case days180 = "180+ days"
    case days365 = "1+ year"

    var id: String { rawValue }

    var cutoff: Date? {
        let days: Int
        switch self {
        case .any: return nil
        case .days30: days = 30
        case .days90: days = 90
        case .days180: days = 180
        case .days365: days = 365
        }
        return Calendar.current.date(byAdding: .day, value: -days, to: Date())
    }
}
