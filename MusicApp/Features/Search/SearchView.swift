//
//  SearchView.swift
//  TrackSense
//
//  Created by Russal Arya on 21/4/2026.
//

import SwiftUI
import MusicKit

let standardGradient = LinearGradient(
    colors: [.black, .black, .black, .black, .black.opacity(0.6), .black.opacity(0)],
    startPoint: .top,
    endPoint: .bottom
)

struct SearchView: View {
    let userToken: String

    @EnvironmentObject var songLibraryManager: SongLibraryManager
    @EnvironmentObject var overlayManager: OverlayManager
    @StateObject private var viewModel = SearchViewModel()

    @State private var searchText = ""
    @State private var selectedSong: Song?
    @State private var selectedAlbum: Album?
    @State private var selectedArtist: Artist?
    @State private var selectedPlaylist: Playlist?
    @State private var selectedSection = 0

    private let pickerOptions = ["All", "Songs", "Albums", "Artists", "Playlists"]

    private var hasResults: Bool {
        !viewModel.mixedResults.isEmpty
    }

    let toolbarHeight: CGFloat = 64

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                Spacer().frame(height: toolbarHeight)
                if !searchText.isEmpty {
                    CustomPicker(
                        color: .resonatePurple,
                        currentSection: selectedSection,
                        setCurrentSection: { selectedSection = $0 },
                        options: pickerOptions
                    )
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                }
                if viewModel.isLoading {
                    ClassicLoadingView(text: "Loading your library")
                        .padding(.top, 40)
                } else if searchText.isEmpty {
                    if viewModel.recentSearchTerms.isEmpty && viewModel.recentItems.isEmpty {
                        DefaultTextView(
                            title: "Search your library",
                            subtitle: "Find songs, albums, artists and playlists."
                        )
                        .padding(.top, 60)
                    } else {
                        historyView
                    }
                } else if viewModel.isSearching {
                    ClassicLoadingView(text: nil)
                        .padding(.top, 40)
                } else if !hasResults {
                    NoResultsView(searchText: searchText)
                } else {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if selectedSection == 0 {
                            ForEach(viewModel.mixedResults) { result in
                                resultRow(for: result)
                            }
                        } else if selectedSection == 1 {
                            if viewModel.filteredSongs.isEmpty {
                                NoResultsView(searchText: searchText)
                            } else {
                                searchSection("Songs") {
                                    ForEach(viewModel.filteredSongs, id: \.id) { song in
                                        SongRow(song: song, toggleAddPlaylists: {}) {
                                            viewModel.recordTap(result: .song(song), searchText: searchText)
                                            selectedSong = song
                                        }
                                    }
                                }
                            }
                        } else if selectedSection == 2 {
                            if viewModel.filteredAlbums.isEmpty {
                                NoResultsView(searchText: searchText)
                            } else {
                                searchSection("Albums") {
                                    ForEach(viewModel.filteredAlbums, id: \.id) { album in
                                        MusicItemBlock(
                                            artwork: album.artwork,
                                            title: album.title,
                                            artistName: album.artistName,
                                            playCount: nil,
                                            removeSpacer: false,
                                            removeEllipsis: true,
                                            primaryColor: .resonatePurple
                                        ) {
                                            viewModel.recordTap(result: .album(album), searchText: searchText)
                                            selectedAlbum = album
                                        }
                                    }
                                }
                            }
                        } else if selectedSection == 3 {
                            if viewModel.filteredArtists.isEmpty {
                                NoResultsView(searchText: searchText)
                            } else {
                                searchSection("Artists") {
                                    ForEach(viewModel.filteredArtists, id: \.id) { artist in
                                        ArtistRow(artist: artist) {
                                            viewModel.recordTap(result: .artist(artist), searchText: searchText)
                                            selectedArtist = artist
                                        }
                                    }
                                }
                            }
                        } else if selectedSection == 4 {
                            if viewModel.filteredPlaylists.isEmpty {
                                NoResultsView(searchText: searchText)
                            } else {
                                searchSection("Playlists") {
                                    ForEach(viewModel.filteredPlaylists, id: \.id) { playlist in
                                        MusicItemBlock(
                                            artwork: playlist.artwork,
                                            title: playlist.name,
                                            artistName: playlist.curatorName,
                                            playCount: nil,
                                            removeSpacer: false,
                                            removeEllipsis: true,
                                            primaryColor: .resonatePurple
                                        ) {
                                            viewModel.recordTap(result: .playlist(playlist), searchText: searchText)
                                            selectedPlaylist = playlist
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                }

                ViewSpacer()
            }

            VStack {
                InlineSearchBar(searchText: $searchText, label: "Search your library")
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .padding(.horizontal)
            }
        }
        .background(Color.resonateWhite)
        .onChange(of: searchText) { _, text in
            viewModel.updateSearchText(text)
            if text.isEmpty { selectedSection = 0 }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            viewModel.updateSongs(songLibraryManager.songs)
        }
        .onChange(of: songLibraryManager.songs) { _, songs in
            viewModel.updateSongs(songs)
        }
        .task {
            await viewModel.fetchLibraryData()
        }
        .navigationDestination(item: $selectedSong) { song in
            SongView(song: song)
        }
        .navigationDestination(item: $selectedAlbum) { album in
            AlbumView(album: album)
        }
        .navigationDestination(item: $selectedArtist) { artist in
            ArtistView(artist: artist)
                .ignoresSafeArea(edges: .top)
        }
        .navigationDestination(item: $selectedPlaylist) { playlist in
            PlaylistView(playlist: playlist)
        }
    }

    // MARK: - History

    private var historyView: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !viewModel.recentSearchTerms.isEmpty {
                searchSection("Recent Searches", spacing: 8) {
                    ForEach(viewModel.recentSearchTerms, id: \.self) { term in
                        Button {
                            searchText = term
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                                Text(term)
                                    .font(.montserrat(size: 16))
                                    .tracking(16 * -0.025)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 2)
                    }
                }
            }

            if !viewModel.recentItems.isEmpty {
                searchSection("Recent", spacing: 14) {
                    ForEach(viewModel.recentItems) { result in
                        resultRow(for: result)
                    }
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }

    // MARK: - Rows

    @ViewBuilder
    private func resultRow(for result: SearchResult) -> some View {
        switch result {
        case .song(let song):
            SongRow(song: song, toggleAddPlaylists: {}) {
                viewModel.recordTap(result: result, searchText: searchText)
                selectedSong = song
            }
        case .album(let album):
            MusicItemBlock(
                artwork: album.artwork,
                title: album.title,
                artistName: album.artistName,
                playCount: nil,
                removeSpacer: false,
                removeEllipsis: true,
                primaryColor: .resonatePurple
            ) {
                viewModel.recordTap(result: result, searchText: searchText)
                selectedAlbum = album
            }
        case .artist(let artist):
            ArtistRow(artist: artist) {
                viewModel.recordTap(result: result, searchText: searchText)
                selectedArtist = artist
            }
        case .playlist(let playlist):
            MusicItemBlock(
                artwork: playlist.artwork,
                title: playlist.name,
                artistName: playlist.curatorName,
                playCount: nil,
                removeSpacer: false,
                removeEllipsis: true,
                primaryColor: .resonatePurple
            ) {
                viewModel.recordTap(result: result, searchText: searchText)
                selectedPlaylist = playlist
            }
        }
    }

    @ViewBuilder
    private func searchSection<Content: View>(
        _ title: String,
        spacing: CGFloat = 10,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            SectionHeader(title: title, subtitle: "", showSubtitle: false, hasLeadingPadding: false)
            content()
        }
    }
}

struct NoResultsView: View {
    var searchText: String

    var body: some View {
        DefaultTextView(
            title: "No Results for '\(searchText)'",
            subtitle: "Check the spelling or try a new search."
        )
    }
}

struct DefaultTextView: View {
    var title: String = ""
    var subtitle: String = ""

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.montserrat(size: 60))
                .foregroundColor(.secondary)
            Text(title)
                .font(.montserrat(size: 20, weight: .bold))
                .tracking(20 * -0.025)
            Text(subtitle)
                .font(.montserrat(size: 16, weight: .medium))
                .tracking(17 * -0.025)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}
