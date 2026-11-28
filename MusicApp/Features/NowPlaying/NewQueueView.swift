//
//  NewQueueView.swift
//  TrackSense
//
//  Created by Russal Arya on 20/4/2026.
//

import SwiftUI
import MusicKit
internal import Combine

final class QueueShadow: ObservableObject {
    static let shared = QueueShadow()

    @Published var currentSong: Song?
    @Published var previousSongs: [QueuedSong] = []
    @Published var upcomingSongs: [QueuedSong] = []
    @Published var originalSongs: [Song] = []
    private var currentEntryID: MusicPlayer.Queue.Entry.ID?
    private var lastShuffleMode: MusicPlayer.ShuffleMode = .off
    private var shufflePollTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        ApplicationMusicPlayer.shared.queue.objectWillChange
            .sink { [weak self] in
                Task { @MainActor [weak self] in self?.handleEntryChange() }
            }
            .store(in: &cancellables)

        shufflePollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.handleShuffleModeChange()
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    var isSeeded: Bool { currentSong != nil }

    @MainActor
    private func handleEntryChange() {
        let queueRef = ApplicationMusicPlayer.shared.queue
        if let newEntry = queueRef.currentEntry,
           case .song(let newSong) = newEntry.item,
           newEntry.id != currentEntryID {
            currentEntryID = newEntry.id
            currentSong = newSong
        }
        syncAdditions(from: queueRef)
    }

    @MainActor
    private func handleShuffleModeChange() {
        let newMode = ApplicationMusicPlayer.shared.state.shuffleMode ?? .off
        defer { lastShuffleMode = newMode }
        guard newMode != lastShuffleMode else { return }

        if lastShuffleMode == .songs, newMode != .songs, !originalSongs.isEmpty,
           let current = currentSong,
           let idx = originalSongs.firstIndex(where: { $0.id == current.id }) {
            previousSongs = Array(originalSongs[0..<idx]).map { QueuedSong(song: $0) }
            upcomingSongs = Array(originalSongs.dropFirst(idx + 1)).map { QueuedSong(song: $0) }
        }
    }

    @MainActor
    private func syncAdditions(from queueRef: ApplicationMusicPlayer.Queue) {
        let all = Array(queueRef.entries)
        guard let current = queueRef.currentEntry,
              let idx = all.firstIndex(where: { $0.id == current.id }) else { return }
        previousSongs = Array(all[0..<idx]).compactMap { entry -> QueuedSong? in
            guard case .song(let s) = entry.item else { return nil }
            return QueuedSong(song: s)
        }
        upcomingSongs = Array(all.dropFirst(idx + 1)).compactMap { entry -> QueuedSong? in
            guard case .song(let s) = entry.item else { return nil }
            return QueuedSong(song: s)
        }
        // Only update originalSongs while unshuffled so it's frozen when shuffle turns on.
        if (ApplicationMusicPlayer.shared.state.shuffleMode ?? .off) != .songs {
            let allSongs = previousSongs.map(\.song)
                + (currentSong.map { [$0] } ?? [])
                + upcomingSongs.map(\.song)
            originalSongs = allSongs
        }
    }
}

struct QueuedSong: Identifiable {
    let id = UUID()
    let song: Song
}

struct QueueItem: View {
    let song: Song
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(artwork: song.artwork, width: 36, height: 36, cornerRadius: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.montserrat(size: 16, weight: .bold))
                    .tracking(16 * -0.025)
                    .lineLimit(1)
                Text(song.artistName)
                    .font(.montserrat(size: 14))
                    .tracking(14 * -0.025)
                    .foregroundStyle(color.opacity(0.8))
                    .lineLimit(1)
            }
        }
    }
}

struct NewQueueView: View {
    let color: Color
    let bgColor: Color

    @ObservedObject private var shadow = QueueShadow.shared

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if let song = shadow.currentSong {
                    nowPlayingRow(song: song)
                        .id("current")
                }

