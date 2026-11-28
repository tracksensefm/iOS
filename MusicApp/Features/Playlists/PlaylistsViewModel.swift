//
//  PlaylistsViewModel.swift
//  TrackSense
//

import SwiftUI
import MusicKit
internal import Combine

@MainActor
final class PlaylistsViewModel: ObservableObject {
    @Published var playlists: MusicItemCollection<Playlist> = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func fetchLibraryPlaylists() async {
        guard playlists.isEmpty && !isLoading else { return }
        isLoading = true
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
            errorMessage = "Failed to fetch playlists: \(error.localizedDescription)"
        }
        isLoading = false
    }
}
