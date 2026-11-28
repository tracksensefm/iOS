//
//  AppRootView.swift
//  TrackSense
//
//  Created by Russal Arya on 17/9/2025.
//

import SwiftUI
import MusicKit
internal import Combine

enum AppState: Equatable {
    case loading
    case unauthenticated
    case authenticated(userToken: String)
}

struct OverlayView: View {
    let icon: String
    let color: Color
    var message: String
    
    var body: some View {
        Spacer().frame(height: 16)
        HStack {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(message)
                .font(.montserrat(size: 16, weight: .semibold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.resonateWhite)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
    }
}

struct MessageOverlays: View {
    var overlayMessage: String?
    var errorMessage: String?
    
    var body: some View {
        VStack(spacing: 16) {
            if let message = overlayMessage {
                OverlayView(
                    icon: "checkmark.circle.fill",
                    color: .resonatePurple,
                    message: message
                )
            }
            
            if let error = errorMessage {
                OverlayView(
                    icon: "exclamationmark.triangle.fill",
                    color: .red,
                    message: error
                )
            }
            
            Spacer()
        }
        .transition(.move(edge: .top).combined(with: .opacity))
        .animation(.easeInOut, value: overlayMessage)
        .animation(.easeInOut, value: errorMessage)
    }
}

// MARK: - App Root
struct AppRootView: View {
    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var authManager: AuthManager

    @State private var currentSong: Song?
    @State private var refreshTask: Task<Void, Never>? = nil

    @State private var playingSongAlbum: Album?
    @State private var playingSongArtist: Artist?

    @State private var appState: AppState = .loading
    @State private var isPlayerExpanded = false
    @State private var selectedTab = "library"

    @State private var loadingMessage: String = ""
    @State private var loadingProgress: Double = 0

    @StateObject private var songLibraryManager = SongLibraryManager()
    @StateObject private var sessionManager = SessionManager()
    @StateObject private var homeViewModel = HomeViewModel()
    @StateObject private var albumsViewModel = AlbumsViewModel()
    @StateObject private var artistsViewModel = ArtistsViewModel()
    @StateObject private var playlistsViewModel = PlaylistsViewModel()
    @StateObject private var statsViewModel = StatsViewModel()

    func expandPlayer() -> Void {
        isPlayerExpanded = true
    }

    var body: some View {
        ZStack {
            contentLayer
            MessageOverlays(
                overlayMessage: overlayManager.overlayMessage,
                errorMessage: overlayManager.errorMessage
            )
            .zIndex(100)
        }
        .task {
            await bootstrapApp()
        }
    }

    private var contentLayer: some View {
        VStack {
            switch appState {

            case .loading:
                LoadingView(message: loadingMessage, progress: loadingProgress)

            case .unauthenticated:
                AuthView { token in
                    UserDefaults.standard.set(token, forKey: "userToken")

                    Task {
                        await songLibraryManager.fetchSongsIfNeeded()

                        await MainActor.run {
                            appState = .authenticated(userToken: token)
                        }
                    }
                }

            case .authenticated(let token):
                mainAppView(token: token, homeViewModel: homeViewModel, albumsViewModel: albumsViewModel, artistsViewModel: artistsViewModel, playlistsViewModel: playlistsViewModel, statsViewModel: statsViewModel)
            }
        }
    }

    @ViewBuilder
    private func mainAppView(token: String, homeViewModel: HomeViewModel, albumsViewModel: AlbumsViewModel, artistsViewModel: ArtistsViewModel, playlistsViewModel: PlaylistsViewModel, statsViewModel: StatsViewModel) -> some View {
        TabView(selection: $selectedTab) {
            Tab("Library", systemImage: "music.note.square.stack.fill", value: "library") {
                NavigationStack {
                    LibraryView(userToken: token, homeViewModel: homeViewModel, albumsViewModel: albumsViewModel, artistsViewModel: artistsViewModel, playlistsViewModel: playlistsViewModel)
                        .navigationDestination(item: $playingSongAlbum) { album in
                            AlbumView(album: album)
                        }
                        .navigationDestination(item: $playingSongArtist) { artist in
                            ArtistView(artist: artist)
                        }
                }
            }
            Tab("Stats", systemImage: "chart.bar.xaxis", value: "stats") {
                NavigationStack {
                    StatsView(userToken: token, viewModel: statsViewModel)
                }
            }
            Tab("Search", systemImage: "magnifyingglass", value: "search") {
                NavigationStack {
                    SearchView(userToken: token)
                }
            }
        }
        .tint(.resonatePurple)
        .safeAreaInset(edge: .bottom) {
            NowPlayingView(isPlayerExpanded: isPlayerExpanded)
                .contentShape(Rectangle())
                .onTapGesture { expandPlayer() }
                .padding(.horizontal)
                .padding(.bottom, 60)
        }
        .environmentObject(songLibraryManager)
        .environmentObject(sessionManager)
        .fullScreenCover(isPresented: $isPlayerExpanded) {
            NowPlayingFullView(
                isPlayerExpanded: $isPlayerExpanded,
                goToAlbum: goToAlbum,
                goToArtist: goToArtist
            )
            .environmentObject(overlayManager)
            .environmentObject(sessionManager)
            .presentationBackground(.clear)
        }
        .onAppear {
            if !isPlayerExpanded { startRefreshTask() }
        }
        .onDisappear {
            refreshTask?.cancel()
            refreshTask = nil
        }
        .onChange(of: isPlayerExpanded) { _, expanded in
            if expanded {
                refreshTask?.cancel()
                refreshTask = nil
            } else {
                startRefreshTask()
            }
        }
    }

    func startRefreshTask() {
        refreshTask?.cancel()
        refreshTask = Task {
            while !Task.isCancelled {
                await fetchCurrentlyPlayingWithLibraryData()
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000) // 1s
                } catch {
                    break
                }
            }
        }
    }
    
