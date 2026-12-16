//
//  ShowPlayerApp.swift
//  ShowPlayer
//
//  Created by Peter Rogers on 20/06/2023.
//

import SwiftUI
import SwiftData

@main
struct ShowPlayerApp: App {
    // Shared by the library UI (via the environment) and the player (via its loader).
    private let modelContainer: ModelContainer
    @State private var viewModel: ViewModel

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: LibraryVideo.self)
        } catch {
            // Keep the show running on the bundled videos rather than crashing.
            print("Couldn't open library store: \(error). Using an in-memory store.")
            do {
                container = try ModelContainer(
                    for: LibraryVideo.self,
                    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                )
            } catch {
                fatalError("Couldn't create an in-memory library store: \(error)")
            }
        }
        modelContainer = container
        _viewModel = State(initialValue: ViewModel(
            loader: LibraryVideoLoader(modelContainer: container),
            assetLoader: LibraryAssetLoader()
        ))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
        }
        .modelContainer(modelContainer)
    }
}
