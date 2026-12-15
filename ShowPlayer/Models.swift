//
//  Models.swift
//  ShowPlayer
//
//  Data types shared by the view model and (soon) the video loader.
//

import Foundation
import AVFoundation

/// Raw shape of one entry in vids.json.
struct JSONIN: Codable {
    let title: String
    let filename: String
    let name: String
}

/// A video the app can play, built from a `JSONIN` entry plus its loaded asset.
struct VidInfo: Identifiable {
    var title: String
    var filename: String
    var name: String
    var item: AVAsset?
    var time: CMTime?
    var id = UUID()
}

enum JSONError: Error, Equatable {
    case fileLoadError
    case jsonError
}

enum ArrayError: Error {
    case noItem
}

enum PlayerStatus {
    case playing, paused, loading, notLoaded, waiting
}
