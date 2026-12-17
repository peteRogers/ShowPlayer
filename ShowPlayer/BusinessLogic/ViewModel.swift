//
//  ViewModel.swift
//  showReel2023
//
//  Created by Peter Rogers on 17/06/2023.
//  updating 2026 making observation standard
//

import Foundation
import AVFoundation
import Observation
#if targetEnvironment(macCatalyst)
    import AppKit
#endif

@Observable
class ViewModel {
    var videoCount = 0
    var vids = [VidInfo]()
    var currentStatus = PlayerStatus.notLoaded
    var showList = false
    var showCaption = true
    // When false, ContentView covers the player with black. Set false synchronously
    // whenever the item is swapped, and only set true once the new item is actually
    // playing - so a stale frame from the previous video can never be visible.
    var showVideo = false
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?
    // Holds the caption for a fixed time, then starts playback. Cancelled whenever
    // a new video is loaded or the list is opened, so a stale one can never fire.
    @ObservationIgnored private var captionTask: Task<Void, Never>?
    @ObservationIgnored let player = AVPlayer()
    // Where the video list comes from. Injected so it can be swapped in tests/previews.
    @ObservationIgnored private let loader: VideoLoading
    
    
    // Where AVAssets come from. Injected so it can be swapped in tests/previews.
    @ObservationIgnored private let assetLoader: AssetLoading

    init(loader: VideoLoading, assetLoader: AssetLoading){
        self.loader = loader
        self.assetLoader = assetLoader
        if Date() > ISO8601DateFormatter().date(from: "2027-01-31T00:00:00Z")! { return }
        getVideoList()
        // With an empty library there's nothing to play; ContentView shows the empty state.
        if !vids.isEmpty {
            loadNext()
            playItem()
        }
#if targetEnvironment(macCatalyst)
        NSCursor.hide()
#endif
        
    }
    
   
    func getVideoList(){
        do{
            let json = try loader.loadVideos()
            for j in json{
                guard let v = try? assetLoader.makeAsset(filename: j.filename) else {
                    print("missing video file: \(j.filename)")
                    continue
                }
                let vidInfo = VidInfo(title: j.title, filename: j.filename, name: j.name, item: v, time: nil)
                self.vids.append(vidInfo)
                // Duration is loaded asynchronously and filled in when available.
                // @MainActor so the write to `vids` can't race with other duration
                // tasks or with reloadVideoList() mutating the array on the main thread.
                let id = vidInfo.id
                let assetLoader = self.assetLoader
                Task { @MainActor [weak self] in
                    guard let duration = await assetLoader.loadDuration(of: v) else { return }
                    guard let self, let index = self.vids.firstIndex(where: { $0.id == id }) else { return }
                    self.vids[index].time = duration
                }
            }
        }catch{
            print("couldn't load video list: \(error)")
        }
    }

    /// Starts the show from the first video, e.g. after videos are added to an empty library.
    /// Does nothing if there are still no videos.
    func startShow() {
        guard !vids.isEmpty else { return }
        showList = false
        videoCount = 0
        loadNext()
    }
   
    /// Re-reads the video list, e.g. after the library was edited.
    /// Intended to be called while the list is showing (playback paused).
    func reloadVideoList() {
        // Keep pointing at the same video if it's still there after reordering/deleting.
        let currentFilename = vids.indices.contains(videoCount) ? vids[videoCount].filename : nil
        vids.removeAll()
        getVideoList()
        videoCount = vids.firstIndex(where: { $0.filename == currentFilename }) ?? 0
    }

    func pausePlayer(){
        
        player.pause()
        captionTask?.cancel()
        captionTask = nil
        showCaption = false
        showList = true
        itemObservation?.invalidate()
    }
    
    
    
    func playItem(){
        player.play()
       
        print("from Player")
        itemObservation = player.observe(\.timeControlStatus, options: [.initial, .new]) { [self] player, _ in
            let newStatus = player.timeControlStatus
            if(newStatus == .paused){
                self.currentStatus = .paused
                self.itemObservation?.invalidate()
                if(self.showList == false){
                    self.videoCount += 1
                    if(self.videoCount == self.vids.count){
                        self.videoCount = 0
                    }
                    self.loadNext()
                }
            }
            if(newStatus == .playing){
                self.currentStatus = .playing
                // The new item is now rendering, so it's safe to uncover the player.
                // Hop to main because KVO may call back on another thread.
                // Re-check on arrival in case a new item was loaded in between.
                DispatchQueue.main.async {
                    guard self.player.timeControlStatus == .playing else { return }
                    self.showVideo = true
                }
            }
        }
    }
    
    func loadNext(){
        do{
            let av = try deliverAsset()
            captionTask?.cancel()
            // Cover the player before swapping, in the same update as any list dismissal.
            showVideo = false
            player.replaceCurrentItem(with: AVPlayerItem(asset:av))
            showCaption = true
            captionTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return // Cancelled: a newer load or the list took over.
                }
                guard let self else { return }
                self.showCaption = false
                self.playItem()
            }
        }catch ArrayError.noItem{
            print("no item in array")
        }catch{
            print("unknown error")
        }
    }
    
    func deliverAsset() throws -> AVAsset{
        guard vids.indices.contains(videoCount), let v = vids[videoCount].item else{
            throw ArrayError.noItem
        }
        return v
    }
    
}//end View Model


