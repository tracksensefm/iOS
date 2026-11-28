//
//  QueueView.swift
//  TrackSense
//
//  Created by Russal Arya on 25/9/2025.
//

import SwiftUI
import MusicKit
internal import Combine

// Persists the shadow queue across QueueView presentations.
//final class QueueShadow: ObservableObject {
//    static let shared = QueueShadow()
//
//    @Published var previousSongs: [QueuedSong] = []
//    @Published var currentSong: Song?
//    @Published var upcomingSongs: [QueuedSong] = []
//    private var currentEntryID: MusicPlayer.Queue.Entry.ID?
//    var hasPendingEdits = false
//
//    private var cancellables = Set<AnyCancellable>()
//
//    private init() {
//        ApplicationMusicPlayer.shared.queue.objectWillChange
//            .sink { [weak self] in
//                Task { @MainActor [weak self] in self?.handleEntryChange() }
//            }
//            .store(in: &cancellables)
//    }
//
//    var isSeeded: Bool { currentSong != nil }
//
//    @MainActor
//    private func handleEntryChange() {
//        let queueRef = ApplicationMusicPlayer.shared.queue
//
//        if let newEntry = queueRef.currentEntry,
//           case .song(let newSong) = newEntry.item,
//           newEntry.id != currentEntryID {
//            currentEntryID = newEntry.id
//
//            if let first = upcomingSongs.first, first.song.id == newSong.id {
//                if let old = currentSong { previousSongs.append(QueuedSong(song: old)) }
//                upcomingSongs.removeFirst()
//            } else if let idx = upcomingSongs.firstIndex(where: { $0.song.id == newSong.id }) {
//                if let old = currentSong { previousSongs.append(QueuedSong(song: old)) }
//                previousSongs.append(contentsOf: upcomingSongs[0..<idx])
//                upcomingSongs = Array(upcomingSongs[(idx + 1)...])
//            } else if let idx = previousSongs.lastIndex(where: { $0.song.id == newSong.id }) {
//                var restored = Array(previousSongs[(idx + 1)...])
//                if let old = currentSong { restored.append(QueuedSong(song: old)) }
//                upcomingSongs = restored + upcomingSongs
//                previousSongs = Array(previousSongs[0..<idx])
//            } else {
//                if let old = currentSong { previousSongs.append(QueuedSong(song: old)) }
//            }
//
//            currentSong = newSong
//
//            if hasPendingEdits {
//                rebuildQueue()
//                hasPendingEdits = false
//            }
//        }
//
//        syncAdditions(from: queueRef)
//    }
//
//    // When no pending edits, fully resync upcoming from MusicKit.
//    // Shadow is authoritative when hasPendingEdits == true.
//    @MainActor
//    private func syncAdditions(from queueRef: ApplicationMusicPlayer.Queue) {
//        guard !hasPendingEdits else { return }
//        let all = Array(queueRef.entries)
//        guard let current = queueRef.currentEntry,
//              let idx = all.firstIndex(where: { $0.id == current.id }) else { return }
//        let musicKitUpcoming = Array(all.dropFirst(idx + 1)).compactMap { entry -> Song? in
//            guard case .song(let s) = entry.item else { return nil }
//            return s
//        }
//        upcomingSongs = musicKitUpcoming.map { QueuedSong(song: $0) }
//    }
//
//    @MainActor
//    func rebuildQueue() {
//        guard let current = currentSong else { return }
//        let player = ApplicationMusicPlayer.shared
//        let wasPlaying = player.state.playbackStatus == .playing
//        let currentTime = player.playbackTime
//        player.queue = ApplicationMusicPlayer.Queue(for: [current] + upcomingSongs.map(\.song))
//        if wasPlaying {
//            Task {
//                try? await player.play()
//                player.playbackTime = currentTime
//            }
//        } else {
//            player.playbackTime = currentTime
//        }
//    }
//}

struct QueueView: View {
    let color: Color
    let bgColor: Color

    @ObservedObject private var shadow = QueueShadow.shared

    var body: some View {
        ScrollViewReader { proxy in
            List {
//                if !shadow.previousSongs.isEmpty {
//                    historySection
//                }
//
//                if let song = shadow.currentSong {
//                    nowPlayingRow(song: song)
//                        .id("current")
//                }
//
//                upNextSection
            }
            .listStyle(.plain)
            .environment(\.editMode, .constant(.active))
            .onAppear {
//                if !shadow.isSeeded { fetchQueue() }
                proxy.scrollTo("current", anchor: .top)
            }
        }
        .foregroundStyle(color)
        .background(bgColor)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Next in Queue")
                    .font(.montserrat(size: 17, weight: .bold))
                    .tracking(17 * -0.025)
            }
        }
    }
