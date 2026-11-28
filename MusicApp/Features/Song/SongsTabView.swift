//
//  SongsTabView.swift
//  Resonate
//
//  Created by Russal Arya on 18/9/2025.
//

import SwiftUI
import MusicKit

struct SongsTabView: View {
    let userToken: String

    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var songLibraryManager: SongLibraryManager

    @State private var selectedSong: Song?
    @State private var searchText = ""
    @State private var isSearchActive = false
    @State private var isHeaderCollapsed = false

    private var filteredSongs: [Song] {
        let songs = songLibraryManager.songs
        guard !searchText.isEmpty else { return songs }

        return songs.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.artistName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var groupedSongs: [String: [Song]] {
        Dictionary(grouping: filteredSongs) { song in
            guard let firstChar = song.title.first else { return "#" }
            let char = String(firstChar).uppercased()
            return char.rangeOfCharacter(from: .letters) != nil ? char : "#"
        }
    }

    private var sortedKeys: [String] {
        groupedSongs.keys.sorted { lhs, rhs in
            if lhs == "#" { return false }
            if rhs == "#" { return true }
            return lhs < rhs
        }
    }

    func showMessage(
        _ message: String
    ) async {
        await displayMessage(message, setMessage: overlayManager.showOverlay)
    }

    func playSongs(shuffle: Bool) {
        let songs = filteredSongs
        guard !songs.isEmpty else { return }
        Task {
            let player = ApplicationMusicPlayer.shared
            player.state.shuffleMode = shuffle ? .songs : .off
            player.queue = ApplicationMusicPlayer.Queue(for: songs)
            do {
                try await player.play()
            } catch {
                await showMessage("Playback failed: \(error.localizedDescription)")
            }
        }
    }

    let margin: CGFloat = 20


    var body: some View {
        ScrollView {
            if filteredSongs.isEmpty && !searchText.isEmpty {
                // No search results
                NoResultsView(searchText: searchText)
                
            } else if songLibraryManager.songs.isEmpty {
                // Empty state (only when not loading)
                if !songLibraryManager.isLoading {
                    VStack(spacing: 16) {
                        Image(systemName: "music.note.list")
                            .font(.montserrat(size: 60))
                            .foregroundColor(.secondary)
                        Text("No songs found")
                            .font(.montserrat(size: 36))
                            .fontWeight(.semibold)
                        Text("Your library songs will appear here")
                            .font(.montserrat(size: 20))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(margin)
                }
            } else {
                // Songs list (renders as soon as any songs are available)
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(sortedKeys, id: \.self) { key in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(key)
                                .font(.montserrat(size: 12, weight: .bold))
                                .padding(.leading, 4)
                            
                            
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(groupedSongs[key] ?? [], id: \.id) { song in
                                    SongRow(
                                        song: song,
                                        toggleAddPlaylists: {}
                                    ) {
                                        selectedSong = song
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y > 10
        } action: { _, isScrolled in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHeaderCollapsed = isScrolled
            }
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
        .background(Color.resonateWhite)
        .safeAreaInset(edge: .top, spacing: 0) {
            LibraryPageHeader(
                title: "Songs",
                searchText: $searchText,
                isSearchActive: $isSearchActive,
                isCollapsed: $isHeaderCollapsed,
                onPlay: { playSongs(shuffle: false) },
                onShuffle: { playSongs(shuffle: true) },
                isPlaybackDisabled: filteredSongs.isEmpty
            )
        }
        .navigationDestination(item: $selectedSong) { song in
            SongView(
                song: song
            )
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
    }
}

