//
//  AlbumStatsView.swift
//  Resonate
//
//  Created by Russal Arya on 23/9/2025.
//

import SwiftUI
import MusicKit

struct AlbumStatsView: View {
    let album: Album
    var playCount: Int
    var timePlayed: Double
    
    var color: Color = .resonatePurple
    
    @State private var errorMessage: String?
    @State private var tracks: MusicItemCollection<Track> = []
    
    var body: some View {
        VStack(spacing: 10) {
            StatContainerView(
                title: "Plays",
                value: playCount.formatted()
            )
            
            let totalMinutes = timePlayed / 60
            StatContainerView(
                title: "Minutes",
                value: Int(totalMinutes).formatted()
            )
            
            StatContainerView(
                title: "Tracks",
                value: album.trackCount.formatted(),
                color: color,
                systemImage: "number"
            )
            
            if let lastPlayed = album.lastPlayedDate {
                StatContainerView(
                    title: "Last played",
                    value: relativeDate(lastPlayed),
                    color: color,
                    systemImage: "calendar"
                )
            }

            if let discoveredDate = album.libraryAddedDate {
                StatContainerView(
                    title: "Discovered",
                    value: relativeDate(discoveredDate),
                    color: color,
                    systemImage: "star.fill"
                )
            }

            if let releaseDate = album.releaseDate {
                StatContainerView(
                    title: "Release date",
                    value: shortDate(releaseDate),
                    color: color,
                    systemImage: "music.note"
                )
            }
        }
        .frame(maxWidth: .infinity)
    }
}
