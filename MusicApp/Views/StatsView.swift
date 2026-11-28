//
//  StatsView.swift
//  TrackSense
//
//  Created by Russal Arya on 20/9/2025.
//

import SwiftUI
import MusicKit
import FirebaseFirestore
import FirebaseDatabase

struct AlbumStat: Identifiable, Equatable {
    let id = UUID()
    let album: Album
    let totalPlayCount: Int
    let timePlayed: Int
    
    static func == (lhs: AlbumStat, rhs: AlbumStat) -> Bool {
        lhs.id == rhs.id
    }
}

struct ArtistStat: Identifiable, Equatable {
    let id = UUID()
    let artist: Artist
    let totalPlayCount: Int
    let timePlayed: Int
    
    static func == (lhs: ArtistStat, rhs: ArtistStat) -> Bool {
        lhs.id == rhs.id
    }
}

func sanitizeId(_ id: String) -> String {
    return id.replacingOccurrences(of: ".", with: "_")
}

func sanitizeDate(_ date: Date) -> String {
    return date.formatted(.iso8601.year().month().day())
}

/// Sets the Realtime Database path using the parameters
/// - Parameters:
///   - userID: the current User's user ID
///   - type: type of Music Item, can be song, album or artist
///   - id: ID of Music Item
/// - Returns: the path as a string
func setPath(userID: String, type: String, id: String) -> String {
    return "users/\(userID)/\(type)/\(id)"
}

/// Fetch library played hours from Realtime Database
func getStatFromCloud(
    userID: String,
    dataType: String,
    errorMessage: String,
    showError: @escaping (String) async -> Void
) async -> StatFromCloud? {
    let path = "users/\(userID)/\(dataType)"

    do {
        let snapshot = try await Database.database().reference()
            .child(path)
            .getData()

        guard snapshot.exists() else {
            await showError("Data not found in Cloud")
            return nil
        }
        
        guard let item = StatFromCloud(snapshot: snapshot) else {
            await showError("Invalid format")
            return nil
        }

        return item
    } catch {
        await showError(errorMessage)
        return nil
    }
}

func getSortingMenu(
    isShowingPlays: Bool,
    setShowingPlays: @escaping (Bool) -> Void
) -> [[MenuItem]] {
    return [
        [
            MenuItem(
                icon: isShowingPlays ? "checkmark" : nil,
                label: "Plays",
                action: {setShowingPlays(true)}
            ),
            MenuItem(
                icon: isShowingPlays ? nil : "checkmark",
                label: "Minutes",
                action: {setShowingPlays(false)}
            )
        ]
    ]
}

struct TopStatsToggleItem: View {
    let displayItem: AnyView
    let onSeeAll: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            displayItem
                .padding(.horizontal)

            Button(action: onSeeAll) {
                HStack(spacing: 4) {
                    Text("See all")
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(.resonatePurple)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
            }
            .buttonStyle(.plain)
        }
    }
}

struct StatsView: View {
    let userToken: String
    @ObservedObject var viewModel: StatsViewModel

    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var overlayManager: OverlayManager
    @EnvironmentObject var songLibraryManager: SongLibraryManager

    @State private var buttonTapped: String?
    @State private var isLibraryHoursGraphVisible = false
    @State private var isTotalPlaysSheetVisible = false
    @State private var isSettingsVisible = false
    @State private var isHeaderCollapsed = false

    @AppStorage("lastStatsSync") var lastStatsSync: Date?
    @AppStorage("autoSync") var autoSync: Bool = true

    // MANUAL OVERRIDE: For testing purposes only
    @State private var inProductionMode = true

    func toggleLibraryHoursSheet() {
        isLibraryHoursGraphVisible = !isLibraryHoursGraphVisible
    }

    func toggleTotalPlaysSheet() {
        isTotalPlaysSheetVisible = !isTotalPlaysSheetVisible
    }

    let margin: CGFloat = 20

