//
//  LibraryView.swift
//  ShowPlayer
//
//  Import videos and edit their metadata. Works on iPad and Mac Catalyst.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import MapKit

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LibraryVideo.sortOrder) private var videos: [LibraryVideo]

    @State private var selection: UUID?
    @State private var isImporterPresented = false
    @State private var isImporting = false
    @State private var importErrors: [String] = []

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(videos, id: \.id) { video in
                    LibraryRow(video: video)
                        .tag(video.id)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                delete(video)
                            }
                        }
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
            }
            .overlay {
                if videos.isEmpty {
                    ContentUnavailableView {
                        Label("No Videos", systemImage: "film.stack")
                    } description: {
                        Text("Import videos to build the show.")
                    } actions: {
                        Button("Import Videos…") { isImporterPresented = true }
                    }
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if isImporting {
                        ProgressView()
                    } else {
                        Button("Import Videos", systemImage: "plus") {
                            isImporterPresented = true
                        }
                        .keyboardShortcut("o", modifiers: .command)
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    EditButton()
                }
            }
        } detail: {
            if let video = videos.first(where: { $0.id == selection }) {
                VideoDetailForm(video: video)
            } else {
                ContentUnavailableView("Select a Video", systemImage: "film")
            }
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.movie],
            allowsMultipleSelection: true,
            onCompletion: handleImport
        )
        .alert(
            "Some videos couldn't be imported",
            isPresented: Binding(
                get: { !importErrors.isEmpty },
                set: { if !$0 { importErrors = [] } }
            )
        ) {
            Button("OK") { importErrors = [] }
        } message: {
            Text(importErrors.joined(separator: "\n"))
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importErrors = [error.localizedDescription]
        case .success(let urls):
            guard !urls.isEmpty else { return }
            isImporting = true
            Task {
                var errors: [String] = []
                var nextOrder = (videos.map(\.sortOrder).max() ?? -1) + 1
                for url in urls {
                    do {
                        // Copy + inspect happens off the main actor.
                        let imported = try await VideoStorage.importVideo(from: url)
                        let video = LibraryVideo(
                            title: imported.suggestedTitle,
                            storedFilename: imported.storedFilename,
                            originalFilename: imported.originalFilename,
                            sortOrder: nextOrder,
                            durationSeconds: imported.durationSeconds,
                            creationDate: imported.creationDate,
                            location: imported.location
                        )
                        modelContext.insert(video)
                        nextOrder += 1
                        selection = video.id
                    } catch {
                        errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
                    }
                }
                isImporting = false
                importErrors = errors
            }
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var reordered = videos
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, video) in reordered.enumerated() {
            video.sortOrder = index
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            delete(videos[index])
        }
    }

    private func delete(_ video: LibraryVideo) {
        if selection == video.id { selection = nil }
        VideoStorage.deleteFile(storedFilename: video.storedFilename)
        modelContext.delete(video)
    }
}

private struct LibraryRow: View {
    let video: LibraryVideo

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(video.title.isEmpty ? "Untitled" : video.title)
                .font(.headline)
            HStack {
                Text(video.name.isEmpty ? "No name" : video.name)
                Spacer()
                if let seconds = video.durationSeconds {
                    Text(formattedDuration(seconds))
                        .monospacedDigit()
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

private struct VideoDetailForm: View {
    @Bindable var video: LibraryVideo

    var body: some View {
        Form {
            Section("Caption") {
                TextField("Title", text: $video.title)
                TextField("Name", text: $video.name)
            }
            Section("Notes") {
                TextField("Notes", text: $video.notes, axis: .vertical)
                    .lineLimit(3...8)
            }
            Section("File") {
                LabeledContent("Original File", value: video.originalFilename)
                if let seconds = video.durationSeconds {
                    LabeledContent("Duration", value: formattedDuration(seconds))
                }
                if let created = video.creationDate {
                    LabeledContent("Recorded", value: created.formatted(date: .abbreviated, time: .shortened))
                }
                LabeledContent("Added", value: video.dateAdded.formatted(date: .abbreviated, time: .shortened))
                if !video.fileExists {
                    Label("Video file is missing", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            if let coordinate = video.coordinate {
                Section("Location") {
                    LabeledContent(
                        "Coordinates",
                        value: "\(coordinate.latitude.formatted(.number.precision(.fractionLength(5)))), \(coordinate.longitude.formatted(.number.precision(.fractionLength(5))))"
                    )
                    if let altitude = video.altitude {
                        LabeledContent(
                            "Altitude",
                            value: Measurement(value: altitude, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated))
                        )
                    }
                    Map(initialPosition: .region(MKCoordinateRegion(
                        center: coordinate,
                        latitudinalMeters: 1000,
                        longitudinalMeters: 1000
                    ))) {
                        Marker(video.title.isEmpty ? "Video" : video.title, coordinate: coordinate)
                    }
                    .frame(height: 200)
                    .clipShape(.rect(cornerRadius: 8))
                }
            }
        }
        .navigationTitle(video.title.isEmpty ? "Untitled" : video.title)
    }
}

private func formattedDuration(_ seconds: Double) -> String {
    Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
}

#Preview {
    LibraryView()
        .modelContainer(for: LibraryVideo.self, inMemory: true)
}
