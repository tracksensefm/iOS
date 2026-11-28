//
//  LibraryPageHeader.swift
//  Resonate
//

import SwiftUI

struct LibraryPageHeader: View {
    let title: String
    @Binding var searchText: String
    @Binding var isSearchActive: Bool
    @Binding var isCollapsed: Bool
    var onPlay: (() -> Void)? = nil
    var onShuffle: (() -> Void)? = nil
    var isPlaybackDisabled: Bool = false

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if isSearchActive {
            searchRow
                .transition(.opacity)
        } else {
            headerRow
                .transition(.opacity)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 12) {
            headerButton("chevron.left", action: { dismiss() })

            if !isCollapsed {
                Text(title)
                    .font(.montserrat(size: 32, weight: .bold))
                    .tracking(32 * -0.025)
                    .foregroundStyle(Color.resonatePurple)
                    .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
            }

            Spacer()

            if let onPlay {
                headerButton("play.fill", filled: true, action: onPlay)
                    .disabled(isPlaybackDisabled)
                    .opacity(isPlaybackDisabled ? 0.4 : 1)
            }

            if let onShuffle {
                headerButton("shuffle", action: onShuffle)
                    .disabled(isPlaybackDisabled)
                    .opacity(isPlaybackDisabled ? 0.4 : 1)
            }

            headerButton("magnifyingglass") {
                withAnimation(.easeInOut(duration: 0.2)) { isSearchActive = true }
            }
        }
        .padding(.horizontal)
        .frame(height: 54)
    }

    private var searchRow: some View {
        HStack(spacing: 10) {
            InlineSearchBar(searchText: $searchText, label: "Search \(title.lowercased())")

            headerButton("xmark") {
                withAnimation(.easeInOut(duration: 0.2)) {
                    searchText = ""
                    isSearchActive = false
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
    }

    @ViewBuilder
    private func headerButton(_ icon: String, filled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: icon == "chevron.left" ? 18 : 17, weight: icon == "play.fill" ? .bold : .semibold))
                .foregroundStyle(filled ? Color.resonateWhite : Color.resonatePurple)
                .frame(width: 42, height: 42)
                .glassEffect(filled ? .regular.tint(Color.resonatePurple) : .regular)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
