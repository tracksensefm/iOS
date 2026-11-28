//
//  StatsViewModel.swift
//  TrackSense
//
//  Created by Russal Arya on 22/4/2026.
//

import SwiftUI
import MusicKit
import FirebaseDatabase
internal import Combine

@MainActor
final class StatsViewModel: ObservableObject {
    @Published var topSongs: MusicItemCollection<Song> = []
    @Published var topAlbums: MusicItemCollection<Album> = []
    @Published var albumStats: [AlbumStat] = []
    @Published var topArtists: MusicItemCollection<Artist> = []
    @Published var artistStats: [ArtistStat] = []
    @Published var playlists: MusicItemCollection<Playlist> = []
    @Published var genreStats: [GenreStat] = []

    @Published var libraryPlayedHours: Int?
    @Published var totalPlays: Int = 0

    @Published var selectedSong: Song?
    @Published var selectedAlbum: Album?
    @Published var selectedArtist: Artist?

    @Published var cloudLibraryPlayedHoursData: StatFromCloud?
    @Published var cloudTotalPlayedData: StatFromCloud?

    @Published var isSyncing = false
    @Published var syncProgress: Double = 0
    @Published var syncStepDescription: String = ""

    @Published var currentSection = 0
    @Published var selectedTopStat: Int = 0
    @Published var isShowingPlays = true

    private(set) var hasLoaded = false

    let limit = 5

    private var overlayManager: OverlayManager?
    private var authManager: AuthManager?
    private var songLibraryManager: SongLibraryManager?

    func configure(overlayManager: OverlayManager, authManager: AuthManager, songLibraryManager: SongLibraryManager) {
        self.overlayManager = overlayManager
        self.authManager = authManager
        self.songLibraryManager = songLibraryManager
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await computeStats(onStep: nil)
    }

