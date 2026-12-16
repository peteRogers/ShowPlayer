//
//  LibraryVideo.swift
//  ShowPlayer
//
//  A user-imported video and the metadata shown in the show.
//

import Foundation
import SwiftData

@Model
final class LibraryVideo {
    /// Stable identity that survives relaunches (unlike `VidInfo.id`).
    var id: UUID
    /// Title of the work, shown large in the caption.
    var title: String
    /// Student / creator name, shown under the title in the caption.
    var name: String
    /// Free-form notes for the operator. Not shown in the show.
    var notes: String
    /// File name inside `VideoStorage.videosDirectory()`.
    var storedFilename: String
    /// Name of the file the user picked, for reference.
    var originalFilename: String
    /// Position in the playback sequence.
    var sortOrder: Int
    var durationSeconds: Double?
    var dateAdded: Date

    init(
        title: String,
        name: String = "",
        notes: String = "",
        storedFilename: String,
        originalFilename: String,
        sortOrder: Int,
        durationSeconds: Double? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.name = name
        self.notes = notes
        self.storedFilename = storedFilename
        self.originalFilename = originalFilename
        self.sortOrder = sortOrder
        self.durationSeconds = durationSeconds
        self.dateAdded = .now
    }

    /// Location of the copied video file, or nil if the storage folder is unavailable.
    var fileURL: URL? {
        try? VideoStorage.url(forStoredFilename: storedFilename)
    }

    /// False if the copied file has gone missing (e.g. app data was cleared).
    var fileExists: Bool {
        guard let url = fileURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }
}
