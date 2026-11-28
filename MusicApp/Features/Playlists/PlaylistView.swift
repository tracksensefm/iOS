//
//  PlaylistView.swift
//  Resonate
//
//  Created by Russal Arya on 9/10/2025.
//

import SwiftUI
import MusicKit

struct PlaylistView: View {
    let playlist: Playlist

    @State private var tracks: MusicItemCollection<Track>
    @State private var selectedTrack: Track?
    @State private var currentSection = 0

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var overlayManager: OverlayManager

    @State private var isAddPlaylistsSheetVisible: Bool = false
    @State private var isMenuVisible: Bool = false
    @State private var isHeaderVisible: Bool = false

    @State private var cachedTextColor: Color = .resonatePurple

    var playCount: Int { getTotalPlayCount(tracks) }
    var timePlayed: Double { getTotalTimePlayed(tracks) }

    init(playlist: Playlist) {
        self.playlist = playlist
        _tracks = State(initialValue: playlist.tracks ?? MusicItemCollection([]))
    }

    private var artworkColor: Color {
        if let cgColor = playlist.artwork?.backgroundColor {
            return Color(cgColor)
        } else {
            return Color.landingPurple
        }
    }

    private func computeTextColor() -> Color {
        if let textCG = playlist.artwork?.primaryTextColor,
           let bgCG = playlist.artwork?.backgroundColor {
            let textColor = UIColor(cgColor: textCG)
            let bgColor = UIColor(cgColor: bgCG)
            return idealColor(textColor: textColor, backgroundColor: bgColor)
        }
        return .resonatePurple
    }

    private let artworkSize: CGFloat = UIScreen.main.bounds.width
    private let initialScrollOffset: CGFloat = 220

