//
//  LibraryView.swift
//  TrackSense
//
//  Created by Russal Arya on 16/12/2025.
//

import SwiftUI
import MusicKit

struct LibraryView: View {
    let userToken: String
    @ObservedObject var homeViewModel: HomeViewModel
    @ObservedObject var albumsViewModel: AlbumsViewModel
    @ObservedObject var artistsViewModel: ArtistsViewModel
    @ObservedObject var playlistsViewModel: PlaylistsViewModel
    
    @EnvironmentObject var songLibraryManager: SongLibraryManager

    var body: some View {
        HomeView(
            userToken: userToken,
            viewModel: homeViewModel,
            albumsViewModel: albumsViewModel,
            artistsViewModel: artistsViewModel,
            playlistsViewModel: playlistsViewModel,
            libraryCounts: LibraryCounts(
                songs: songLibraryManager.songs.isEmpty ? nil : songLibraryManager.songs.count,
                albums: albumsViewModel.albums.isEmpty ? nil : albumsViewModel.albums.count,
                artists: artistsViewModel.artists.isEmpty ? nil : artistsViewModel.artists.count,
                playlists: playlistsViewModel.playlists.isEmpty ? nil : playlistsViewModel.playlists.count
            )
        )
        .toolbar(.hidden, for: .navigationBar)
        .ignoresSafeArea(edges: .bottom)
    }
}
