//
//  LargeMusicItemBlock.swift
//  Resonance
//
//  Created by Russal Arya on 24/9/2025.
//

import SwiftUI
import MusicKit

struct LargeMusicItemBlock: View {
    let artwork: Artwork?
    let title: String
    let artistName: String?
    let playCount: Int?
    var size: CGFloat? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                if let fixedSize = size {
                    ArtworkView(artwork: artwork, width: fixedSize, height: fixedSize, cornerRadius: 6)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
                } else {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(
                            GeometryReader { geo in
                                ArtworkView(
                                    artwork: artwork,
                                    width: geo.size.width,
                                    height: geo.size.height,
                                    cornerRadius: 6
                                )
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
                            }
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                        .foregroundColor(Color.resonatePurple)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let artistName {
                        Text(artistName)
                            .font(.montserrat(size: 13, weight: .medium))
                            .tracking(13 * -0.025)
                            .foregroundColor(Color.resonatePurple.opacity(0.8))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let plays = playCount {
                        Text(plays.formatted() + " plays")
                            .font(.montserrat(size: 13))
                            .tracking(13 * -0.025)
                            .foregroundColor(Color.resonatePurple.opacity(0.8))
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}
