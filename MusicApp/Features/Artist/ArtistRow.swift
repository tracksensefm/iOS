//
//  ArtistRow.swift
//  Resonate
//
//  Created by Russal Arya on 21/9/2025.
//

import SwiftUI
import MusicKit

struct ArtistRow: View {
    let artist: Artist
    let onTap: () -> Void
    
    let size: CGFloat = 36

//    @State private var libraryAlbums: [Album] = []
//    @State private var tracks: MusicItemCollection<Track> = []

    @State private var errorMessage: String?

//    var playCount: Int { getTotalPlayCount(tracks) }
//    var timePlayed: Double { getTotalTimePlayed(tracks) }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                ArtistArtworkView(artist: artist, width: size, height: size, cornerRadius: size)
                VStack(alignment: .leading) {
                    Text(artist.name)
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                        .foregroundColor(.customPurple)
                        .lineLimit(1)
                    
//                    Text(libraryAlbums.count.formatted() + " albums – " + tracks.count.formatted() + " tracks")
//                        .font(.system(size: 14))
//                        .tracking(14 * -0.025)
//                        .foregroundColor(.customLightPurple)
//                        .lineLimit(1)
                    
//                    Text(playCount.formatted() + " plays – " + timePlayed.formatted() + " minutes")
//                        .font(.system(size: 14))
//                        .foregroundColor(.customLightPurple)
//                        .lineLimit(1)
                }

                Spacer()
            }
        }
//        .task {
//            do {
//                let albums = try await getAlbumsFromLibrary(for: artist)
//
//                await MainActor.run {
//                    libraryAlbums = albums
//                    errorMessage = albums.isEmpty ? "Albums not found in library" : nil
//                }
//
//                // Fetch all tracks from the albums
//                if !albums.isEmpty {
//                    let fetchedTracks = try await fetchTracksFromAlbums(albums)
//                    await MainActor.run {
//                        tracks = MusicItemCollection(fetchedTracks)
//                    }
//                }
//            } catch {
//                await MainActor.run {
//                    errorMessage = "Fetch artist failed: \(error.localizedDescription)"
//                }
//            }
//        }
        .buttonStyle(.plain) // removes SwiftUI’s default button tint
    }
}
