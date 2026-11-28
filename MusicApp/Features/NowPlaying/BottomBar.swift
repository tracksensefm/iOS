//
//  BottomBar.swift
//  Resonate
//
//  Created by Russal Arya on 25/9/2025.
//

import SwiftUI
import MusicKit

struct BottomButtonLabel: View {
    var artworkColor: Color
    let icon: String
    let label: String
    var isCustom: Bool = false

    var body: some View {
        Group {
            if isCustom {
                Image(icon)
            } else {
                Image(systemName: icon)
            }
        }
        .accessibilityLabel(label)
        .foregroundStyle(artworkColor)
        .frame(width: 40, height: 40, alignment: .center)
        .cornerRadius(.infinity)
    }
}

// Bottom button
struct BottomButton: View {
    var artworkColor: Color
    let icon: String
    let label: String
    let action: () -> Void
    var isCustom: Bool = false

    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        Button(action: {
            haptic.impactOccurred()
            action()
        }) {
            BottomButtonLabel(
                artworkColor: artworkColor,
                icon: icon,
                label: label,
                isCustom: isCustom
            )
        }
    }
}

struct BottomBar: View {
    var isStatsVisible: Bool
    var isSessionActive: Bool
    var artworkColor: Color
    var primaryColor: Color
    var currentOutputIcon: String
    var currentOutputName: String
    let toggleStatsVisible: () -> Void
    let togglePlaylistsSheetVisible: () -> Void
    let toggleSession: () -> Void
    let toggleLyrics: () -> Void
    let toggleQueue: () -> Void
    let toggleDevices: () -> Void

    var body: some View {
        // Secondary controls
        HStack {
            BottomButton(
                artworkColor: artworkColor,
                icon: "quote.bubble",
                label: "Lyrics",
                action: {
                    toggleLyrics()
                }
            )

            Spacer()

            BottomButton(
                artworkColor: artworkColor,
                icon: "text.badge.plus",
                label: "Add to playlist",
                action: {
                    togglePlaylistsSheetVisible()
                },
            )

            Spacer()

            BottomButton(
                artworkColor: artworkColor,
                icon: currentOutputIcon,
                label: "Devices",
                action: toggleDevices
            )

            Spacer()

            BottomButton(
                artworkColor: artworkColor,
                icon: "chart.line.uptrend.xyaxis",
                label: "Stats",
                action: {
                    toggleStatsVisible()
                }
            )

            Spacer()

            BottomButton(
                artworkColor: artworkColor,
                icon: "list.bullet.below.rectangle",
                label: "Queue",
                action: {
                    toggleQueue()
                }
            )
        }
        .frame(maxWidth: .infinity)
        .font(.montserrat(size: 20))
        .foregroundStyle(artworkColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(primaryColor.opacity(0.06))
                .stroke(primaryColor.opacity(0.12), lineWidth: 1)
        )
//        .cornerRadius(.infinity)
//        .glassEffect(.regular.interactive().tint(primaryColor.opacity(0.02)))
    }
}

