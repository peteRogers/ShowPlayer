//
//  VideoStorage.swift
//  ShowPlayer
//
//  Copies user-picked videos into the app's own container so they keep
//  working after relaunch, regardless of where the original lives.
//

import Foundation
import AVFoundation

/// What we learned about a video while importing it.
struct ImportedVideo {
    let storedFilename: String
    let originalFilename: String
    let suggestedTitle: String
    let durationSeconds: Double?
}

enum VideoImportError: LocalizedError {
    case notPlayable

    var errorDescription: String? {
        switch self {
        case .notPlayable: "This file can't be played."
        }
    }
}

enum VideoStorage {
    /// Application Support/Videos, created on first use.
    static func videosDirectory() throws -> URL {
        let directory = URL.applicationSupportDirectory.appendingPathComponent("Videos", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func url(forStoredFilename filename: String) throws -> URL {
        try videosDirectory().appendingPathComponent(filename)
    }

    /// Copies the file at `sourceURL` into app storage and reads its basic metadata.
    /// Runs off the main actor, so large copies don't block the UI.
    /// `sourceURL` may be security-scoped (from `.fileImporter`); access is handled here.
    static func importVideo(from sourceURL: URL) async throws -> ImportedVideo {
        let isScoped = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if isScoped { sourceURL.stopAccessingSecurityScopedResource() }
        }

        // Unique name so importing two files called "final.mp4" can't collide.
        let ext = sourceURL.pathExtension
        let storedFilename = UUID().uuidString + (ext.isEmpty ? "" : ".\(ext)")
        let destination = try url(forStoredFilename: storedFilename)
        try FileManager.default.copyItem(at: sourceURL, to: destination)

        do {
            let asset = AVURLAsset(url: destination)
            let (isPlayable, duration, metadata) = try await asset.load(.isPlayable, .duration, .commonMetadata)
            guard isPlayable else { throw VideoImportError.notPlayable }

            // Prefer an embedded title; fall back to the file name.
            var title = sourceURL.deletingPathExtension().lastPathComponent
            if let item = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierTitle).first,
               let embedded = try? await item.load(.stringValue),
               !embedded.isEmpty {
                title = embedded
            }

            let seconds = duration.seconds
            return ImportedVideo(
                storedFilename: storedFilename,
                originalFilename: sourceURL.lastPathComponent,
                suggestedTitle: title,
                durationSeconds: seconds.isFinite ? seconds : nil
            )
        } catch {
            // Don't leave an orphaned copy behind if the file turned out to be unusable.
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    static func deleteFile(storedFilename: String) {
        guard let url = try? url(forStoredFilename: storedFilename) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
