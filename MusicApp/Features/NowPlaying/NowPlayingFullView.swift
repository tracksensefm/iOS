//
//  NowPlayingFullView.swift
//  Resonate
//
//  Created by Russal Arya on 22/9/2025.
//

import SwiftUI
import MusicKit
import MediaPlayer
import AVFoundation
import UIKit
import CoreImage

extension UIColor {
    var isDarkColor: Bool {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        
        // Slightly higher threshold gives better contrast for “near dark” colors
        return luminance < 0.6
    }
}

extension Color {
    /// Adjusts perceived brightness by adding a delta to the brightness component in HSB space.
    /// Positive values lighten, negative values darken. Range typically [-1, 1].
    func adjusted(brightness delta: CGFloat) -> Color {
        // Attempt to convert to UIColor to manipulate components
        #if canImport(UIKit)
        // Resolve to a UIColor in the current trait environment as best-effort
        let uiColor = UIColor(self)
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if uiColor.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
            let newB = max(0.0, min(1.0, b + delta))
            return Color(hue: Double(h), saturation: Double(s), brightness: Double(newB), opacity: Double(a))
        } else {
            // Fallback: linearly blend toward white/black depending on sign
            if delta >= 0 {
                return self.opacity(1).blend(with: .white, amount: min(1, delta))
            } else {
                return self.opacity(1).blend(with: .black, amount: min(1, -delta))
            }
        }
        #else
        return self
        #endif
    }

    /// Simple blend helper for fallback path.
    private func blend(with other: Color, amount: CGFloat) -> Color {
        // Convert both to UIColor and interpolate in RGBA space
        #if canImport(UIKit)
        let c1 = UIColor(self)
        let c2 = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        c1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        c2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = max(0.0, min(1.0, amount))
        let r = r1 + (r2 - r1) * t
        let g = g1 + (g2 - g1) * t
        let b = b1 + (b2 - b1) * t
        let a = a1 + (a2 - a1) * t
        return Color(UIColor(red: r, green: g, blue: b, alpha: a))
        #else
        return self
        #endif
    }
}

