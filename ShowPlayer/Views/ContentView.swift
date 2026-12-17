//
//  ContentView.swift
//  showReel2023
//
//  Created by Peter Rogers on 17/06/2023.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    // Owned by ShowPlayerApp so it can be built with the library-backed loaders.
    let viewModel: ViewModel
    var body: some View {
        ZStack {
            PlayerView(player: viewModel.player)
                .onTapGesture {
                    viewModel.showList = true
                    viewModel.pausePlayer()
                }
                .zIndex(0)
            // Opaque cover driven by state the app controls, not AVFoundation timing.
            // No transition, so it appears/disappears in the exact same frame as the state change.
            if !viewModel.showVideo {
                Color.black
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .zIndex(0.5)
            }
            if viewModel.showList && !viewModel.vids.isEmpty {
                Rectangle().fill(.black).edgesIgnoringSafeArea(.all)
                ListView(model: viewModel)
                    .padding(.horizontal, 100)
                    .padding(.top, 100)
                    .zIndex(1)
            }
            if viewModel.showCaption {
                CaptionView()
                    .environment(viewModel)
                    .zIndex(2)
            }
            // Covers everything when there's nothing to play: a fresh install,
            // or after every video has been removed from the library.
            if viewModel.vids.isEmpty {
                EmptyLibraryView(model: viewModel)
                    .zIndex(3)
            }
        }
    }
}

/// Shown when no videos
struct EmptyLibraryView: View {
    var model: ViewModel
    @State private var isLibraryPresented = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ContentUnavailableView {
                Label("No Videos", systemImage: "film.stack")
            } description: {
                Text("Import videos into the library to start the show.")
            } actions: {
                Button("Open Library", systemImage: "square.and.pencil") {
                    isLibraryPresented = true
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("l", modifiers: .command)
            }
            .environment(\.colorScheme, .dark)
        }
        .libraryEditor(isPresented: $isLibraryPresented, model: model) {
            model.startShow()
        }
        .onAppear {
#if targetEnvironment(macCatalyst)
            NSCursor.unhide()
#endif
        }
        .onDisappear {
#if targetEnvironment(macCatalyst)
            NSCursor.hide()
#endif
        }
    }
}

/// Presents `LibraryView` as a sheet. On dismiss it saves the edits and
/// reloads the player's video list, then calls `onReloaded`.
private struct LibraryEditorSheet: ViewModifier {
    @Binding var isPresented: Bool
    let model: ViewModel
    let onReloaded: () -> Void
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            // Save first: the player's loader reads from a separate context,
            // which only sees saved changes.
            do {
                try modelContext.save()
            } catch {
                print("library save failed: \(error)")
            }
            model.reloadVideoList()
            onReloaded()
        }) {
            LibraryView()
        }
    }
}

extension View {
    func libraryEditor(isPresented: Binding<Bool>, model: ViewModel, onReloaded: @escaping () -> Void = {}) -> some View {
        modifier(LibraryEditorSheet(isPresented: isPresented, model: model, onReloaded: onReloaded))
    }
}

struct CaptionView: View {
    @Environment(ViewModel.self) private var viewModel
    var body: some View {
        ZStack{
            Rectangle().fill(.black)
            // Guard: the list can be empty (or shorter) after a library reload.
            if viewModel.vids.indices.contains(viewModel.videoCount) {
                VStack{
                    Text("\(viewModel.vids[viewModel.videoCount].title)" as String)
                        .font(.largeTitle)
                        .fontWeight(.heavy)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 100)
                        .padding(.bottom, 20)
                    Text("\(viewModel.vids[viewModel.videoCount].name)" as String)
                        .font(.title)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 100)
                }
            }
        }.transition(.asymmetric(insertion: .opacity.animation(.easeInOut(duration: 0.1)),
                                 removal: .opacity.animation(.easeInOut(duration: 1))))
    }
}

struct VideoView: View {
    var body: some View {
        Rectangle().fill(.red)
        Text("video View")
            .font(.largeTitle)
    }
}

