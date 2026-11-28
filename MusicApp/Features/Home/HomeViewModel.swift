//
//  HomeViewModel.swift
//  TrackSense
//
//  Created by Russal Arya on 22/4/2026.
//

import SwiftUI
import MusicKit
internal import Combine

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var recentlyPlayedSongs: MusicItemCollection<Song> = []
    @Published var recentlyAddedAlbums: MusicItemCollection<Album> = []
    @Published var recentlyPlayedPlaylists: MusicItemCollection<Playlist> = []

    @Published var selectedSong: Song?
    @Published var selectedAlbum: Album?
    @Published var selectedPlaylist: Playlist?

    @Published var errorMessage: String?
    @Published private(set) var isLoading = false

    private var activeTask: Task<Void, Never>?

    let limit = 6

    func loadIfNeeded() async {
        guard recentlyPlayedSongs.isEmpty,
              recentlyAddedAlbums.isEmpty,
              recentlyPlayedPlaylists.isEmpty
        else { return }
        await load()
    }

    func refresh() async {
        activeTask?.cancel()
        recentlyPlayedSongs = []
        recentlyAddedAlbums = []
        recentlyPlayedPlaylists = []
        await load()
    }

    private func load() async {
        let task = Task { @MainActor in
            isLoading = true
            defer { isLoading = false }

            async let songs: () = fetchRecentlyPlayedSongs()
            async let albums: () = fetchRecentlyAddedAlbums()
            async let playlists: () = fetchRecentlyPlayedPlaylists()
            _ = await (songs, albums, playlists)
        }
        activeTask = task
        await task.value
    }

    private func fetchRecentlyPlayedSongs() async {
        do {
            var request = MusicRecentlyPlayedRequest<Song>()
            request.limit = limit
            let items = try await request.response().items
            guard !Task.isCancelled else { return }
            recentlyPlayedSongs = items
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = "Failed to fetch songs: \(error.localizedDescription)"
        }
    }

    private func fetchRecentlyAddedAlbums() async {
        do {
            var request = MusicLibraryRequest<Album>()
            request.limit = limit
            request.sort(by: \.libraryAddedDate, ascending: false)
            let items = try await request.response().items
            guard !Task.isCancelled else { return }
            recentlyAddedAlbums = items
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func fetchRecentlyPlayedPlaylists() async {
        do {
            var request = MusicLibraryRequest<Playlist>()
            request.limit = limit
            request.sort(by: \.lastPlayedDate, ascending: false)
            let items = try await request.response().items
            guard !Task.isCancelled else { return }
            recentlyPlayedPlaylists = items
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setSelectedSong(_ song: Song) {
        selectedSong = song
    }

    func setSelectedAlbum(_ album: Album) {
        selectedAlbum = album
    }

    func setSelectedPlaylist(_ playlist: Playlist) {
        selectedPlaylist = playlist
    }
}