    // MARK: - Header
    private var playlistHeader: some View {
        HStack(spacing: 10) {
            headerButton("chevron.left") { dismiss() }

            if isHeaderVisible {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(playlist.name)
                            .font(.montserrat(size: 14, weight: .bold))
                            .tracking(14 * -0.025)
                            .lineLimit(1)
                        if let curator = playlist.curatorName {
                            Text(curator)
                                .font(.montserrat(size: 12, weight: .medium))
                                .tracking(12 * -0.025)
                                .lineLimit(1)
                                .opacity(0.7)
                        } else {
                            Text("Created by you")
                                .font(.montserrat(size: 12, weight: .medium))
                                .tracking(12 * -0.025)
                                .lineLimit(1)
                                .opacity(0.7)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .foregroundStyle(cachedTextColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .glassEffect(.regular)
                .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
            } else {
                Spacer()
            }

            if isHeaderVisible {
                headerButton("play.fill", filled: true) { playPlaylist(playlist) }
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                headerButton("shuffle", filled: false) { shufflePlaylist(playlist) }
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                headerButton("ellipsis") { toggleMenuSheet() }
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.horizontal)
        .frame(height: 54)
        .padding(.top, 56)
    }

    private func headerButton(_ icon: String, filled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: icon == "chevron.left" ? 18 : icon == "ellipsis" ? 26 : 19, weight: .semibold))
                .foregroundStyle(filled ? Color.resonateWhite : cachedTextColor)
                .frame(width: 42, height: 42)
                .glassEffect(filled ? .regular.tint(cachedTextColor) : .regular)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Body
    var body: some View {
        ZStack(alignment: .top) {
            ArtworkView(
                artwork: playlist.artwork,
                width: artworkSize,
                height: artworkSize,
                cornerRadius: 0
            )

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear
                            .frame(height: artworkSize - initialScrollOffset)
                            .id("artworkSpacer")
                        Color.clear
                            .frame(height: initialScrollOffset)
                            .id("initialPosition")

                        // MARK: - Content
                        VStack(spacing: 20) {
                            DetailsContentView(
                                musicItem: playlist,
                                artwork: playlist.artwork,
                                title: playlist.name,
                                artistName: playlist.curatorName ?? "",
                                albumTitle: nil,
                                playMusicItem: { playPlaylist(playlist) },
                                shuffleMusicItem: { shufflePlaylist(playlist) },
                                duration: nil,
                                color: cachedTextColor,
                                toggleMenu: toggleMenuSheet
                            )

                            VStack {
                                HStack {
                                    CustomPicker(
                                        color: cachedTextColor,
                                        currentSection: currentSection,
                                        setCurrentSection: setCurrentSection,
                                        options: [
                                            "Tracks",
                                            "Stats",
                                            "Insights"
                                        ]
                                    )
                                }
                                .padding(.top, 2)
                                .padding(.bottom, 12)

                                if currentSection == 0 {
                                    PlaylistTracksView(
                                        tracks: tracks,
                                        adjustedArtworkColor: cachedTextColor,
                                        setSelectedTrack: setSelectedTrack
                                    )
                                    .padding(.horizontal)
                                } else if currentSection == 1 {
                                    VStack(alignment: .leading, spacing: 12) {
                                        SectionHeader(
                                            title: "Stats",
                                            subtitle: "See your playlist stats in a glance"
                                        )

                                        PlaylistStatsView(
                                            playlist: playlist,
                                            playCount: playCount,
                                            timePlayed: timePlayed
                                        )
                                        .padding(.horizontal)
                                    }
                                    .foregroundColor(cachedTextColor)
                                } else if currentSection == 2 {
                                    VStack(alignment: .leading, spacing: 20) {
                                        TrackChartView(tracks: tracks)
                                    }
                                    .foregroundColor(cachedTextColor)
                                    .padding(.horizontal)
                                }

                                ViewSpacer()
                            }
                            .padding(.horizontal, 0)
                        }
                        .foregroundColor(cachedTextColor)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height)
                        .background(Color.resonateWhite)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 20))
                    }
                }
                .onScrollGeometryChange(for: Bool.self) { geo in
                    geo.contentOffset.y > artworkSize + 120
                } action: { _, visible in
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isHeaderVisible = visible
                    }
                }
                .onAppear {
                    proxy.scrollTo("initialPosition", anchor: .top)
                }
            }
        }
        .overlay(alignment: .top) {
            playlistHeader
        }
        .ignoresSafeArea(edges: .vertical)
        .background(Color.resonateWhite)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
        .navigationDestination(item: $selectedTrack) { track in
            SongView(track: track)
        }
        .onAppear {
            cachedTextColor = computeTextColor()
            Task {
                if playlist.tracks == nil {
                    do {
                        let fullPlaylist = try await playlist.with([.tracks])
                        tracks = fullPlaylist.tracks ?? MusicItemCollection([])
                    } catch {
                        overlayManager.showError("Failed to load tracks")
                    }
                }
            }
        }
        .onChange(of: colorScheme) { _, _ in
            cachedTextColor = computeTextColor()
        }
        .sheet(isPresented: $isMenuVisible) {
            NavigationStack {
                CustomMenu(
                    artwork: playlist.artwork,
                    title: playlist.name,
                    subtitle: playlist.curatorName,
                    color: cachedTextColor,
                    menuItems: getMenuForPlaylist(
                        playlist,
                        showMessage: { msg in await showMessage(msg) },
                        showError: { msg in await showError(msg) },
                        toggleAddPlaylists: toggleAddPlaylistsSheet,
                        toggleMenu: toggleMenuSheet
                    )
                )
            }
            .background(Color.resonateWhite)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(16)
        }
    }

    func toggleMenuSheet() {
        isMenuVisible.toggle()
    }

    func toggleAddPlaylistsSheet() {
        isAddPlaylistsSheetVisible.toggle()
    }

    func setCurrentSection(_ index: Int) {
        currentSection = index
    }

    func setSelectedTrack(_ track: Track) {
        selectedTrack = track
    }

    func playPlaylist(_ playlist: Playlist) {
        Task {
            await playItem(
                playlist,
                clearExistingItems: true
            ) { error in
                Task { await showError("Playback failed: \(error.localizedDescription)") }
            }
        }
    }

    func shufflePlaylist(_ playlist: Playlist) {
        Task {
            ApplicationMusicPlayer.shared.state.shuffleMode = MusicPlayer.ShuffleMode.songs
            await playItem(
                playlist,
                clearExistingItems: true
            ) { error in
                Task { await showError("Playback failed: \(error.localizedDescription)") }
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

func addPlaylistToPlayNext(
    _ playlist: Playlist,
    showMessage: @escaping (String) async -> Void,
    showError: @escaping (String) async -> Void
) {
    Task {
        await playItem(playlist, playImmediately: false) { error in
            Task { await showError("Playback failed: \(error.localizedDescription)") }
        }

        await showMessage("Playing next: " + playlist.name)
    }
}

func addPlaylistToQueue(
    _ playlist: Playlist,
    showMessage: @escaping (String) async -> Void,
    showError: @escaping (String) async -> Void
) {
    Task {
        await playItem(playlist, playImmediately: false, addToEndOfQueue: true) { error in
            Task { await showError("Playback failed: \(error.localizedDescription)") }
        }

        await showMessage("Added to queue: " + playlist.name)
    }
}