//struct ListView: View {
//    @ObservedObject var model:ViewModel
//    // @Environment(\.dismiss) var dismiss
//    var body: some View {
//
//
//        VStack{
//            List {
//                ForEach(Array(model.vids.enumerated()), id: \.1.id) { (index, item) in
//                    HStack {
//                        if(index == model.videoCount){
//                            Text(item.name).font(.largeTitle).lineLimit(1).foregroundColor(.red)
//                            Text(", ").font(.largeTitle).lineLimit(1).foregroundColor(.red)
//                            Text(item.title).font(.largeTitle).lineLimit(1).foregroundColor(.red)
//                        }
//                        else{
//                            Text(item.name).font(.largeTitle).lineLimit(1).foregroundColor(.black)
//                            Text(", ").font(.largeTitle).lineLimit(1).foregroundColor(.black)
//                            Text(item.title).font(.largeTitle).lineLimit(1).foregroundColor(.black)
//                        }
//                        Spacer()
//                        Button(action: {
//                            print("foofoofoof")
//                            model.showList = false
//                            model.videoCount = index
//                            model.loadNext()
//                            print(item.title)
//                        },label: {
//                            Image(systemName: "play.rectangle")
//                                .font(Font.system(.largeTitle))
//                                .foregroundStyle(.red)
//                        }).buttonStyle(.plain)
//                            .padding()
//                    }
//                    .padding()
//                    .listRowBackground(Color.white)
//                }.background(.white)
//
//            }
//            Button(action: {
//                model.showList = false
//                model.player.play()
//            },label: {
//                Image(systemName: "xmark.circle")
//                    .font(Font.system(.largeTitle))
//                    .foregroundStyle(.red)
//            }).buttonStyle(.plain)
//                .padding(10)
//            Spacer()
//        }.onAppear{
//            NSCursor.unhide()
//        }.onDisappear{
//            NSCursor.hide()
//        }
//    }

struct ListView: View {
    var model: ViewModel
    @State private var isLibraryPresented = false

    var body: some View {
        VStack {
            // Entry point to the library editor. Only reachable once the show is paused.
            HStack {
                Spacer()
                Button("Edit Library", systemImage: "square.and.pencil") {
                    isLibraryPresented = true
                }
                .labelStyle(.iconOnly)
                .font(.title)
                .foregroundStyle(.white)
                .buttonStyle(.plain)
                .keyboardShortcut("l", modifiers: .command)
            }
//            HStack{
//                Spacer()
//                Button(action: {
//                    model.showList = false
//                    model.player.play()
//                }) {
//                    Image(systemName: "xmark.circle")
//                        .font(Font.system(.largeTitle))
//                        .foregroundStyle(.red)
//                }
//                .buttonStyle(.plain)
//                .padding(10)
//            }
            
            List {
                ForEach(Array(model.vids.enumerated()), id: \.1.id) { (index, item) in
                    HStack {
                        if(index == model.videoCount){
                            Image(systemName: "arrow.trianglehead.clockwise")
                                .font(Font.system(.largeTitle))
                                .foregroundStyle(index == model.videoCount ? .black : .white)
                        }else{
                            Image(systemName: "play.circle.fill")
                                .font(Font.system(.largeTitle))
                                .foregroundStyle(index == model.videoCount ? .black : .white)
                        }
                            (
                                Text(item.name)
                                    .fontWeight(.semibold)
                                +
                                Text("  ")
                                +
                                Text(item.title)
                                    .fontWeight(.light)
                                
                            )

                            .font(.largeTitle)
                            .foregroundColor(index == model.videoCount ? .black : .white)
                            .lineLimit(1)
                       
                       // Spacer()

                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(
                        OneCornerBevel(bevel: 10)
                            .fill(index == model.videoCount ? .white : .black)
//                        RoundedRectangle(cornerRadius: 0)
//                            .fill(index == model.videoCount ? .black : .white)
//                            //.shadow(color: .blue.opacity(0.1), radius: 4, x: 0, y: 2)
                    )
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        model.showList = false
                        model.videoCount = index
                        model.loadNext()
                        print(item.title)
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(PlainListStyle()) // cleaner look without section padding



            Spacer()
        }
        .libraryEditor(isPresented: $isLibraryPresented, model: model)
        .onAppear {
#if targetEnvironment(macCatalyst)
            NSCursor.unhide()
            #endif
        }
        .onDisappear {
#if targetEnvironment(macCatalyst)
            NSCursor.hide()
            #endif
        }
        
    }
}


struct OneCornerBevel: Shape {

    var bevel: CGFloat = 20

    func path(in rect: CGRect) -> Path {

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))                 // top-left
        path.addLine(to: CGPoint(x: rect.maxX - bevel, y: rect.minY))       // before top-right
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + bevel))       // bevel cut
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))               // right side
        path.addLine(to: CGPoint(x: rect.minX+bevel, y: rect.maxY))               // bottom
        path.addLine(to: CGPoint(x: rect.minX+bevel, y: rect.minY + bevel))
        path.closeSubpath()

        return path

    }

}
