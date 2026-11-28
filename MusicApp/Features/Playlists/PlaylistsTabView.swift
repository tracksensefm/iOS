//
//  PlaylistsTabView.swift
//  Resonate
//
//  Created by Russal Arya on 18/9/2025.
//

import SwiftUI
import MusicKit

struct PlaylistsTabView: View {
    let userToken: String
    @ObservedObject var viewModel: PlaylistsViewModel

    @EnvironmentObject var overlayManager: OverlayManager
    @State private var selectedPlaylist: Playlist?
    @State private var searchText = ""
    @State private var isSearchActive = false
    @State private var isHeaderCollapsed = false

    private var filteredPlaylists: [Playlist] {
        guard !searchText.isEmpty else { return Array(viewModel.playlists) }
        return viewModel.playlists.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            ($0.curatorName ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ScrollView {
            if filteredPlaylists.isEmpty && !searchText.isEmpty {
                NoResultsView(searchText: searchText)
            }
            LazyVStack(spacing: 8) {
                ForEach(filteredPlaylists, id: \.id) { playlist in
                    MusicItemBlock(
                        artwork: playlist.artwork,
                        title: playlist.name,
                        artistName: playlist.curatorName,
                        playCount: nil,
                        removeSpacer: false,
                        removeEllipsis: false,
                        primaryColor: .resonatePurple
                    ) {
                        selectedPlaylist = playlist
                    }
                }
            }
            .padding(.horizontal)

            ViewSpacer()
        }
        .background(Color.resonateWhite)
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y > 10
        } action: { _, isScrolled in
            withAnimation(.easeInOut(duration: 0.2)) { isHeaderCollapsed = isScrolled }
        }
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { oldOffset, newOffset in
            if oldOffset >= -10 && newOffset < -50 && !isSearchActive {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isSearchActive = true
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            LibraryPageHeader(
                title: "Playlists",
                searchText: $searchText,
                isSearchActive: $isSearchActive,
                isCollapsed: $isHeaderCollapsed
            )
        }
        .task {
            await viewModel.fetchLibraryPlaylists()
        }
        .onChange(of: viewModel.errorMessage) { oldValue, newValue in
            if let msg = newValue { overlayManager.showError(msg) }
        }
        .navigationDestination(item: $selectedPlaylist) { playlist in
            PlaylistView(playlist: playlist)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
    }
}

struct PlaylistsList: View {
    var selectPlaylist: (Playlist) -> Void
    let color: Color
    let onlyShowPersonalPlaylists: Bool
    
    @EnvironmentObject var overlayManager: OverlayManager

    @State private var playlists: MusicItemCollection<Playlist> = []
    
    var body: some View {
        LazyVStack(spacing: 8) {
            if onlyShowPersonalPlaylists {
                ForEach(playlists, id: \.id) { playlist in
                    if playlist.kind == .userShared {
                        MusicItemBlock(
                            artwork: playlist.artwork,
                            title: playlist.name,
                            artistName: playlist.curatorName,
                            playCount: nil,
                            removeSpacer: false,
                            removeEllipsis: true,
                            primaryColor: color,
                            secondaryColor: color.opacity(0.9)
                        ) {
                            selectPlaylist(playlist)
                        }
                    }
                }
            } else {
                ForEach(playlists, id: \.id) { playlist in
                    MusicItemBlock(
                        artwork: playlist.artwork,
                        title: playlist.name,
                        artistName: playlist.curatorName,
                        playCount: nil,
                        removeSpacer: false,
                        removeEllipsis: false,
                        primaryColor: color
                    ) {
                        selectPlaylist(playlist)
                    }
                }
            }
        }
        .task {
            await fetchLibraryPlaylists()
        }
    }

    func fetchLibraryPlaylists() async {
        do {
            // Fetch user's library playlists
            let request = MusicLibraryRequest<Playlist>()
            let response = try await request.response()

            // Sort by lastModifiedDate descending (newest first). Missing dates go to the end.
            let sorted = response.items.sorted { lhs, rhs in
                let l = lhs.lastModifiedDate
                let r = rhs.lastModifiedDate
                switch (l, r) {
                case let (.some(ld), .some(rd)):
                    return ld > rd
                case (nil, .some):
                    // place nil after any real date
                    return false
                case (.some, nil):
                    // place real date before nil
                    return true
                case (nil, nil):
                    return false
                }
            }

            await MainActor.run {
                // Wrap back into MusicItemCollection
                playlists = MusicItemCollection(sorted)
            }
        } catch {
            await MainActor.run {
                overlayManager.showError("Failed to fetch playlists: \(error.localizedDescription)")
            }
        }
    }
}

