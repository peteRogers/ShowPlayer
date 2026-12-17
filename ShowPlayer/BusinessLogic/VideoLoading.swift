//
//  VideoLoading.swift
//  ShowPlayer
//


import Foundation
import AVFoundation
import SwiftData


protocol VideoLoading {
    func loadVideos() throws -> [VideoEntry]
}

protocol AssetLoading {
    func makeAsset(filename: String) throws -> AVAsset
    func loadDuration(of asset: AVAsset) async -> CMTime?
}

/// Loads the user's library from SwiftData, in playback order.
/// Returns an empty list if nothing has been imported yet.
struct LibraryVideoLoader: VideoLoading {
    let modelContainer: ModelContainer

    func loadVideos() throws -> [VideoEntry] {
        
        let context = ModelContext(modelContainer)
        let descriptor = FetchDescriptor<LibraryVideo>(sortBy: [SortDescriptor(\.sortOrder)])
        let entries = try context.fetch(descriptor)

        //Skip missing vids
        return entries
            .filter(\.fileExists)
            .map { VideoEntry(title: $0.title, filename: $0.storedFilename, name: $0.name) }
    }
}


struct LibraryAssetLoader: AssetLoading {
    func makeAsset(filename: String) throws -> AVAsset {
        guard let url = try? VideoStorage.url(forStoredFilename: filename),
              FileManager.default.fileExists(atPath: url.path) else {
            throw VideoError.fileNotFound
        }
        return AVURLAsset(url: url)
    }

    func loadDuration(of asset: AVAsset) async -> CMTime? {
        try? await asset.load(.duration)
    }
}
