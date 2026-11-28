//
//  TrackSenseQueue.swift
//  TrackSense
//
//  DEPRECATED: Replaced by QueueShadow in NewQueueView.swift.

import SwiftUI
import MusicKit
internal import Combine

@available(*, deprecated, renamed: "QueueShadow")
@MainActor
final class TrackSenseQueue: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    
    static let shared = TrackSenseQueue()

    @Published var songs: [Song] = []
    @Published var currentIndex: Int = 0
    @Published var shuffleEnabled: Bool = false
    @Published var repeatMode: MusicPlayer.RepeatMode = .none

    private var isFeeding = false
    private var wasPlaying = false

    private init() {
        // Ensure all stored properties are initialized before using self
        defer { observePlayback() }
    }

    // MARK: - Computed

    var currentSong: Song? {
        songs.indices.contains(currentIndex) ? songs[currentIndex] : nil
    }

    var upcomingSongs: [Song] {
        guard currentIndex + 1 < songs.count else { return [] }
        return Array(songs[(currentIndex + 1)...])
    }

    // MARK: - Public API

    func play(_ newSongs: [Song], startingAt index: Int = 0) {
        songs = newSongs
        currentIndex = max(0, min(index, newSongs.count - 1))
        feedAndPlay()
    }

    func play(at index: Int) {
        guard songs.indices.contains(index) else { return }
        currentIndex = index
        feedAndPlay()
    }

    func skipToNext() {
        autoAdvance()
    }

    func skipToPrevious() {
        let playbackTime = ApplicationMusicPlayer.shared.playbackTime
        if playbackTime >= 5 || currentIndex == 0 {
            ApplicationMusicPlayer.shared.playbackTime = 0
        } else {
            currentIndex -= 1
            feedAndPlay()
        }
    }

    func append(_ song: Song) {
        songs.append(song)
    }

    func insertNext(_ song: Song) {
        let insertIndex = min(currentIndex + 1, songs.count)
        songs.insert(song, at: insertIndex)
    }

    func insertAllNext(_ newSongs: [Song]) {
        let insertIndex = min(currentIndex + 1, songs.count)
        songs.insert(contentsOf: newSongs, at: insertIndex)
    }

    func remove(at offsets: IndexSet) {
        guard !songs.isEmpty else { return }
        let removingCurrent = offsets.contains(currentIndex)
        let currentSongID = currentSong?.id

        songs.remove(atOffsets: offsets)

        if removingCurrent {
            currentIndex = min(currentIndex, max(0, songs.count - 1))
            if !songs.isEmpty { feedAndPlay() }
        } else if let id = currentSongID,
                  let newIndex = songs.firstIndex(where: { $0.id == id }) {
            currentIndex = newIndex
        }
    }

    func move(from source: IndexSet, to destination: Int) {
        let currentSongID = currentSong?.id
        songs.move(fromOffsets: source, toOffset: destination)
        if let id = currentSongID,
           let newIndex = songs.firstIndex(where: { $0.id == id }) {
            currentIndex = newIndex
        }
    }

    // MARK: - Album / Playlist resolution

    func enqueue(_ newSongs: [Song], clearExisting: Bool, addToEnd: Bool, playImmediately: Bool) {
        if clearExisting || currentSong == nil {
            play(newSongs)
        } else if addToEnd {
            newSongs.forEach { append($0) }
            if playImmediately { play(at: songs.count - newSongs.count) }
        } else {
            insertAllNext(newSongs)
            if playImmediately { skipToNext() }
        }
    }

    func resolveSongs(from album: Album) async -> [Song]? {
        guard let detailed = try? await album.with([.tracks]),
              let tracks = detailed.tracks, !tracks.isEmpty else { return nil }
        let trackIDs = tracks.map(\.id)
        var request = MusicLibraryRequest<Song>()
        request.filter(matching: \.id, memberOf: trackIDs)
        guard let response = try? await request.response() else { return nil }
        let byID = Dictionary(uniqueKeysWithValues: response.items.map { ($0.id, $0) })
        return trackIDs.compactMap { byID[$0] }
    }

    func resolveSongs(from playlist: Playlist) async -> [Song]? {
        guard let detailed = try? await playlist.with([.tracks]),
              let tracks = detailed.tracks, !tracks.isEmpty else { return nil }
        let trackIDs = tracks.map(\.id)
        var request = MusicLibraryRequest<Song>()
        request.filter(matching: \.id, memberOf: trackIDs)
        guard let response = try? await request.response() else { return nil }
        let byID = Dictionary(uniqueKeysWithValues: response.items.map { ($0.id, $0) })
        return trackIDs.compactMap { byID[$0] }
    }

    // MARK: - Private

    private func feedAndPlay() {
        guard let song = currentSong else { return }
        let player = ApplicationMusicPlayer.shared
        isFeeding = true
        player.queue = ApplicationMusicPlayer.Queue(for: [song])
        // We own shuffle/repeat — keep MusicKit's modes neutral except repeat-one,
        // which MusicKit handles correctly on a single-song queue.
        player.state.shuffleMode = .off
        player.state.repeatMode = repeatMode == .one ? .one : MusicPlayer.RepeatMode.none
        Task {
            do {
                try await player.play()
            } catch {
                print("[TrackSenseQueue] Playback failed: \(error)")
            }
            isFeeding = false
        }
    }

    private func observePlayback() {
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let status = ApplicationMusicPlayer.shared.state.playbackStatus
                switch status {
                case .playing:
                    self.wasPlaying = true
                case .stopped where self.wasPlaying && !self.isFeeding:
                    self.wasPlaying = false
                    self.autoAdvance()
                case .paused:
                    self.wasPlaying = false
                default:
                    break
                }
            }
        }
    }

    private func autoAdvance() {
        if shuffleEnabled && songs.count > 1 {
            let candidates = songs.indices.filter { $0 != currentIndex }
            if let randomIndex = candidates.randomElement() {
                currentIndex = randomIndex
                feedAndPlay()
            }
            return
        }

        if currentIndex + 1 < songs.count {
            currentIndex += 1
            feedAndPlay()
        } else if repeatMode == .all && !songs.isEmpty {
            currentIndex = 0
            feedAndPlay()
        }
        // repeatMode == .one is handled by MusicKit looping the single-song queue
    }
}
