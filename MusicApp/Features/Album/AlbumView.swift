//
//  AlbumView.swift
//  TrackSense
//
//  Created by Russal Arya on 18/9/2025.
//

import SwiftUI
import MusicKit
import Charts

struct AlbumView: View {
    let album: Album

    @State private var tracks: MusicItemCollection<Track> = MusicItemCollection([])
    @State private var selectedTrack: Track? = nil
    @State private var currentSection: Int = 0

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var overlayManager: OverlayManager

    @State private var isAddPlaylistsSheetVisible: Bool = false
    @State private var isMenuVisible: Bool = false
    @State private var isHeaderVisible: Bool = false

    @State private var cloudAlbumData: AlbumFromCloud? = nil
    @State private var cachedTextColor: Color = .resonatePurple

    var playCount: Int { getTotalPlayCount(tracks) }
    var timePlayed: Double { getTotalTimePlayed(tracks) }

    private var artworkColor: Color {
        if let cgColor = album.artwork?.backgroundColor {
            return Color(cgColor)
        } else {
            return Color.landingPurple
        }
    }

    private func computeTextColor() -> Color {
        if let textCG = album.artwork?.primaryTextColor,
           let bgCG = album.artwork?.backgroundColor {
            let textColor = UIColor(cgColor: textCG)
            let bgColor = UIColor(cgColor: bgCG)
            return idealColor(textColor: textColor, backgroundColor: bgColor)
        }
        return .resonatePurple
    }

    private let artworkSize: CGFloat = UIScreen.main.bounds.width
    private let initialScrollOffset: CGFloat = 220

    // MARK: - Header
    private var albumHeader: some View {
        HStack(spacing: 10) {
            headerButton("chevron.left") { dismiss() }

            if isHeaderVisible {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(album.title)
                            .font(.montserrat(size: 14, weight: .bold))
                            .tracking(14 * -0.025)
                            .lineLimit(1)
                        Text(album.artistName)
                            .font(.montserrat(size: 12, weight: .medium))
                            .tracking(12 * -0.025)
                            .lineLimit(1)
                            .opacity(0.7)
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
                headerButton("play.fill", filled: true) { playAlbum() }
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                headerButton("shuffle", filled: false) { shuffleAlbum() }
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
                artwork: album.artwork,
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
                                musicItem: album,
                                artwork: album.artwork,
                                title: album.title,
                                artistName: album.artistName,
                                albumTitle: nil,
                                playMusicItem: { playAlbum() },
                                shuffleMusicItem: { shuffleAlbum() },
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
                                .padding(.bottom, 8)

                                if currentSection == 0 {
                                    AlbumTracksView(
                                        tracks: tracks,
                                        adjustedArtworkColor: cachedTextColor,
                                        setSelectedTrack: setSelectedTrack
                                    )
                                    .padding(.horizontal)
                                } else if currentSection == 1 {
                                    VStack(alignment: .leading, spacing: 12) {
                                        SectionHeader(
                                            title: "Stats",
                                            subtitle: "See your albums stats in a glance"
                                        )

                                        AlbumStatsView(
                                            album: album,
                                            playCount: playCount,
                                            timePlayed: timePlayed,
                                            color: cachedTextColor
                                        )
                                        .padding(.horizontal)
                                    }
                                } else if currentSection == 2 {
                                    VStack(alignment: .leading, spacing: 24) {
                                        VStack(alignment: .leading, spacing: 18) {
                                            ChartCard(
                                                title: "Plays over time",
                                                cloudData: cloudAlbumData,
                                                color: cachedTextColor
                                            )

                                            Text("This chart shows how your total plays have changed over time. Data updates when content is synced to the cloud.")
                                                .font(.montserrat(size: 13))
                                                .lineSpacing(4)
                                                .foregroundStyle(.secondary)
                                                .padding(.bottom, 10)
                                        }

                                        if let cloud = cloudAlbumData {
                                            TrendsCard(
                                                history: cloud.history,
                                                unitLabel: "plays",
                                                color: cachedTextColor
                                            )
                                            .padding(.horizontal)
                                        }

                                        TrackChartView(tracks: tracks)
                                            .padding(.horizontal)
                                    }
                                    .foregroundColor(cachedTextColor)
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
            albumHeader
        }
        .ignoresSafeArea(edges: .vertical)
        .background(Color.resonateWhite)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
        .onAppear {
            cachedTextColor = computeTextColor()
            Task {
                if album.tracks == nil {
                    do {
                        let fullAlbum = try await album.with([.tracks])
                        tracks = fullAlbum.tracks ?? MusicItemCollection([])
                    } catch {
                        overlayManager.showError("Failed to load tracks")
                    }
                }
            }
        }
        .onChange(of: colorScheme) { _, _ in
            cachedTextColor = computeTextColor()
        }
        .task {
            await getAlbumFromRealtimeDatabase()
        }
        .sheet(isPresented: $isMenuVisible) {
            NavigationStack {
                CustomMenu(
                    artwork: album.artwork,
                    title: album.title,
                    subtitle: album.artistName,
                    color: cachedTextColor,
                    menuItems: getMenuForAlbum(
                        album,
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

    func playAlbum() {
        Task {
            await playItem(
                album,
                clearExistingItems: true
            ) { error in
                Task { await showError("Playback failed: \(error.localizedDescription)") }
            }
        }
    }

    func shuffleAlbum() {
        Task {
            ApplicationMusicPlayer.shared.state.shuffleMode = MusicPlayer.ShuffleMode.songs
            await playItem(
                album,
                clearExistingItems: true
            ) { error in
                Task { await showError("Playback failed: \(error.localizedDescription)") }
            }
        }
    }

    func getAlbumFromRealtimeDatabase() async {
        guard let userID = authManager.userID else {
            Task { await showError("Not logged in") }
            return
        }

        cloudAlbumData = await getItemFromDatabase(
            id: album.id,
            userID: userID,
            type: "albums",
            showError: showError
        )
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


func getTotalPlayCount(_ tracks: MusicItemCollection<Track>) -> Int {
    return tracks.reduce(0) { $0 + ($1.playCount ?? 0) }
}

func getTotalTimePlayed(_ tracks: MusicItemCollection<Track>) -> Double {
    return tracks.reduce(0) { total, track in
        if let duration = track.duration {
            return total + Double(track.playCount ?? 0) * duration
        }
        return total
    }
}

func addAlbumToPlayNext(
    _ album: Album,
    showMessage: @escaping (String) async -> Void,
    showError: @escaping (String) async -> Void
) {
    Task {
        await playItem(album, playImmediately: false) { error in
            Task { await showError("Playback failed: \(error.localizedDescription)") }
        }

        await showMessage("Playing next: " + album.title)
    }
}

func addAlbumToQueue(
    _ album: Album,
    showMessage: @escaping (String) async -> Void,
    showError: @escaping (String) async -> Void
) {
    Task {
        await playItem(album, playImmediately: false, addToEndOfQueue: true) { error in
            Task { await showError("Playback failed: \(error.localizedDescription)") }
        }

        await showMessage("Added to queue: " + album.title)
    }
}