//
//    // MARK: - History
//
//    @ViewBuilder
//    private var historySection: some View {
//        Section {
//            ForEach(Array(shadow.previousSongs.enumerated()), id: \.element.id) { index, item in
//                HStack(spacing: 12) {
//                    QueueItem(song: item.song, color: color.opacity(0.45))
//                    Spacer()
//                }
//                .contentShape(Rectangle())
//                .onTapGesture { playFromHistory(at: index) }
//                .listRowBackground(bgColor)
//                .listRowSeparatorTint(color.opacity(0.1))
//                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
//            }
//        } header: {
//            Text("History")
//                .font(.montserrat(size: 13, weight: .bold))
//                .tracking(13 * -0.025)
//                .foregroundStyle(color.opacity(0.45))
//                .textCase(nil)
//                .padding(.leading, 4)
//        }
//    }
//
//    // MARK: - Now Playing
//
//    @ViewBuilder
//    private func nowPlayingRow(song: Song) -> some View {
//        HStack(spacing: 12) {
//            QueueItem(song: song, color: color)
//            Spacer()
//            Image(systemName: "waveform")
//                .font(.system(size: 16))
//                .foregroundStyle(color.opacity(0.55))
//                .symbolEffect(.variableColor.iterative, options: .repeating)
//        }
//        .listRowBackground(bgColor)
//        .listRowSeparator(.hidden)
//        .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
//    }
//
//    // MARK: - Up Next
//
//    @ViewBuilder
//    private var upNextSection: some View {
//        Section {
//            ForEach(Array(shadow.upcomingSongs.enumerated()), id: \.element.id) { index, item in
//                HStack(spacing: 12) {
//                    QueueItem(song: item.song, color: color)
//                    Spacer()
//                }
//                .contentShape(Rectangle())
//                .onTapGesture { playEntry(at: index) }
//                .listRowBackground(bgColor)
//                .listRowSeparatorTint(color.opacity(0.1))
//                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
//            }
//            .onMove(perform: moveEntries)
//            .onDelete(perform: removeEntries)
//        } header: {
//            if !shadow.upcomingSongs.isEmpty {
//                Text("Next in Queue")
//                    .font(.montserrat(size: 13, weight: .bold))
//                    .tracking(13 * -0.025)
//                    .foregroundStyle(color.opacity(0.45))
//                    .textCase(nil)
//                    .padding(.leading, 4)
//            }
//        }
//    }
//
//    // MARK: - Helpers
//
//    private func fetchQueue() {
//        let queueRef = ApplicationMusicPlayer.shared.queue
//        let all = Array(queueRef.entries)
//        let current = queueRef.currentEntry
//
//        if case .song(let song) = current?.item {
//            shadow.currentSong = song
//        }
//
//        if let current, let idx = all.firstIndex(where: { $0.id == current.id }) {
//            shadow.upcomingSongs = all.dropFirst(idx + 1).compactMap {
//                guard case .song(let s) = $0.item else { return nil }
//                return QueuedSong(song: s)
//            }
//        } else {
//            shadow.upcomingSongs = all.compactMap {
//                guard case .song(let s) = $0.item else { return nil }
//                return QueuedSong(song: s)
//            }
//        }
//    }
//
//    private func playEntry(at index: Int) {
//        guard let old = shadow.currentSong else { return }
//        shadow.previousSongs.append(QueuedSong(song: old))
//        shadow.currentSong = shadow.upcomingSongs[index].song
//        shadow.upcomingSongs = Array(shadow.upcomingSongs[(index + 1)...])
//        shadow.hasPendingEdits = false
//
//        guard let current = shadow.currentSong else { return }
//        let player = ApplicationMusicPlayer.shared
//        player.queue = ApplicationMusicPlayer.Queue(for: [current] + shadow.upcomingSongs.map(\.song))
//        Task {
//            do { try await player.play() } catch {
//                print("Playback failed: \(error)")
//            }
//        }
//    }
//
//    private func playFromHistory(at index: Int) {
//        var restored = Array(shadow.previousSongs[(index + 1)...])
//        if let old = shadow.currentSong { restored.append(QueuedSong(song: old)) }
//        shadow.upcomingSongs = restored + shadow.upcomingSongs
//        shadow.currentSong = shadow.previousSongs[index].song
//        shadow.previousSongs = Array(shadow.previousSongs[0..<index])
//        shadow.hasPendingEdits = false
//
//        guard let current = shadow.currentSong else { return }
//        let player = ApplicationMusicPlayer.shared
//        player.queue = ApplicationMusicPlayer.Queue(for: [current] + shadow.upcomingSongs.map(\.song))
//        Task {
//            do { try await player.play() } catch {
//                print("Playback failed: \(error)")
//            }
//        }
//    }
//
//    private func removeEntries(at offsets: IndexSet) {
//        shadow.upcomingSongs.remove(atOffsets: offsets)
//        shadow.hasPendingEdits = true
//    }
//
//    private func moveEntries(from source: IndexSet, to destination: Int) {
//        shadow.upcomingSongs.move(fromOffsets: source, toOffset: destination)
//        shadow.hasPendingEdits = true
//    }
}
