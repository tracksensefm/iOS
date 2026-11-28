//
//  SearchViewModel.swift
//  TrackSense
//
//  Created by Russal Arya on 21/4/2026.
//

import SwiftUI
import MusicKit
internal import Combine

private func nameScore(_ name: String, _ query: String) -> Int {
    let n = name.lowercased()
    if n == query { return 100 }
    if n.hasPrefix(query) { return 80 }
    if n.contains(query) { return 60 }
    return 0
}

private func artistScore(_ artist: String, _ query: String) -> Int {
    let a = artist.lowercased()
    if a == query { return 50 }
    if a.hasPrefix(query) { return 40 }
    if a.contains(query) { return 20 }
    return 0
}

enum SearchResult: Identifiable {
    case song(Song)
    case album(Album)
    case artist(Artist)
    case playlist(Playlist)

    var id: String {
        switch self {
        case .song(let s): return "song-\(s.id)"
        case .album(let a): return "album-\(a.id)"
        case .artist(let ar): return "artist-\(ar.id)"
        case .playlist(let p): return "playlist-\(p.id)"
        }
    }

    func score(for query: String) -> Int {
        let q = query.lowercased()
        switch self {
        case .song(let s):
            return nameScore(s.title, q) + artistScore(s.artistName, q)
        case .album(let a):
            return nameScore(a.title, q) + artistScore(a.artistName, q)
        case .artist(let ar):
            return nameScore(ar.name, q)
        case .playlist(let p):
            return nameScore(p.name, q)
        }
    }
}

