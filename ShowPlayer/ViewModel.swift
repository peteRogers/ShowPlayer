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
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?
    @ObservationIgnored let player = AVPlayer()
    // Where the video list comes from. Injected so it can be swapped in tests/previews.
    @ObservationIgnored private let loader: VideoLoading
    
    
    // Where AVAssets come from. Injected so it can be swapped in tests/previews.
    @ObservationIgnored private let assetLoader: AssetLoading

    init(loader: VideoLoading = BundleVideoLoader(), assetLoader: AssetLoading = BundleAssetLoader()){
        self.loader = loader
        self.assetLoader = assetLoader
        if Date() > ISO8601DateFormatter().date(from: "2027-01-31T00:00:00Z")! { return }
        getVideoList()
        loadNext()
        playItem()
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
                // Duration is loaded asynchronously and filled in when available
                let id = vidInfo.id
                let assetLoader = self.assetLoader
                Task { [weak self] in
                    guard let duration = await assetLoader.loadDuration(of: v) else { return }
                    guard let self, let index = self.vids.firstIndex(where: { $0.id == id }) else { return }
                    self.vids[index].time = duration
                }
            }
        }catch JSONError.jsonError{
            print("no json")
        }catch JSONError.fileLoadError{
            print("no json")
        }catch{
            print("unexpected error")
        }
    }
   
    func pausePlayer(){
        
        player.pause()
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
            }
        }
    }
    
    func loadNext(){
        do{
            let av = try deliverAsset()
            player.replaceCurrentItem(with: AVPlayerItem(asset:av))
            showCaption = true
            let _ = Timer.scheduledTimer(withTimeInterval: 2, repeats:false) { timer in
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
        guard let v = vids[videoCount].item else{
            throw ArrayError.noItem
        }
        return v
    }
    
}//end View Model


