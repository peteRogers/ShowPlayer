//
//  VideoLoading.swift
//  ShowPlayer
//
//  Abstraction over "where does the list of videos come from?".
//

import Foundation
import AVFoundation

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
