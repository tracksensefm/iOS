//
//  HomeView.swift
//  TrackSense.fm
//
//  Created by Russal Arya on 20/9/2025.
//

import SwiftUI
import MusicKit

struct PageHeader: View {
    let text: String

    var body: some View {
        HStack() {
            Text(text)
                .font(.montserrat(size: 32, weight: .bold))
                .tracking(32 * -0.025)
                .padding(.top, 8)

            Spacer()
        }
    }
}

// MARK: - Live display grids (MusicKit objects)

struct DisplayPlaylistsInGrid: View {
    let playlists: MusicItemCollection<Playlist>
    var errorMessage: String?
    let setSelectedPlaylist: (Playlist) -> Void
    let limit: Int
    let margin: CGFloat

    var body: some View {
        if playlists.isEmpty {
            VStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(1.5)
                    .padding(.top, 20)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding(.top, 8)
                }
            }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 20) {
                ForEach(playlists.prefix(limit), id: \.id) { playlist in
                    LargeMusicItemBlock(
                        artwork: playlist.artwork,
                        title: playlist.name,
                        artistName: nil,
                        playCount: nil
                    ) {
                        setSelectedPlaylist(playlist)
                    }
                }
            }
            .padding(.horizontal, margin)
        }
    }
}

struct DisplaySongsInGrid: View {
    let songs: MusicItemCollection<Song>
    var errorMessage: String?
    let setSelectedSong: (Song) -> Void
    let limit: Int
    let margin: CGFloat

    var body: some View {
        if songs.isEmpty {
            VStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(1.5)
                    .padding(.top, 20)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding(.top, 8)
                }
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(songs.prefix(limit), id: \.id) { song in
                    SongRow(song: song, toggleAddPlaylists: {}) {
                        setSelectedSong(song)
                    }
                    .padding(.horizontal, margin)
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

struct DisplayAlbumsInGrid: View {
    let albums: MusicItemCollection<Album>
    var errorMessage: String?
    let setSelectedAlbum: (Album) -> Void
    let limit: Int
    let margin: CGFloat

    var body: some View {
        if albums.isEmpty {
            VStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(1.5)
                    .padding(.top, 20)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding(.top, 8)
                }
            }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 20) {
                ForEach(albums.prefix(limit), id: \.id) { album in
                    LargeMusicItemBlock(
                        artwork: album.artwork,
                        title: album.title,
                        artistName: album.artistName,
                        playCount: nil
                    ) {
                        setSelectedAlbum(album)
                    }
                }
            }
            .padding(.horizontal, margin)
        }
    }
}

// MARK: -

struct HomeTabButton<Destination: View>: View {
    let title: String
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            Text(title)
            Spacer()
            Image(systemName: "chevron.right")
        }
            .font(.montserrat(size: 16, weight: .bold))
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .foregroundColor(.resonatePurple)
            .glassEffect()
    }
}

struct LibraryCounts {
    var songs: Int?
    var albums: Int?
    var artists: Int?
    var playlists: Int?
}

private enum LibrarySection: Hashable {
    case songs, albums, artists, playlists
}

private struct LibraryTabButton: View {
    let icon: String
    let label: String
    let count: Int?
    let section: LibrarySection

    var body: some View {
        NavigationLink(value: section) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                VStack(alignment: .leading, spacing: 3) {
                    Text(label)
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                    Text(count.map { "\($0) \(label.lowercased())" } ?? "—")
                        .font(.montserrat(size: 13, weight: .regular))
                        .tracking(13 * -0.025)
                        .opacity(0.6)
                }
                Spacer()
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .foregroundColor(.resonatePurple)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.resonatePurple.opacity(0.06))
                    .stroke(Color.resonatePurple.opacity(0.16), style: StrokeStyle(lineWidth: 1.5))
            )
        }
        .buttonStyle(.plain)
    }
}

struct HomeView: View {
    let userToken: String
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject var albumsViewModel: AlbumsViewModel
    @ObservedObject var artistsViewModel: ArtistsViewModel
    @ObservedObject var playlistsViewModel: PlaylistsViewModel

