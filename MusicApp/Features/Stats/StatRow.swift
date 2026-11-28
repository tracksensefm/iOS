//
//  StatRow.swift
//  MusicApp
//
//  Created by Russal Arya on 19/10/2025.
//

import SwiftUI

struct StatRow: View {
    let index: Int
    let title: String
    let subtitle: String?
    let playCount: Int
    let minutesPlayed: Int
    var isShowingPlays = true
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                // Rank badge
                ZStack {
                    LinearGradient(
                        colors: [.customPurple, .customLightPurple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .clipShape(Capsule())
                    
                    Text("\(index)")
                        .font(.montserrat(size: 16, weight: .bold))
                        .foregroundColor(.resonateWhite)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
                .frame(minWidth: 32)
                .fixedSize() // prevents unwanted stretching
                
                // Title & play count
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                        .foregroundColor(.customPurple)
                        .lineLimit(1)
                    
                        if let subtitle = subtitle {
                            Text(subtitle)
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                                .foregroundColor(.customPurple.opacity(0.8))
                                .lineLimit(1)
                        }
                    }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 1) {
                    Text(isShowingPlays ? "\(playCount.formatted())" : "\((minutesPlayed).formatted())")
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                        .foregroundColor(.customPurple.opacity(1))
                        .lineLimit(1)
                    
                    Text(isShowingPlays ? "plays" : "minutes")
                        .font(.montserrat(size: 12, weight: .semibold))
                        .tracking(12 * -0.025)
                        .foregroundColor(.customPurple.opacity(0.8))
                        .lineLimit(1)
                }
                
            }
            .padding(.vertical, 4)
            .padding(.leading, 3)
        }
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .buttonStyle(.plain)
    }
}