@MainActor
func updateNowPlayingInfoFromSystemPlayer() async {
    let player = ApplicationMusicPlayer.shared

    guard let entry = player.queue.currentEntry else {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        return
    }

    if case let .song(song) = entry.item {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artistName,
            MPMediaItemPropertyAlbumTitle: song.albumTitle ?? "",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player.playbackTime,
            MPNowPlayingInfoPropertyPlaybackRate:
                player.state.playbackStatus == .playing ? 1.0 : 0.0
        ]

        if let artwork = song.artwork,
           let url = artwork.url(width: 600, height: 600) {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    let mpArtwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                    info[MPMediaItemPropertyArtwork] = mpArtwork
                }
            } catch {
                // If artwork download fails, proceed without artwork
                // print("Failed to load artwork image: \(error)")
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

struct NowPlayingFullView: View {
    @Binding var isPlayerExpanded: Bool
    let goToAlbum: () -> Void
    let goToArtist: () -> Void
    
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var sessionManager: SessionManager
    
    @State private var lastErrorMessage: String? = nil
    
    @ObservedObject private var queueSync = QueueSyncManager.shared

    @State private var currentSong: Song?
    @State private var cloudSongData: SongFromCloud?
    
    @State private var refreshTask: Task<Void, Never>? = nil
    
    @State private var isInitialLoad: Bool = true
    @State private var isPlaying: Bool = false

    // Added views handler
    @State private var isStatsVisible: Bool = false
    @State private var isPlaylistsSheetVisible: Bool = false
    @State private var isSessionVisible: Bool = false
    @State private var isLyricsVisible: Bool = false
    @State private var isMenuVisible: Bool = false
    @State private var isQueueVisible: Bool = false
    @State private var isDevicesVisible: Bool = false
    @State private var isPlayerMinimised: Bool = false

    @State private var isSongInLibrary: Bool = false

    @State private var playbackTime: TimeInterval = ApplicationMusicPlayer.shared.playbackTime

    // Tracks output source
    @State private var currentOutputName: String = "iPhone"
    @State private var currentOutputIcon: String = "speaker.wave.2.fill"
    
    // Drag state
    @State private var dragOffset: CGFloat = 0

    private let playerQueue = ApplicationMusicPlayer.shared.queue
    private let playerState = ApplicationMusicPlayer.shared.state
    
    func togglePlayerMinimise() {
        isPlayerMinimised.toggle()
    }

    func toggleStatsVisible() {
        isStatsVisible.toggle()
    }
    
    func togglePlaylistsSheetVisible() {
        isPlaylistsSheetVisible.toggle()
    }
    
    func toggleSession() {
        isSessionVisible.toggle()
    }
    
    func toggleLyrics() {
        isLyricsVisible.toggle()
    }

    func toggleQueue() {
        isQueueVisible.toggle()
    }

    func toggleDevices() {
        isDevicesVisible.toggle()
    }
    
    func closePlayer() {
        isPlayerExpanded.toggle()
    }

    private var artworkColor: Color {
        if let cgColor = currentSong?.artwork?.backgroundColor {
            return Color(cgColor)
        } else {
            return Color.landingPurple
        }
    }

    private var primaryColor: Color {
        guard
            let textCG = currentSong?.artwork?.primaryTextColor
        else {
            return .white
        }

        let appleText = UIColor(cgColor: textCG)
        
        return Color(appleText)
    }
    
    private var betterTextColor: Color {
        // depend on colorScheme to force recalculation on toggle
        _ = colorScheme
        
        // Safely unwrap MusicKit-provided CGColors and construct UIColors correctly.
        // Fallback to .resonatePurple if anything is missing.
        guard
            let textCG = currentSong?.artwork?.primaryTextColor,
            let bgCG = currentSong?.artwork?.backgroundColor
        else {
            return .resonatePurple
        }

        let textColor = UIColor(cgColor: textCG)
        let bgColor = UIColor(cgColor: bgCG)
        return idealColor(textColor: textColor, backgroundColor: bgColor)
    }
    
    private var secondaryColor: Color { artworkColor.adjusted(brightness: -0.2) } // Slightly deeper
    private var highlightColor: Color { artworkColor.adjusted(brightness: 0.2) }  // Slightly lighter
    
    let factor = 1.28
    var body: some View {
        ZStack {
            // Background derived from artwork
            artworkColor
                .ignoresSafeArea()
            
            // 1. Full bleed artwork at the back
            if let artwork = currentSong?.artwork {
                GeometryReader { proxy in
                    let w = proxy.size.width
                    ArtworkImage(artwork, width: w * factor, height: w * factor)
                        .scaledToFill()
                        .frame(width: w,
                               height: w * factor)
                        .clipped()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .overlay(
                            LinearGradient(
                                stops: [
                                    .init(color: artworkColor, location: 0.00), // 0%   — fully opaque
                                    .init(color: .clear, location: 0.06), // 25%  – transparent
                                    .init(color: .clear, location: 0.49), // 75%  – transparent
                                    .init(color: artworkColor, location: 0.56)  // 100% — fully opaque
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .ignoresSafeArea()
                }
            }
            
//            Color.resonateWhite
//                .ignoresSafeArea()
            
//            LinearGradient(
//                colors: [
//                    artworkColor.opacity(0.35),
//                    artworkColor.opacity(0.65),
//                    artworkColor.opacity(0.85),
//                    artworkColor.opacity(0.95)
//                ],
//                startPoint: .top,
//                endPoint: .bottom
//            )
//            .ignoresSafeArea()

//            // Best gradient
//            MeshGradient(
//                width: 3,
//                height: 3,
//                points: [
//                    [0, 0], [0.5, 0], [1, 0],
//                    [0, 0.5], [0.5, 0.5], [1, 0.5],
//                    [0, 1], [0.5, 1], [1, 1]
//                ],
//                colors: [
//                    artworkColor, highlightColor, artworkColor,
//                    secondaryColor, artworkColor, highlightColor,
//                    artworkColor, secondaryColor, artworkColor
//                ]
//            )
//            .ignoresSafeArea()
            
            
            if let song = currentSong {
                VStack (spacing: 8) {
                    Spacer() // push controls to bottom half
                    
                    MediaPlayerView(
                        song: song,
                        isPlaying: isPlaying,
                        isPlayerMinimised: isPlayerMinimised,
                        isSongInLibrary: isSongInLibrary,
                        playbackTime: playbackTime,
                        togglePlayPause: togglePlayPause,
                        artworkColor: artworkColor,
                        primaryColor: primaryColor,
                        toggleMenu: toggleMenuSheet
                    )
                    .padding(.bottom)

                    BottomBar(
                        isStatsVisible: isStatsVisible,
                        isSessionActive: sessionManager.isSessionActive,
                        artworkColor: primaryColor,
                        primaryColor: primaryColor,
                        currentOutputIcon: currentOutputIcon,
                        currentOutputName: currentOutputName,
                        toggleStatsVisible: toggleStatsVisible,
                        togglePlaylistsSheetVisible: togglePlaylistsSheetVisible,
                        toggleSession: toggleSession,
                        toggleLyrics: toggleLyrics,
                        toggleQueue: toggleQueue,
                        toggleDevices: toggleDevices
                    )
                    .ignoresSafeArea(edges: .bottom)
                    .padding(.horizontal, 12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity) // makes it full width
                .padding(.top, 36)
                .padding(.bottom, 48)
                .padding(.horizontal, 12)
            } else {
                if isInitialLoad || queueSync.isLoadingFromCloud {
                    ProgressView()
                        .tint(.white)
                    if queueSync.isLoadingFromCloud {
                        Text("Loading from cloud...")
                            .font(.montserrat(size: 14))
                            .foregroundStyle(Color.white.opacity(0.7))
                            .padding(.top, 8)
                    }
                } else {
                    Text("Nothing playing")
                        .foregroundStyle(Color.white)
                }
            }

            VStack {
                Spacer().frame(height: 32)
                MessageOverlays(
                    overlayMessage: overlayManager.overlayMessage,
                    errorMessage: overlayManager.errorMessage
                )
            }
        }
        .onAppear {
            // Synchronously pre-populate from the system player so there's no spinner
            // if a song is already playing when the view opens.
            if case .song(let song) = ApplicationMusicPlayer.shared.queue.currentEntry?.item {
                currentSong = song
                isInitialLoad = false
            } else if let shadowSong = QueueShadow.shared.currentSong {
                // Queue restored from cloud but play() not yet called — use shadow.
                currentSong = shadowSong
                playbackTime = QueueSyncManager.shared.restoredPlaybackTime
                isInitialLoad = false
            }
            isPlaying = ApplicationMusicPlayer.shared.state.playbackStatus == .playing

            Task { @MainActor in
                await fetchCurrentlyPlayingWithLibraryData()
                isInitialLoad = false
                await getSongFromRealtimeDatabase()
                await updateNowPlayingInfoFromSystemPlayer()
            }

            refreshTask?.cancel()
            refreshTask = Task {
                while !Task.isCancelled {
                    let isShadowOnly = ApplicationMusicPlayer.shared.queue.currentEntry == nil
                        && QueueShadow.shared.currentSong != nil
                    playbackTime = isShadowOnly
                        ? QueueSyncManager.shared.restoredPlaybackTime
                        : ApplicationMusicPlayer.shared.playbackTime
                    isPlaying = ApplicationMusicPlayer.shared.state.playbackStatus == .playing
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            updateCurrentRoute()
            NotificationCenter.default.addObserver(
                forName: AVAudioSession.routeChangeNotification,
                object: nil,
                queue: .main
            ) { _ in
                updateCurrentRoute()
            }
        }
        .onDisappear {
            refreshTask?.cancel()
            refreshTask = nil
        }
        .onReceive(playerQueue.objectWillChange) { _ in
            Task { @MainActor in
                await fetchCurrentlyPlayingWithLibraryData()
                isInitialLoad = false
                await getSongFromRealtimeDatabase()
                await updateNowPlayingInfoFromSystemPlayer()
            }
        }
        .onReceive(playerState.objectWillChange) { _ in
            isPlaying = ApplicationMusicPlayer.shared.state.playbackStatus == .playing
        }
        .sheet(isPresented: $isPlaylistsSheetVisible) {
            NavigationStack {
                AddToPlaylist(
                    song: currentSong,
                    togglePlaylistsSheetVisible: togglePlaylistsSheetVisible,
                    color: .resonatePurple,
                    bgColor: .resonateWhite
                )
            }
                .presentationDetents([.medium, .large]) // allows swipe-up expansion
                .presentationCornerRadius(16)
                .presentationDragIndicator(.visible)
                .presentationContentInteraction(.automatic)
                .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isStatsVisible) {
            NavigationStack {
                PlayerStatsView(
                    song: currentSong,
                    cloudData: cloudSongData,
                    setOverlayMessage: overlayManager.showOverlay,
                    setErrorMessage: overlayManager.showError,
                    color: betterTextColor,
                    bgColor: .resonateWhite
                )
            }
            .presentationDetents([.medium, .large]) // allows swipe-up expansion
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.automatic)
            .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isSessionVisible) {
            NavigationStack {
                ActiveSessionView(
                    color: betterTextColor,
                    bgColor: .resonateWhite
                )
            }
            .environmentObject(sessionManager)
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.automatic)
            .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isLyricsVisible) {
            NavigationStack {
                LyricsView(
                    song: currentSong,
                    color: betterTextColor,
                    bgColor: .resonateWhite
                )
            }
            .presentationDetents([.medium, .large]) // allows swipe-up expansion
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.automatic)
            .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isQueueVisible) {
            NavigationStack {
                NewQueueView(
                    color: .resonatePurple,
                    bgColor: .resonateWhite
                )
            }
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.automatic)
            .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isDevicesVisible) {
            NavigationStack {
                DevicesView(
                    color: betterTextColor,
                    bgColor: .resonateWhite
                )
            }
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(16)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.automatic)
            .presentationCompactAdaptation(.sheet)
        }
        .sheet(isPresented: $isMenuVisible) {
            NavigationStack {
                if let song = currentSong {
                    CustomMenu (
                        artwork: song.artwork,
                        title: song.title,
                        subtitle: song.artistName,
                        color: artworkColor,
                        menuItems: getMenuForSong(
                            song,
                            showMessage: { msg in await showMessage(msg) },
                            showError: { msg in await showError(msg) },
                            toggleAddPlaylists: togglePlaylistsSheetVisible,
                            goToAlbum: {
                                goToAlbum()
                                toggleMenuSheet()
                            },
                            goToArtist: {
                                goToArtist()
                                toggleMenuSheet()
                            },
                            toggleMenu: toggleMenuSheet,
                            sessionManager: sessionManager
                        )
                    )
                }
            }
                .background(Color.resonateWhite)
                .presentationDetents([.medium, .large]) // allows swipe-up expansion
                .presentationCornerRadius(16)
                .presentationDragIndicator(.visible)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cornerRadius(40)
        .ignoresSafeArea()
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isStatsVisible)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: dragOffset)
        .offset(y: dragOffset)
        .gesture(
            DragGesture()
                .onChanged { value in
                    if value.translation.height > 0 {
                        dragOffset = value.translation.height
                    }
                }
                .onEnded { value in
                // threshold to dismiss
                if value.translation.height > 150 {
                    withAnimation(.spring()) {
                        isPlayerExpanded = false
                    }
                } else {
                    withAnimation(.spring()) {
                        dragOffset = 0
                    }
                }
            }
        )
    }
    
    private func toggleMenuSheet() {
        isMenuVisible.toggle()
    }
    
    private func togglePlayPause() {
        let queueSync = QueueSyncManager.shared
        if queueSync.isYielded {
            queueSync.controlPlayOrPause(isCurrentlyPlaying: isPlaying)
            isPlaying.toggle()
            return
        }
        Task { @MainActor in
            let player = ApplicationMusicPlayer.shared
            do {
                if isPlaying {
                    isPlaying = false
                    player.pause()
                } else {
                    let wasInShadowMode = player.queue.currentEntry == nil
                        && QueueShadow.shared.currentSong != nil
                    isPlaying = true
                    try await player.play()
                    if wasInShadowMode {
                        player.playbackTime = queueSync.restoredPlaybackTime
                    }
                }
            } catch {
                print("Failed to toggle playback: \(error)")
                isPlaying = player.state.playbackStatus == .playing
            }
        }
    }

    func updateCurrentRoute() {
        let session = AVAudioSession.sharedInstance()
        guard let output = session.currentRoute.outputs.first else {
            currentOutputName = "Unknown"
            currentOutputIcon = "speaker.wave.2.fill"
            return
        }

        let portType = output.portType
        currentOutputName = output.portName

        switch portType {
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            // Usually AirPods, Beats, or Bluetooth speakers
            currentOutputIcon = "airpodspro" // system SF Symbol available iOS 17+
        case .headphones, .headsetMic:
            currentOutputIcon = "headphones"
        case .builtInSpeaker:
            currentOutputIcon = "speaker.wave.2.fill"
        case .airPlay:
            currentOutputIcon = "airplayaudio"
        default:
            currentOutputIcon = "speaker.wave.2.fill"
        }
    }
    
    @MainActor
    func fetchCurrentlyPlayingWithLibraryData() async {
        let player = ApplicationMusicPlayer.shared
        
        // Keep `isPlaying` in sync every refresh
        isPlaying = player.state.playbackStatus == .playing

        guard let entry = player.queue.currentEntry else {
            if let shadowSong = QueueShadow.shared.currentSong {
                // Queue restored from cloud but play() not yet called — use shadow.
                if currentSong?.id != shadowSong.id {
                currentSong = shadowSong
                playbackTime = QueueSyncManager.shared.restoredPlaybackTime
            }
            } else if currentSong != nil {
                currentSong = nil
            }
            return
        }

        switch entry.item {
        case .song(let song):
            var updatedSong = song

            // Fetch library data for stats, but only overwrite fields that exist
            do {
                var request = MusicLibraryRequest<Song>()
                request.filter(matching: \.id, equalTo: song.id)
                let response = try await request.response()
                isSongInLibrary = !response.items.isEmpty
                if let fullSong = response.items.first {
                    // Only overwrite currentSong if fullSong has extra data
                    updatedSong = fullSong
                }
            } catch {
                // silently ignore
            }

            // Only assign to @State if the ID actually changed
            if currentSong?.id != updatedSong.id {
                currentSong = updatedSong
            }

        default:
            if currentSong != nil { currentSong = nil }
        }
    }
    
    /// Gets the song from the Firebase Realtime Database
    func getSongFromRealtimeDatabase() async {
        guard let userID = authManager.userID else {
            Task {
                await showError("Not logged in")
            }
            return
        }
        
        if let song = currentSong {
            cloudSongData = await getItemFromDatabase(
                id: song.id,
                userID: userID,
                type: "songs",
                showError: { msg in await showError(msg) }
            )
        }
    }
    
    // MARK: - Show Overlays
    func showMessage(_ message: String) async {
        await displayMessage(message) { msg in
            overlayManager.showOverlay(msg)
        }
    }

    func showError(_ message: String) async {
        // Only show if it's a different error from last time
        guard message != lastErrorMessage else { return }
        lastErrorMessage = message
        await displayMessage(message) { msg in
            overlayManager.showError(msg)
        }
        // Clear after a delay so same error can show again later if needed
        try? await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
        lastErrorMessage = nil
    }
}

/// Queues a MusicKit item (Album, Song, Playlist, etc.) to play immediately, without clearing existing items.
/// - Parameters:
///   - item: The MusicKit item to queue.
///   - playImmediately: Whether to start playing the new item right away (default: true).
///   - clearExistingItems: Whether to clear existing queue items (default: false).
///   - addToEndOfQueue: Whether to add to the end of the queue (default: false).
///   - errorHandler: Optional closure to handle playback errors.
@MainActor
func playItem<Item: PlayableMusicItem>(
    _ item: Item,
    playImmediately: Bool = true,
    clearExistingItems: Bool = false,
    addToEndOfQueue: Bool = false,
    errorHandler: ((Error) -> Void)? = nil
) async {
    let player = ApplicationMusicPlayer.shared

    do {
        // Check for empty queue
        if clearExistingItems || player.queue.currentEntry?.item == nil {
            // Replace the entire queue with this item
            let newQueue = ApplicationMusicPlayer.Queue(for: [item])
            player.queue = newQueue
            
            if playImmediately {
                try await player.play()
            }
        } else {
            // Insert the item after the current entry without clearing the queue
            try await player.queue.insert([item], position: addToEndOfQueue ? .tail : .afterCurrentEntry)
            
            if playImmediately {
                try await player.skipToNextEntry()
                try await player.play()
            }
        }
    } catch {
        errorHandler?(error)
    }
}