    @State private var isSettingsVisible = false
    @State private var isHeaderCollapsed = false

    var libraryCounts: LibraryCounts?

    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var songLibraryManager: SongLibraryManager

    let margin: CGFloat = 16

    private var homeHeader: some View {
        HStack(spacing: 12) {
            Button(action: { isSettingsVisible = true }) {
                ProfilePictureView(size: 28)
                    .frame(width: 38, height: 38)
                    .glassEffect(.regular)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            if !isHeaderCollapsed {
                Text("Library")
                    .font(.montserrat(size: 32, weight: .bold))
                    .tracking(32 * -0.025)
                    .foregroundStyle(Color.resonatePurple)
                    .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
            }

            Spacer()
        }
        .padding(.horizontal)
        .frame(height: 54)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isHeaderCollapsed)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView() {
                VStack(spacing: 20) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                        LibraryTabButton(icon: "music.note", label: "Songs", count: libraryCounts?.songs, section: .songs)
                        LibraryTabButton(icon: "square.stack", label: "Albums", count: libraryCounts?.albums, section: .albums)
                        LibraryTabButton(icon: "person", label: "Artists", count: libraryCounts?.artists, section: .artists)
                        LibraryTabButton(icon: "music.note.list", label: "Playlists", count: libraryCounts?.playlists, section: .playlists)
                    }
                    .padding(.horizontal, margin)

                    VStack {
                        SectionHeader(
                            title: "Recently played",
                            subtitle: "A quick look at what you have been listening",
                            margin: margin
                        )

                        DisplaySongsInGrid(
                            songs: viewModel.recentlyPlayedSongs,
                            setSelectedSong: viewModel.setSelectedSong,
                            limit: viewModel.limit,
                            margin: margin
                        )
                    }

                    VStack {
                        SectionHeader(
                            title: "Recent albums",
                            subtitle: "Albums you have added recently",
                            margin: margin
                        )

                        DisplayAlbumsInGrid(
                            albums: viewModel.recentlyAddedAlbums,
                            setSelectedAlbum: viewModel.setSelectedAlbum,
                            limit: viewModel.limit,
                            margin: margin
                        )
                    }

                    VStack {
                        SectionHeader(
                            title: "Recent playlists",
                            subtitle: "Playlists you've explored recently",
                            margin: margin
                        )

                        DisplayPlaylistsInGrid(
                            playlists: viewModel.recentlyPlayedPlaylists,
                            setSelectedPlaylist: viewModel.setSelectedPlaylist,
                            limit: viewModel.limit,
                            margin: margin
                        )
                    }

                    ViewSpacer()
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y > 10
            } action: { _, isScrolled in
                withAnimation(.easeInOut(duration: 0.2)) {
                    isHeaderCollapsed = isScrolled
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                homeHeader
            }
        }
        .sheet(isPresented: $isSettingsVisible) {
            SettingsView()
                .environmentObject(authManager)
                .environmentObject(overlayManager)
                .environmentObject(songLibraryManager)
                .presentationDragIndicator(.visible)
        }
        .navigationDestination(item: $viewModel.selectedSong) { song in
            SongView(song: song)
        }
        .navigationDestination(item: $viewModel.selectedAlbum) { album in
            AlbumView(album: album)
        }
        .navigationDestination(item: $viewModel.selectedPlaylist) { playlist in
            PlaylistView(playlist: playlist)
        }
        .navigationDestination(for: LibrarySection.self) { section in
            switch section {
            case .songs:
                SongsTabView(userToken: userToken)
            case .albums:
                AlbumsTabView(userToken: userToken, viewModel: albumsViewModel)
            case .artists:
                ArtistsTabView(userToken: userToken, viewModel: artistsViewModel)
            case .playlists:
                PlaylistsTabView(userToken: userToken, viewModel: playlistsViewModel)
            }
        }
        .background(Color.resonateWhite)
        .onChange(of: viewModel.errorMessage) { _, message in
            if let message {
                overlayManager.showError(message)
            }
        }
    }

}
