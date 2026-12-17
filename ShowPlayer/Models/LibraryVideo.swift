//
//  LibraryVideo.swift
//  ShowPlayer
//
//  A user-imported video and the metadata shown in the show.
//

import Foundation
import SwiftData
import CoreLocation

@Model
final class LibraryVideo {
    /// id survives relaunching
    var id: UUID
    var title: String
    var name: String
    var notes: String
    /// File name inside `VideoStorage - this could be different from original
    var storedFilename: String
    var originalFilename: String
    var sortOrder: Int
    var durationSeconds: Double?
    var dateAdded: Date
    /// When the video was recorded, from embedded metadata. Nil if the file didn't include it.
    var creationDate: Date?
    /// Recording location from embedded metadata. Nil if the file didn't include it.
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?

    init(
        title: String,
        name: String = "",
        notes: String = "",
        storedFilename: String,
        originalFilename: String,
        sortOrder: Int,
        durationSeconds: Double? = nil,
        creationDate: Date? = nil,
        location: VideoLocation? = nil
    ) {
        self.creationDate = creationDate
        self.latitude = location?.latitude
        self.longitude = location?.longitude
        self.altitude = location?.altitude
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

    /// Recording coordinate, if the video had location metadata.
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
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
