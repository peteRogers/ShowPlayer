//
//  VideoLoading.swift
//  ShowPlayer
//
//  Abstraction over "where does the list of videos come from?".
//

import Foundation
import AVFoundation
import SwiftData

/*
 protocol loads
 */

protocol VideoLoading {
    func loadVideos() throws -> [JSONIN]
}

/// Abstraction over "how do we turn a filename into an AVAsset?".
protocol AssetLoading {
    func makeAsset(filename: String) throws -> AVAsset
    func loadDuration(of asset: AVAsset) async -> CMTime?
}

/// Creates assets from files in the app bundle.
struct BundleAssetLoader: AssetLoading {
    var bundle: Bundle = .main

    func makeAsset(filename: String) throws -> AVAsset {
        guard let url = bundle.url(forResource: filename, withExtension: nil) else {
            throw JSONError.fileLoadError
        }
        return AVAsset(url: url)
    }

    func loadDuration(of asset: AVAsset) async -> CMTime? {
        try? await asset.load(.duration)
    }
}

/// Loads the video list from a JSON file in the app bundle.
struct BundleVideoLoader: VideoLoading {
    var resourceName = "vids"
    var bundle: Bundle = .main

    func loadVideos() throws -> [JSONIN] {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json")
        else {
            throw JSONError.fileLoadError
        }
        guard let jsonData = try? Data(contentsOf: url)
        else {
            throw JSONError.jsonError
        }
        guard let decodedData = try? JSONDecoder().decode([JSONIN].self, from: jsonData)
        else {
            throw JSONError.jsonError
        }
        return decodedData
    }
}

/// Loads the user's library (in playback order). Falls back to `fallback`
/// (the bundled vids.json by default) when the library has no playable videos,
/// so a fresh install still has something to show.
struct LibraryVideoLoader: VideoLoading {
    let modelContainer: ModelContainer
    var fallback: VideoLoading = BundleVideoLoader()

    func loadVideos() throws -> [JSONIN] {
        // A fresh context reads what's been saved, and is safe to use off the main actor.
        let context = ModelContext(modelContainer)
        let descriptor = FetchDescriptor<LibraryVideo>(sortBy: [SortDescriptor(\.sortOrder)])
        let entries: [LibraryVideo]
        do {
            entries = try context.fetch(descriptor)
        } catch {
            print("library fetch failed: \(error)")
            entries = []
        }

        // Skip entries whose file has gone missing rather than failing the whole show.
        let playable = entries
            .filter(\.fileExists)
            .map { JSONIN(title: $0.title, filename: $0.storedFilename, name: $0.name) }

        return playable.isEmpty ? try fallback.loadVideos() : playable
    }
}

/// Resolves filenames against imported videos first, then the app bundle.
/// Imported files have UUID names, so they can't collide with bundled ones.
struct LibraryAssetLoader: AssetLoading {
    var fallback = BundleAssetLoader()

    func makeAsset(filename: String) throws -> AVAsset {
        if let url = try? VideoStorage.url(forStoredFilename: filename),
           FileManager.default.fileExists(atPath: url.path) {
            return AVURLAsset(url: url)
        }
        return try fallback.makeAsset(filename: filename)
    }

    func loadDuration(of asset: AVAsset) async -> CMTime? {
        await fallback.loadDuration(of: asset)
    }
}