    @MainActor
    func fetchCurrentlyPlayingWithLibraryData() async {
        let player = ApplicationMusicPlayer.shared

        guard let entry = player.queue.currentEntry else {
            if currentSong != nil { currentSong = nil } // only update if changed
            return
        }

        switch entry.item {
        case .song(let song):
            do {
                var request = MusicLibraryRequest<Song>()
                request.filter(matching: \.id, equalTo: song.id)
                let response = try await request.response()

                if let librarySong = response.items.first {
                    if currentSong?.id != librarySong.id {
                        currentSong = librarySong   // library song
                    }
                } else {
                    if currentSong?.id != song.id {
                        currentSong = song          // fallback
                    }
                }
            } catch {
                if currentSong?.id != song.id {
                    currentSong = song              // fallback
                }
            }

        default:
            if currentSong != nil { currentSong = nil }
        }
    }

    private func bootstrapApp() async {
        try? await Task.sleep(nanoseconds: 100_000_000)

        let status = MusicAuthorization.currentStatus

        guard status == .authorized,
              let token = UserDefaults.standard.string(forKey: "userToken") else {
            await MainActor.run { appState = .unauthenticated }
            return
        }

        await MainActor.run {
            withAnimation { loadingProgress = 0.4 }
            loadingMessage = "Loading your library..."
        }
        await songLibraryManager.fetchSongsIfNeeded()

        await MainActor.run {
            withAnimation { loadingProgress = 0.9 }
            loadingMessage = "Almost done..."
        }
        await homeViewModel.loadIfNeeded()

        await MainActor.run { appState = .authenticated(userToken: token) }

        // Stats and sync run in the background — don't block the home screen
        let autoSync = UserDefaults.standard.object(forKey: "autoSync") as? Bool ?? true
        statsViewModel.configure(overlayManager: overlayManager, authManager: authManager, songLibraryManager: songLibraryManager)
        Task {
            await statsViewModel.loadIfNeeded()
            if autoSync {
                _ = await statsViewModel.autoSyncIfNeeded(autoSync: true, inProductionMode: true)
            }
        }
    }
    
    func goToAlbum() {
        if let song = currentSong {
            Task {
                do {
                    let detailedSong = try await song.with([.albums])
                    if let album = detailedSong.albums?.first {
                        await MainActor.run {
                            selectedTab = "library"
                            playingSongAlbum = album
                        }
                    } else {
                        await showError("Album not found")
                    }
                } catch {
                    await showError("Failed to load album")
                }

                isPlayerExpanded.toggle()
            }
        }
    }

    func goToArtist() {
        if let song = currentSong {
            Task {
                do {
                    let detailedSong = try await song.with([.artists])
                    if let artist = detailedSong.artists?.first {
                        await MainActor.run {
                            selectedTab = "library"
                            playingSongArtist = artist
                        }
                    } else {
                        await showError("Artist not found")
                    }
                } catch {
                    await showError("Failed to load artist")
                }

                isPlayerExpanded.toggle()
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