    func loadIfNeeded(onStep: @escaping () async -> Void) async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await computeStats(onStep: onStep)
    }

    func autoSyncIfNeeded(autoSync: Bool, inProductionMode: Bool) async -> Bool {
        guard inProductionMode && autoSync else { return false }
        await syncToCloud()
        return true
    }

    func refreshStats() async {
        guard let songLibraryManager else { return }
        await songLibraryManager.refreshLibrary()
        await computeStats(onStep: nil)
    }

    private func computeStats(onStep: (() async -> Void)?) async {
        await calculateLibraryPlayedHoursAndTotalPlays()
        await onStep?()
        await fetchLibraryPlayedHoursFromRealtimeDatabase()
        await onStep?()
        await fetchTotalPlaysFromRealtimeDatabase()
        await onStep?()
        await fetchTopSongs()
        await onStep?()
        await fetchTopAlbums()
        await onStep?()
        await fetchTopArtists()
        await onStep?()
        await fetchLibraryPlaylists()
        await onStep?()
        await computeGenreStats()
        await onStep?()
    }

    func syncToCloud() async {
        guard !isSyncing else { return }
        guard let songLibraryManager else { return }

        isSyncing = true
        syncProgress = 0
        syncStepDescription = "Starting…"

        defer {
            isSyncing = false
            syncStepDescription = ""
            syncProgress = 0
        }

        await songLibraryManager.refreshLibrary()
        await calculateLibraryPlayedHoursAndTotalPlays()
        await fetchTopAlbums()
        await fetchTopArtists()
        await computeGenreStats()

        let totalSteps = 7.0
        var currentStep = 0.0

        func advance(_ desc: String) {
            currentStep += 1
            syncStepDescription = desc
            withAnimation(.easeInOut(duration: 0.2)) {
                syncProgress = currentStep / totalSteps
            }
        }

        advance("Library Hours, Total Plays")
        await updateLibraryPlayedHoursAndTotalPlaysToRealtimeDatabase()

        advance("Library Stats")
        await updateLibraryStatsToRealtimeDatabase()

        advance("Songs")
        await uploadSongsToRealtimeDatabase(songLibraryManager.songs)

        advance("Albums")
        await uploadAlbumsToRealtimeDatabase(albumStats)

        advance("Artists")
        await uploadArtistsToRealtimeDatabase(artistStats)

        advance("Genres")
        await uploadGenresToRealtimeDatabase(genreStats)
        
        advance("Updating view")
        await refreshStats()
    }

    func setCurrentSection(_ index: Int) {
        currentSection = index
    }

    func setShowingPlays(value: Bool) {
        isShowingPlays = value
        Task {
            await fetchTopSongs()
            albumStats = albumStats.sorted {
                value ? $0.totalPlayCount > $1.totalPlayCount : $0.timePlayed > $1.timePlayed
            }
            artistStats = artistStats.sorted {
                value ? $0.totalPlayCount > $1.totalPlayCount : $0.timePlayed > $1.timePlayed
            }
            genreStats = genreStats.sorted {
                value ? $0.playCount > $1.playCount : $0.minutesPlayed > $1.minutesPlayed
            }
        }
    }

    func setSelectedSong(song: Song) { selectedSong = song }
    func setSelectedAlbum(album: Album) { selectedAlbum = album }
    func setSelectedArtist(artist: Artist) { selectedArtist = artist }

    // MARK: - Private fetch methods

    private func computeGenreStats() async {
        guard let songLibraryManager else { return }

        let songsWithPlays = songLibraryManager.songs.filter { ($0.playCount ?? 0) > 0 }
        guard !songsWithPlays.isEmpty else { return }

        // song.with([.genres]) lets MusicKit resolve catalog genres regardless of library ID format.
        // Batch into groups of 25 to avoid saturating the API.
        let batchSize = 25
        var resolvedGenres: [MusicItemID: String] = [:]

        for batchStart in stride(from: 0, to: songsWithPlays.count, by: batchSize) {
            let batch = Array(songsWithPlays[batchStart..<min(batchStart + batchSize, songsWithPlays.count)])
            await withTaskGroup(of: (MusicItemID, String?).self) { group in
                for song in batch {
                    group.addTask {
                        let loaded = try? await song.with([.genres])
                        return (song.id, loaded?.genres?.first?.name)
                    }
                }
                for await (id, genre) in group {
                    if let genre { resolvedGenres[id] = genre }
                }
            }
        }

        var playCounts: [String: Int] = [:]
        var minutes: [String: Int] = [:]

        for song in songsWithPlays {
            let genre = resolvedGenres[song.id] ?? "Unknown"
            let playCount = song.playCount!
            playCounts[genre, default: 0] += playCount
            if let duration = song.duration {
                minutes[genre, default: 0] += Int(getMinutesPlayed(playCount: playCount, duration: duration))
            }
        }

        genreStats = playCounts.map { name, count in
            GenreStat(name: name, playCount: count, minutesPlayed: minutes[name] ?? 0)
        }.sorted { $0.playCount > $1.playCount }
    }

    private func calculateLibraryPlayedHoursAndTotalPlays() async {
        guard let songLibraryManager else { return }
        var durationTotal: Double = 0
        var playsTotal: Int = 0

        for song in songLibraryManager.songs {
            if let playCount = song.playCount, playCount > 0 {
                playsTotal += playCount
            }
            if let duration = song.duration {
                durationTotal += Double(song.playCount ?? 0) * duration
            }
        }

        libraryPlayedHours = Int((durationTotal / 60) / 60)
        totalPlays = playsTotal
    }

    func fetchTopSongs() async {
        guard let songLibraryManager else { return }
        let sorted = songLibraryManager.songs.sorted {
            if isShowingPlays {
                return ($0.playCount ?? 0) > ($1.playCount ?? 0)
            } else {
                let l = ($0.playCount ?? 0) * Int($0.duration ?? 0)
                let r = ($1.playCount ?? 0) * Int($1.duration ?? 0)
                return l > r
            }
        }
        topSongs = MusicItemCollection(sorted)
    }

    private func fetchTopAlbums() async {
        guard let songLibraryManager else { return }
        do {
            var albumPlayCounts: [String: Int] = [:]
            var albumTimePlayed: [String: Int] = [:]

            for song in songLibraryManager.songs {
                guard let albumTitle = song.albumTitle, !albumTitle.isEmpty else { continue }
                if let playCount = song.playCount, let duration = song.duration {
                    albumPlayCounts[albumTitle, default: 0] += playCount
                    albumTimePlayed[albumTitle, default: 0] += Int(getMinutesPlayed(playCount: playCount, duration: duration))
                }
            }

            let albumRequest = MusicLibraryRequest<Album>()
            let albumResponse = try await albumRequest.response()
            let albumsArray = Array(albumResponse.items)

            let sortedAlbums = albumsArray.sorted {
                isShowingPlays
                    ? (albumPlayCounts[$0.title] ?? 0) > (albumPlayCounts[$1.title] ?? 0)
                    : (albumTimePlayed[$0.title] ?? 0) > (albumTimePlayed[$1.title] ?? 0)
            }

            albumStats = sortedAlbums.map { album in
                AlbumStat(
                    album: album,
                    totalPlayCount: albumPlayCounts[album.title] ?? 0,
                    timePlayed: albumTimePlayed[album.title] ?? 0
                )
            }
            topAlbums = MusicItemCollection(sortedAlbums)
        } catch {
            await showError(error.localizedDescription)
        }
    }

    private func fetchTopArtists() async {
        guard let songLibraryManager else { return }
        do {
            var artistPlayCounts: [String: Int] = [:]
            var artistTimePlayed: [String: Int] = [:]

            for song in songLibraryManager.songs {
                let artistName = song.artistName
                guard !artistName.isEmpty else { continue }
                if let playCount = song.playCount, let duration = song.duration {
                    artistPlayCounts[artistName, default: 0] += playCount
                    artistTimePlayed[artistName, default: 0] += Int(getMinutesPlayed(playCount: playCount, duration: duration))
                }
            }

            let artistRequest = MusicLibraryRequest<Artist>()
            let artistResponse = try await artistRequest.response()
            let artistsArray = Array(artistResponse.items)

            let artistStatsUnsorted = artistsArray.map { artist -> ArtistStat in
                ArtistStat(
                    artist: artist,
                    totalPlayCount: artistPlayCounts[artist.name] ?? 0,
                    timePlayed: artistTimePlayed[artist.name] ?? 0
                )
            }

            artistStats = artistStatsUnsorted.sorted {
                isShowingPlays ? $0.totalPlayCount > $1.totalPlayCount : $0.timePlayed > $1.timePlayed
            }
        } catch {
            await showError(error.localizedDescription)
        }
    }

    func fetchLibraryPlaylists() async {
        do {
            let request = MusicLibraryRequest<Playlist>()
            let response = try await request.response()

            let sorted = response.items.sorted { lhs, rhs in
                let l = lhs.lastModifiedDate
                let r = rhs.lastModifiedDate
                switch (l, r) {
                case let (.some(ld), .some(rd)): return ld > rd
                case (nil, .some): return false
                case (.some, nil): return true
                case (nil, nil): return false
                }
            }

            playlists = MusicItemCollection(sorted)
        } catch {
            overlayManager?.showError("Failed to fetch playlists: \(error.localizedDescription)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                withAnimation { self?.overlayManager?.showError(nil) }
            }
        }
    }

    func fetchLibraryPlayedHoursFromRealtimeDatabase() async {
        guard let userID = authManager?.userID else {
            await showError("Not logged in")
            return
        }
        cloudLibraryPlayedHoursData = await getStatFromCloud(
            userID: userID,
            dataType: "libraryPlayedHours",
            errorMessage: "Failed to fetch library hours from Cloud",
            showError: showError
        )
    }

    func fetchTotalPlaysFromRealtimeDatabase() async {
        guard let userID = authManager?.userID else {
            await showError("Not logged in")
            return
        }
        cloudTotalPlayedData = await getStatFromCloud(
            userID: userID,
            dataType: "totalPlays",
            errorMessage: "Failed to fetch total plays from Cloud",
            showError: showError
        )
    }

    // MARK: - Cloud upload methods

    private func updateLibraryPlayedHoursAndTotalPlaysToRealtimeDatabase() async {
        guard let userID = authManager?.userID else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)

        let updates: [String: Any] = [
            "users/\(userID)/libraryPlayedHours/value": libraryPlayedHours ?? 0,
            "users/\(userID)/libraryPlayedHours/history/\(dateKey)/value": libraryPlayedHours ?? 0,
            "users/\(userID)/totalPlays/value": totalPlays,
            "users/\(userID)/totalPlays/history/\(dateKey)/value": totalPlays
        ]

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to upload library hours and total plays: \(error.localizedDescription)")
        }
    }

    private func updateLibraryStatsToRealtimeDatabase() async {
        guard let userID = authManager?.userID, let songLibraryManager else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)
        let songs = songLibraryManager.songs

        let updates: [String: Any] = [
            "users/\(userID)/songsCount/value": songs.count,
            "users/\(userID)/songsCount/history/\(dateKey)/value": songs.count,
            "users/\(userID)/albumsCount/value": albumStats.count,
            "users/\(userID)/albumsCount/history/\(dateKey)/value": albumStats.count,
            "users/\(userID)/artistsCount/value": artistStats.count,
            "users/\(userID)/artistsCount/history/\(dateKey)/value": artistStats.count
        ]

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to upload library stats: \(error.localizedDescription)")
        }
    }

    private func uploadSongsToRealtimeDatabase(_ songs: [Song]) async {
        guard let userID = authManager?.userID else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)
        var updates: [String: Any] = [:]

        for song in songs {
            guard let playCount = song.playCount else { continue }
            let safeSongId = sanitizeId(song.id.rawValue)
            let songPath = setPath(userID: userID, type: "songs", id: safeSongId)
            updates["\(songPath)/title"] = song.title
            updates["\(songPath)/artistName"] = song.artistName
            updates["\(songPath)/albumTitle"] = song.albumTitle ?? ""
            updates["\(songPath)/plays"] = playCount
            updates["\(songPath)/lastPlayedDate"] = song.lastPlayedDate?.formatted() ?? ""
            updates["\(songPath)/history/\(dateKey)/plays"] = playCount
        }

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to update songs: \(error.localizedDescription)")
        }
    }

    private func uploadAlbumsToRealtimeDatabase(_ albums: [AlbumStat]) async {
        guard let userID = authManager?.userID else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)
        var updates: [String: Any] = [:]

        for album in albums {
            let safeAlbumId = sanitizeId(album.album.id.rawValue)
            let albumPath = "users/\(userID)/albums/\(safeAlbumId)"
            updates["\(albumPath)/title"] = album.album.title
            updates["\(albumPath)/artistName"] = album.album.artistName
            updates["\(albumPath)/totalPlays"] = album.totalPlayCount
            updates["\(albumPath)/minutes"] = album.timePlayed
            updates["\(albumPath)/history/\(dateKey)/totalPlays"] = album.totalPlayCount
            updates["\(albumPath)/history/\(dateKey)/minutes"] = album.timePlayed
        }

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to update albums: \(error.localizedDescription)")
        }
    }

    private func uploadArtistsToRealtimeDatabase(_ artists: [ArtistStat]) async {
        guard let userID = authManager?.userID else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)
        var updates: [String: Any] = [:]

        for artist in artists {
            let safeArtistId = sanitizeId(artist.artist.id.rawValue)
            let artistPath = "users/\(userID)/artists/\(safeArtistId)"
            updates["\(artistPath)/name"] = artist.artist.name
            updates["\(artistPath)/totalPlays"] = artist.totalPlayCount
            updates["\(artistPath)/minutes"] = artist.timePlayed
            updates["\(artistPath)/history/\(dateKey)/totalPlays"] = artist.totalPlayCount
            updates["\(artistPath)/history/\(dateKey)/minutes"] = artist.timePlayed
        }

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to update artists: \(error.localizedDescription)")
        }
    }

    private func uploadGenresToRealtimeDatabase(_ genres: [GenreStat]) async {
        guard let userID = authManager?.userID else { return }
        let ref = Database.database().reference()
        let dateKey = sanitizeDate(Date.now)
        var updates: [String: Any] = [:]

        for genre in genres {
            let safeGenreId = sanitizeId(genre.name)
            let genrePath = "users/\(userID)/genres/\(safeGenreId)"
            updates["\(genrePath)/name"] = genre.name
            updates["\(genrePath)/totalPlays"] = genre.playCount
            updates["\(genrePath)/minutes"] = genre.minutesPlayed
            updates["\(genrePath)/history/\(dateKey)/totalPlays"] = genre.playCount
            updates["\(genrePath)/history/\(dateKey)/minutes"] = genre.minutesPlayed
        }

        do {
            try await ref.updateChildValues(updates)
        } catch {
            overlayManager?.showError("Failed to update genres: \(error.localizedDescription)")
        }
    }

    func showError(_ message: String) async {
        await displayMessage(message, setMessage: { [weak self] in self?.overlayManager?.showError($0) })
    }
}
