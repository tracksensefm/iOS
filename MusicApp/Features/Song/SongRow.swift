//
//  SongRow.swift
//  Resonate
//
//  Created by Russal Arya on 21/9/2025.
//

import SwiftUI
import MusicKit

struct SongRow: View {
    let song: Song
    let toggleAddPlaylists: () -> Void
    let onTap: () -> Void

    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var sessionManager: SessionManager

    @State private var isMenuVisible = false
    @State private var isAddPlaylistsSheetVisible = false
    @State private var songAlbum: Album?
    @State private var songArtist: Artist?

    var body: some View {
        MusicItemBlock(
            artwork: song.artwork,
            title: song.title,
            artistName: song.artistName,
            playCount: song.playCount,
            removeSpacer: false,
            removeEllipsis: false,
            onEllipsisTap: { isMenuVisible = true },
            onLongPress: { isMenuVisible = true }
        ) {
            onTap()
        }
        .navigationDestination(item: $songAlbum) { album in AlbumView(album: album) }
        .navigationDestination(item: $songArtist) { artist in ArtistView(artist: artist) }
        .sheet(isPresented: $isMenuVisible) {
            NavigationStack {
                CustomMenu(
                    artwork: song.artwork,
                    title: song.title,
                    subtitle: song.artistName,
                    color: .resonatePurple,
                    menuItems: getMenuForSong(
                        song,
                        showMessage: { msg in await showMessage(msg) },
                        showError: { msg in await showError(msg) },
                        toggleAddPlaylists: { isAddPlaylistsSheetVisible = true },
                        goToAlbum: goToAlbum,
                        goToArtist: goToArtist,
                        toggleMenu: { isMenuVisible = false },
                        sessionManager: sessionManager
                    )
                )
            }
            .background(Color.resonateWhite)
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isAddPlaylistsSheetVisible) {
            NavigationStack {
                AddToPlaylist(
                    song: song,
                    togglePlaylistsSheetVisible: { isAddPlaylistsSheetVisible = false },
                    color: .resonatePurple,
                    bgColor: .resonateWhite
                )
            }
            .foregroundStyle(Color.resonatePurple)
            .background(Color.resonateWhite)
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
        }
    }

    func goToAlbum() {
        Task {
            do {
                let detailed = try await song.with([.albums])
                if let album = detailed.albums?.first {
                    await MainActor.run {
                        isMenuVisible = false
                        songAlbum = album
                    }
                } else {
                    await showError("Album not found")
                }
            } catch {
                await showError("Failed to load album")
            }
        }
    }

    func goToArtist() {
        Task {
            do {
                let detailed = try await song.with([.artists])
                if let artist = detailed.artists?.first {
                    await MainActor.run {
                        isMenuVisible = false
                        songArtist = artist
                    }
                } else {
                    await showError("Artist not found")
                }
            } catch {
                await showError("Failed to load artist")
            }
        }
    }

    // MARK: - Show Overlays
    func showMessage(_ message: String) async {
        await displayMessage(message) { msg in
            overlayManager.showOverlay(msg)
        }
    }

    func showError(_ message: String) async {
        await displayMessage(message) { msg in
            overlayManager.showError(msg)
        }
    }
}
