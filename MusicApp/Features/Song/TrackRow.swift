//
//  AlbumTrack.swift
//  Resonate
//
//  Created by Russal Arya on 23/9/2025.
//

import SwiftUI
import MusicKit

struct TrackRow: View {
    let track: Track
    var adjustedArtworkColor: Color
    let showArtwork: Bool
    let onTap: () -> Void

    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var sessionManager: SessionManager

    @State private var isMenuVisible = false
    @State private var isAddPlaylistsSheetVisible = false
    @State private var songAlbum: Album?
    @State private var songArtist: Artist?
    @State private var resolvedSong: Song?
    @State private var isAlbumTrackLongPressing = false

    private var artworkColor: Color {
        if let cgColor = track.artwork?.backgroundColor {
            return Color(cgColor)
        } else {
            return Color.landingPurple
        }
    }

    private var primaryColor: Color {
        if let cgColor = track.artwork?.primaryTextColor {
            return Color(cgColor)
        } else {
            return .buttonLabelColor
        }
    }

    var body: some View {
        if showArtwork {
            MusicItemBlock(
                artwork: track.artwork,
                title: track.title,
                artistName: track.artistName,
                playCount: track.playCount,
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
                        artwork: track.artwork,
                        title: track.title,
                        subtitle: track.artistName,
                        color: .resonatePurple,
                        menuItems: getMenuForSong(
                            track,
                            showMessage: { msg in await showMessage(msg) },
                            showError: { msg in await showError(msg) },
                            toggleAddPlaylists: { Task { await resolveAndShowPlaylistSheet() } },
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
                        song: resolvedSong,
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
        } else {
            Button(action: onTap) {
                HStack(spacing: 14) {
                    // Rank badge
                    ZStack {
                        Capsule()
                            .fill(Color.resonateWhite)
                            .stroke(adjustedArtworkColor.opacity(0.5), lineWidth: 1)

                        if let trackNumber = track.trackNumber {
                            Text("\(trackNumber.description)")
                                .font(.montserrat(size: 16, weight: .bold))
                                .tracking(16 * -0.025)
                                .foregroundColor(adjustedArtworkColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                        }
                    }
                    .frame(minWidth: 32)
                    .fixedSize()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.montserrat(size: 16, weight: .bold))
                                .tracking(16 * -0.025)
                                .foregroundColor(adjustedArtworkColor)
                                .multilineTextAlignment(.leading)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Text(track.artistName)
                                .font(.montserrat(size: 13, weight: .medium))
                                .tracking(13 * -0.025)
                                .foregroundColor(adjustedArtworkColor.opacity(0.8))
                                .multilineTextAlignment(.leading)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 8)

                        Spacer()

                        if let playCount = track.playCount {
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(playCount.formatted())
                                    .font(.montserrat(size: 16, weight: .bold))
                                    .tracking(16 * -0.025)
                                    .foregroundColor(adjustedArtworkColor)
                                    .lineLimit(1)

                                Text("play" + (playCount == 1 ? "" : "s"))
                                    .font(.montserrat(size: 12, weight: .semibold))
                                    .tracking(12 * -0.025)
                                    .foregroundColor(adjustedArtworkColor.opacity(0.8))
                                    .lineLimit(1)
                            }
                        }

                        Button(action: { isMenuVisible = true }) {
                            Image(systemName: "ellipsis")
                                .fontWeight(.bold)
                                .font(.montserrat(size: 22))
                                .foregroundColor(adjustedArtworkColor)
                                .rotationEffect(.degrees(90))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .padding(.leading, -10)
                        .padding(.trailing, -8)
                    }
                }
            }
            .buttonStyle(.plain)
            .scaleEffect(isAlbumTrackLongPressing ? 0.96 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isAlbumTrackLongPressing)
            .onLongPressGesture(
                minimumDuration: 0.5,
                maximumDistance: 50,
                pressing: { pressing in
                    withAnimation(.easeInOut(duration: 0.2)) { isAlbumTrackLongPressing = pressing }
                },
                perform: {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    isMenuVisible = true
                }
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .navigationDestination(item: $songAlbum) { album in AlbumView(album: album) }
            .navigationDestination(item: $songArtist) { artist in ArtistView(artist: artist) }
            .sheet(isPresented: $isMenuVisible) {
                NavigationStack {
                    CustomMenu(
                        artwork: track.artwork,
                        title: track.title,
                        subtitle: track.artistName,
                        color: adjustedArtworkColor,
                        menuItems: getMenuForSong(
                            track,
                            showMessage: { msg in await showMessage(msg) },
                            showError: { msg in await showError(msg) },
                            toggleAddPlaylists: { Task { await resolveAndShowPlaylistSheet() } },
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
                        song: resolvedSong,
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
    }

    func resolveAndShowPlaylistSheet() async {
        do {
            var request = MusicLibraryRequest<Song>()
            request.filter(matching: \.id, equalTo: track.id)
            let response = try await request.response()
            await MainActor.run {
                resolvedSong = response.items.first
                isMenuVisible = false
                isAddPlaylistsSheetVisible = true
            }
        } catch {
            await showError("Failed to load track")
        }
    }

    func goToAlbum() {
        Task {
            do {
                var request = MusicLibraryRequest<Song>()
                request.filter(matching: \.id, equalTo: track.id)
                let response = try await request.response()
                if let song = response.items.first {
                    let detailed = try await song.with([.albums])
                    if let album = detailed.albums?.first {
                        await MainActor.run {
                            isMenuVisible = false
                            songAlbum = album
                        }
                        return
                    }
                }
                await showError("Album not found")
            } catch {
                await showError("Failed to load album")
            }
        }
    }

    func goToArtist() {
        Task {
            do {
                var request = MusicLibraryRequest<Song>()
                request.filter(matching: \.id, equalTo: track.id)
                let response = try await request.response()
                if let song = response.items.first {
                    let detailed = try await song.with([.artists])
                    if let artist = detailed.artists?.first {
                        await MainActor.run {
                            isMenuVisible = false
                            songArtist = artist
                        }
                        return
                    }
                }
                await showError("Artist not found")
            } catch {
                await showError("Failed to load artist")
            }
        }
    }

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