                upNextSection
            }
            .listStyle(.plain)
            .onAppear {
                if !shadow.isSeeded { fetchQueue() }
                proxy.scrollTo("current", anchor: .top)
            }
        }
        .foregroundStyle(color)
        .background(bgColor)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Queue")
                    .font(.montserrat(size: 17, weight: .bold))
                    .tracking(17 * -0.025)
            }
        }
    }

    // MARK: - Now Playing

    @ViewBuilder
    private func nowPlayingRow(song: Song) -> some View {
        HStack(spacing: 12) {
            QueueItem(song: song, color: color)
            Spacer()
            Image(systemName: "waveform")
                .font(.system(size: 16))
                .foregroundStyle(color.opacity(0.55))
                .symbolEffect(.variableColor.iterative, options: .repeating)
        }
        .listRowBackground(bgColor)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
    }

    // MARK: - Up Next

    @ViewBuilder
    private var upNextSection: some View {
        Section {
            ForEach(Array(shadow.upcomingSongs.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 12) {
                    QueueItem(song: item.song, color: color)
                    Spacer()
                }
                // .contentShape(Rectangle())
                // .onTapGesture { playEntry(at: index) }
                .listRowBackground(bgColor)
                .listRowSeparatorTint(color.opacity(0.1))
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            }
            // .onMove(perform: moveEntries)
            // .onDelete(perform: removeEntries)
        } header: {
            if !shadow.upcomingSongs.isEmpty {
                Text("Next in Queue")
                    .font(.montserrat(size: 14, weight: .bold))
                    .tracking(14 * -0.025)
                    .foregroundStyle(color.opacity(0.5))
                    .textCase(nil)
                    .padding(.leading, 4)
            }
        }
    }

    // MARK: - Helpers

    private func fetchQueue() {
        let queueRef = ApplicationMusicPlayer.shared.queue
        let all = Array(queueRef.entries)
        let current = queueRef.currentEntry

        if case .song(let song) = current?.item {
            shadow.currentSong = song
        }

        if let current, let idx = all.firstIndex(where: { $0.id == current.id }) {
            shadow.previousSongs = Array(all[0..<idx]).compactMap {
                guard case .song(let s) = $0.item else { return nil }
                return QueuedSong(song: s)
            }
            shadow.upcomingSongs = all.dropFirst(idx + 1).compactMap {
                guard case .song(let s) = $0.item else { return nil }
                return QueuedSong(song: s)
            }
        } else {
            shadow.previousSongs = []
            shadow.upcomingSongs = all.compactMap {
                guard case .song(let s) = $0.item else { return nil }
                return QueuedSong(song: s)
            }
        }
    }

    private func playEntry(at index: Int) {
        guard let current = shadow.currentSong else { return }
        let selected = shadow.upcomingSongs[index].song
        let after = index + 1 < shadow.upcomingSongs.count
            ? Array(shadow.upcomingSongs[(index + 1)...])
            : []

        shadow.currentSong = selected
        shadow.upcomingSongs = after

        let player = ApplicationMusicPlayer.shared
        player.queue = ApplicationMusicPlayer.Queue(for: [selected] + after.map(\.song))
        Task {
            do { try await player.play() } catch {
                print("Playback failed: \(error)")
            }
        }
        _ = current
    }

    private func removeEntries(at offsets: IndexSet) {
        shadow.upcomingSongs.remove(atOffsets: offsets)
        applyQueueChanges()
    }

    private func moveEntries(from source: IndexSet, to destination: Int) {
        shadow.upcomingSongs.move(fromOffsets: source, toOffset: destination)
        applyQueueChanges()
    }

    @MainActor
    private func applyQueueChanges() {
        guard let current = shadow.currentSong else { return }

        let player = ApplicationMusicPlayer.shared
        let currentTime = player.playbackTime
        let wasPlaying = player.state.playbackStatus == .playing

        let newQueue = [current] + shadow.upcomingSongs.map(\.song)

        let existing = player.queue.entries.compactMap {
            if case .song(let s) = $0.item { return s.id }
            return nil
        }
        guard existing != newQueue.map(\.id) else { return }

        player.queue = ApplicationMusicPlayer.Queue(for: newQueue, startingAt: current)

        if wasPlaying {
            Task {
                do {
                    try await player.play()
                    player.playbackTime = currentTime
                } catch {
                    print("Playback failed: \(error)")
                }
            }
        } else {
            player.playbackTime = currentTime
        }
    }
}
