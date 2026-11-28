//
//  AlbumSection.swift
//  Resonate
//
//  Created by Russal Arya on 6/10/2025.
//

import SwiftUI
import MusicKit

struct AlbumSection: View {
    let key: String
    let albums: [Album]
    let onSelect: (Album) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(key)
                .font(.montserrat(size: 12, weight: .bold))
                .padding(.leading, 4)

            DisplayAlbumsInGrid(
                albums: MusicItemCollection(albums),
                setSelectedAlbum: onSelect,
                limit: albums.count,
                margin: 0
            )
        }
    }
}
