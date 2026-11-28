//
//  ArtistsTabView.swift
//  Resonate
//
//  Created by Russal Arya on 18/9/2025.
//

import SwiftUI
import MusicKit

struct ArtistsTabView: View {
    let userToken: String

    @ObservedObject var viewModel: ArtistsViewModel
    @State private var selectedArtist: Artist?
    @State private var isSearchActive = false
    @State private var isHeaderCollapsed = false

    var body: some View {
        ScrollView {
            if viewModel.isLoading {
                ClassicLoadingView(text: "Loading your artists")
            } else if viewModel.artists.isEmpty {
                EmptyStateView()
            } else if viewModel.groupedArtists.isEmpty && !viewModel.searchText.isEmpty {
                NoResultsView(searchText: viewModel.searchText)
            } else {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(viewModel.sortedKeys, id: \.self) { key in
                        ArtistsSection(key: key, artists: viewModel.groupedArtists[key] ?? []) { artist in
                            selectedArtist = artist
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.horizontal)
            }

            ViewSpacer()
        }
        .background(Color.resonateWhite)
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y > 10
        } action: { _, isScrolled in
            withAnimation(.easeInOut(duration: 0.2)) { isHeaderCollapsed = isScrolled }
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
                title: "Artists",
                searchText: $viewModel.searchText,
                isSearchActive: $isSearchActive,
                isCollapsed: $isHeaderCollapsed
            )
        }
        .onChange(of: viewModel.searchText) { viewModel.applyFilter() }
        .task {
            await viewModel.fetchLibraryArtists()
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .navigationDestination(item: $selectedArtist) { artist in
            ArtistView(artist: artist)
                .ignoresSafeArea(edges: .top)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .enableSwipeBack()
    }
}
