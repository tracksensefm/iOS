//
// AlbumsTabView.swift
// Resonate
//
// Created by Russal Arya on 18/9/2025.
//

import SwiftUI
import MusicKit

struct AlbumsTabView: View {
    let userToken: String

    @ObservedObject var viewModel: AlbumsViewModel
    @State private var selectedAlbum: Album?
    @State private var isSearchActive = false
    @State private var isHeaderCollapsed = false

    var body: some View {
        ScrollView {
            if viewModel.isLoading {
                ClassicLoadingView(text: "Loading your albums")
            } else if viewModel.albums.isEmpty {
                EmptyStateView()
            } else if viewModel.groupedAlbums.isEmpty && !viewModel.searchText.isEmpty {
                NoResultsView(searchText: viewModel.searchText)
            } else {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(viewModel.sortedKeys, id: \.self) { key in
                        AlbumSection(key: key, albums: viewModel.groupedAlbums[key] ?? []) { album in
                            selectedAlbum = album
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }

            ViewSpacer()
        }
        .background(Color.resonateWhite)
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y > 10
        } action: { _, isScrolled in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHeaderCollapsed = isScrolled
            }
        }
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { oldOffset, newOffset in
            if oldOffset >= -10 && newOffset < -50 && !isSearchActive {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isSearchActive = true
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            LibraryPageHeader(
                title: "Albums",
                searchText: $viewModel.searchText,
                isSearchActive: $isSearchActive,
                isCollapsed: $isHeaderCollapsed
            )
        }
        .onChange(of: viewModel.searchText) { viewModel.applyFilter() }
        .task {
            await viewModel.fetchLibraryAlbums()
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .navigationDestination(item: $selectedAlbum) { album in
            AlbumView(album: album)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note.list")
                .font(.montserrat(size: 60))
                .foregroundColor(.secondary)
            Text("No albums found")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Your library albums will appear here")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}