    private var statsHeader: some View {
        Group {
            if viewModel.isSyncing {
                HStack(spacing: 6) {
                    ProgressView()
                    Text(viewModel.syncStepDescription.isEmpty ? "Syncing…" : viewModel.syncStepDescription)
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                        .animation(.easeInOut(duration: 0.2), value: viewModel.syncStepDescription)
                    Spacer()
                    Text("\(Int(viewModel.syncProgress * 100))%")
                        .monospacedDigit()
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                }
                .padding(.horizontal, 20)
                .frame(height: 54)
                .foregroundColor(.resonatePurple.opacity(0.8))
                .transition(.opacity)
            } else {
                HStack(spacing: 12) {
                    Button(action: { isSettingsVisible = true }) {
                        ProfilePictureView(size: 28)
                            .frame(width: 38, height: 38)
                            .glassEffect(.regular)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)

                    if !isHeaderCollapsed {
                        Text("Stats")
                            .font(.montserrat(size: 32, weight: .bold))
                            .tracking(32 * -0.025)
                            .foregroundStyle(Color.resonatePurple)
                            .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                    }

                    Spacer()

                    Button(action: { Task { await viewModel.syncToCloud() } }) {
                        Image(systemName: "arrow.clockwise.icloud")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.resonatePurple)
                            .frame(width: 38, height: 38)
                            .glassEffect(.regular)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)
                .frame(height: 54)
                .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: viewModel.isSyncing)
    }

    var body: some View {
        NavigationStack {
            ScrollView() {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        TabView(selection: $viewModel.selectedTopStat) {
                            LibraryHoursStat(
                                hours: viewModel.libraryPlayedHours,
                                toggleLibraryHoursSheet: toggleLibraryHoursSheet
                            )
                            .padding(.horizontal)
                            .tag(0)

                            TotalPlaysStat(
                                totalPlays: viewModel.totalPlays,
                                toggleTotalPlaysSheet: toggleTotalPlaysSheet
                            )
                            .padding(.horizontal)
                            .tag(1)
                        }
                        .frame(height: 140)
                        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                        CustomDots(length: 2, selectedDot: viewModel.selectedTopStat)
                            .padding(.top, 4)
                    }

                    VStack(spacing: 8) {
                        HStack(alignment: .bottom) {
                            SectionHeader(
                                title: "Top stats",
                                subtitle: "What you have been listening to",
                                margin: margin
                            )

                            Menu {
                                generateMenu(
                                    getSortingMenu(
                                        isShowingPlays: viewModel.isShowingPlays,
                                        setShowingPlays: viewModel.setShowingPlays
                                    )
                                )
                            } label: {
                                Image(systemName: "arrow.up.arrow.down")
                                    .fontWeight(.bold)
                                    .font(.montserrat(size: 16))
                                    .foregroundColor(.resonatePurple)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 12)
                                    .background(
                                        Capsule()
                                            .fill(Color.resonatePurple.opacity(0.12))
                                    )
                                    .padding(.bottom, 6)
                            }
                        }
                        .padding(.trailing)

                        CustomPicker(
                            color: .resonatePurple,
                            currentSection: viewModel.currentSection,
                            setCurrentSection: viewModel.setCurrentSection,
                            options: ["Songs", "Albums", "Artists"]
                        )
                        .padding(.bottom, 6)

                        TabView(selection: $viewModel.currentSection) {
                            TopStatsToggleItem(
                                displayItem: AnyView(
                                    DisplayTopSongs(
                                        songs: Array(viewModel.topSongs.prefix(viewModel.limit)),
                                        setSelectedSong: viewModel.setSelectedSong,
                                        isShowingPlays: viewModel.isShowingPlays
                                    )
                                ),
                                onSeeAll: { buttonTapped = "songs" }
                            )
                            .tag(0)

                            TopStatsToggleItem(
                                displayItem: AnyView(
                                    DisplayTopAlbums(
                                        albumStats: Array(viewModel.albumStats.prefix(viewModel.limit)),
                                        setSelectedAlbum: viewModel.setSelectedAlbum,
                                        isShowingPlays: viewModel.isShowingPlays
                                    )
                                ),
                                onSeeAll: { buttonTapped = "albums" }
                            )
                            .tag(1)

                            TopStatsToggleItem(
                                displayItem: AnyView(
                                    DisplayTopArtists(
                                        artistStats: Array(viewModel.artistStats.prefix(viewModel.limit)),
                                        setSelectedArtist: viewModel.setSelectedArtist,
                                        isShowingPlays: viewModel.isShowingPlays
                                    )
                                ),
                                onSeeAll: { buttonTapped = "artists" }
                            )
                            .tag(2)
                        }
                        .frame(height: 300)
                        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                    }

                    if !viewModel.genreStats.isEmpty {
                        GenreMapCard(
                            genreStats: viewModel.genreStats,
                            isShowingPlays: viewModel.isShowingPlays
                        )
                        .padding(.horizontal)
                    }

                    LibraryStats(
                        songs: songLibraryManager.songs,
                        albumStats: viewModel.albumStats,
                        artistStats: viewModel.artistStats,
                        playlists: viewModel.playlists
                    )
                }
            }
            .background(Color.resonateWhite)
            .refreshable {
                await viewModel.refreshStats()
                if inProductionMode {
                    await viewModel.syncToCloud()
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y > 10
            } action: { _, isScrolled in
                withAnimation(.easeInOut(duration: 0.2)) {
                    isHeaderCollapsed = isScrolled
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                statsHeader
            }
        }
        .sheet(isPresented: $isSettingsVisible) {
            SettingsView()
                .environmentObject(authManager)
                .environmentObject(overlayManager)
                .environmentObject(songLibraryManager)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isLibraryHoursGraphVisible) {
            LibraryHoursSheet(cloudData: viewModel.cloudLibraryPlayedHoursData)
        }
        .sheet(isPresented: $isTotalPlaysSheetVisible) {
            TotalPlaysSheet(cloudData: viewModel.cloudTotalPlayedData)
        }
        .navigationDestination(item: $viewModel.selectedSong) { SongView(song: $0) }
        .navigationDestination(item: $viewModel.selectedAlbum) { AlbumView(album: $0) }
        .navigationDestination(item: $viewModel.selectedArtist) { ArtistView(artist: $0) }
        .navigationDestination(item: $buttonTapped) { section in
            switch section {
            case "songs":
                TopSongsView(songs: Array(viewModel.topSongs), isShowingPlays: viewModel.isShowingPlays)
            case "albums":
                TopAlbumsView(albumStats: viewModel.albumStats, isShowingPlays: viewModel.isShowingPlays)
            default:
                // BUG: have to fix selected artists being handled inside the view instead of being passed in as an argument
                TopArtistsView(artistStats: viewModel.artistStats, setSelectedArtist: viewModel.setSelectedArtist, isShowingPlays: viewModel.isShowingPlays)
            }
        }
        .task {
            viewModel.configure(overlayManager: overlayManager, authManager: authManager, songLibraryManager: songLibraryManager)
        }
        .onChange(of: viewModel.isSyncing) { _, syncing in
            if !syncing { lastStatsSync = Date.now }
        }
    }
}

struct CustomDots: View {
    let length: Int
    var selectedDot: Int
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(0..<length), id: \.self) { idx in
                Circle()
                    .fill(idx == selectedDot ? Color.resonatePurple : Color.gray.opacity(0.35))
                    .frame(width: idx == selectedDot ? 10 : 7, height: idx == selectedDot ? 10 : 7)
                    .scaleEffect(idx == selectedDot ? 1.05 : 1.0)
                    .animation(.easeOut(duration: 0.18), value: selectedDot)
            }
        }
    }
}