private struct RecentItemID: Codable {
    let id: String
    let type: ItemType
    enum ItemType: String, Codable { case song, album, artist, playlist }
}

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var isSearching = false
    @Published var errorMessage: String?

    @Published var mixedResults: [SearchResult] = []
    @Published var filteredSongs: [Song] = []
    @Published var filteredAlbums: [Album] = []
    @Published var filteredArtists: [Artist] = []
    @Published var filteredPlaylists: [Playlist] = []

    @Published var recentSearchTerms: [String] = []
    @Published var recentItems: [SearchResult] = []

    private var songs: [Song] = []
    private var albums: MusicItemCollection<Album> = []
    private var artists: MusicItemCollection<Artist> = []
    private var playlists: MusicItemCollection<Playlist> = []

    private let searchSubject = PassthroughSubject<String, Never>()
    private var cancellables = Set<AnyCancellable>()
    private var filterTask: Task<Void, Never>?

    private let recentTermsKey = "search.recentTerms"
    private let recentItemIDsKey = "search.recentItemIDs"

    init() {
        recentSearchTerms = UserDefaults.standard.stringArray(forKey: recentTermsKey) ?? []

        searchSubject
            .sink { [weak self] text in
                self?.isSearching = !text.isEmpty
            }
            .store(in: &cancellables)

        searchSubject
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] text in
                self?.scheduleFilter(text: text)
            }
            .store(in: &cancellables)
    }

    func updateSearchText(_ text: String) {
        searchSubject.send(text)
    }

    func updateSongs(_ newSongs: [Song]) {
        songs = newSongs
        resolveRecentItems()
    }

    func recordTap(result: SearchResult, searchText: String) {
        let itemID = recentItemID(for: result)
        var ids = loadRecentItemIDs()
        ids.removeAll { $0.id == itemID.id && $0.type == itemID.type }
        ids.insert(itemID, at: 0)
        saveRecentItemIDs(Array(ids.prefix(3)))

        var items = recentItems
        items.removeAll { $0.id == result.id }
        items.insert(result, at: 0)
        recentItems = Array(items.prefix(3))
    }

    private func recentItemID(for result: SearchResult) -> RecentItemID {
        switch result {
        case .song(let s): return RecentItemID(id: "\(s.id)", type: .song)
        case .album(let a): return RecentItemID(id: "\(a.id)", type: .album)
        case .artist(let ar): return RecentItemID(id: "\(ar.id)", type: .artist)
        case .playlist(let p): return RecentItemID(id: "\(p.id)", type: .playlist)
        }
    }

    private func loadRecentItemIDs() -> [RecentItemID] {
        guard let data = UserDefaults.standard.data(forKey: recentItemIDsKey),
              let ids = try? JSONDecoder().decode([RecentItemID].self, from: data)
        else { return [] }
        return ids
    }

    private func saveRecentItemIDs(_ ids: [RecentItemID]) {
        if let data = try? JSONEncoder().encode(ids) {
            UserDefaults.standard.set(data, forKey: recentItemIDsKey)
        }
    }

    private func resolveRecentItems() {
        let ids = loadRecentItemIDs()
        var resolved: [SearchResult] = []
        for itemID in ids {
            switch itemID.type {
            case .song:
                if let song = songs.first(where: { "\($0.id)" == itemID.id }) {
                    resolved.append(.song(song))
                }
            case .album:
                if let album = albums.first(where: { "\($0.id)" == itemID.id }) {
                    resolved.append(.album(album))
                }
            case .artist:
                if let artist = artists.first(where: { "\($0.id)" == itemID.id }) {
                    resolved.append(.artist(artist))
                }
            case .playlist:
                if let playlist = playlists.first(where: { "\($0.id)" == itemID.id }) {
                    resolved.append(.playlist(playlist))
                }
            }
        }
        recentItems = resolved
    }

    private func scheduleFilter(text: String) {
        filterTask?.cancel()
        filterTask = Task {
            await applyFilter(text: text)
        }
    }

    private func applyFilter(text: String) async {
        isSearching = false
        guard !text.isEmpty else {
            mixedResults = []
            filteredSongs = []
            filteredAlbums = []
            filteredArtists = []
            filteredPlaylists = []
            return
        }

        let songs = self.songs
        let albums = self.albums
        let artists = self.artists
        let playlists = self.playlists

        let (fSongs, fAlbums, fArtists, fPlaylists, mixed) = await Task.detached(priority: .userInitiated) {
            let s = songs.filter {
                $0.title.localizedCaseInsensitiveContains(text) ||
                $0.artistName.localizedCaseInsensitiveContains(text)
            }
            let al = Array(albums.filter {
                $0.title.localizedCaseInsensitiveContains(text) ||
                $0.artistName.localizedCaseInsensitiveContains(text)
            })
            let ar = Array(artists.filter { $0.name.localizedCaseInsensitiveContains(text) })
            let pl = Array(playlists.filter { $0.name.localizedCaseInsensitiveContains(text) })

            let all: [SearchResult] =
                s.map { .song($0) } +
                al.map { .album($0) } +
                ar.map { .artist($0) } +
                pl.map { .playlist($0) }
            let sorted = all.sorted { $0.score(for: text) > $1.score(for: text) }

            return (s, al, ar, pl, sorted)
        }.value

        guard !Task.isCancelled else { return }
        mixedResults = mixed
        filteredSongs = fSongs
        filteredAlbums = fAlbums
        filteredArtists = fArtists
        filteredPlaylists = fPlaylists

        if !mixed.isEmpty {
            var terms = recentSearchTerms
            terms.removeAll { $0.lowercased() == text.lowercased() }
            terms.insert(text, at: 0)
            recentSearchTerms = Array(terms.prefix(5))
            UserDefaults.standard.set(recentSearchTerms, forKey: recentTermsKey)
        }
    }

    func fetchLibraryData() async {
        guard albums.isEmpty && artists.isEmpty && playlists.isEmpty else { return }
        isLoading = true
        do {
            async let albumsResult = MusicLibraryRequest<Album>().response()
            async let artistsResult = MusicLibraryRequest<Artist>().response()
            async let playlistsResult = MusicLibraryRequest<Playlist>().response()
            let (a, ar, p) = try await (albumsResult, artistsResult, playlistsResult)
            albums = a.items
            artists = ar.items
            playlists = p.items
            resolveRecentItems()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
