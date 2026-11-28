//
//  SongButtons.swift
//  Resonate
//
//  Created by Russal Arya on 27/9/2025.
//

import SwiftUI
import MusicKit

struct MusicItemButtons: View {
    let musicItem: MusicItem
    let playMusicItem: () -> Void
    var shuffleMusicItem: (() -> Void)? = nil
    let duration: TimeInterval?
    let albumTitle: String?
    let artworkColor: Color
    let primaryColor: Color
    let betterTextColor: Color
    let menuItems: [[MenuItem]]
    var toggleMenu: () -> Void = {}
    var goToAlbum: (() -> Void)? = nil
    
    var body: some View {
        HStack(spacing: 10) {
            // Play
            Button(action: { playMusicItem() }) {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Play")
                    if duration != nil {
                        Spacer()
                    }
                    if let receivedDuration = duration {
                        Text(formatTime(receivedDuration))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .font(.montserrat(size: 16, weight: .bold))
            .tracking(16 * -0.025)
            .foregroundColor(artworkColor)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(primaryColor)
            .cornerRadius(.infinity)
            
            if let shuffleMusicItem {
                Button(action: shuffleMusicItem) {
                    HStack {
                        Image(systemName: "shuffle")
                        Text("Shuffle")
                    }
                    .frame(maxWidth: .infinity)
                }
                .font(.montserrat(size: 16, weight: .bold))
                .tracking(16 * -0.025)
                .foregroundColor(betterTextColor)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .glassEffect(.regular.tint(Color.resonateWhite.opacity(0.65)))
            }

            if let goToAlbum {
                Button(action: goToAlbum) {
                    Image(systemName: "square.stack")
                }
                .font(.montserrat(size: 20, weight: .bold))
                .foregroundColor(betterTextColor)
                .frame(maxWidth: 48, maxHeight: 48)
                .glassEffect(.regular.tint(Color.resonateWhite.opacity(0.65)))
            }
            
            Button(action: toggleMenu) {
                Image(systemName: "ellipsis")
            }
            .font(.montserrat(size: 28, weight: .bold))
            .foregroundColor(betterTextColor)
            .frame(maxWidth: 48, maxHeight: 48)
            .glassEffect(.regular.tint(Color.resonateWhite.opacity(0.65)))
        }
        .frame(maxWidth: .infinity)
    }
    
    func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
