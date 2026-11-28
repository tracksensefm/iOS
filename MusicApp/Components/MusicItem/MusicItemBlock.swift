//
//  MusicItemBlock.swift
//  Resonate
//
//  Created by Russal Arya on 24/9/2025.
//

import SwiftUI
import MusicKit

struct MusicItemBlock: View {
    let artwork: Artwork?
    let title: String
    let artistName: String?
    let playCount: Int?
    let removeSpacer: Bool?
    let removeEllipsis: Bool?
    
    var size: CGFloat = 36
    var cornerRadius: CGFloat = 6
    var primaryColor: Color = .resonatePurple
    var secondaryColor: Color = .resonateLightPurple
    var menuItems: [[MenuItem]] = []
    var onEllipsisTap: (() -> Void)? = nil
    var onLongPress: (() -> Void)? = nil
    let onTap: () -> Void

    @State private var isLongPressing = false

    var body: some View {
        HStack(spacing: 14) {
            ArtworkView(
                artwork: artwork,
                width: size,
                height: size,
                cornerRadius: cornerRadius
            )
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.montserrat(size: 16, weight: .bold))
                        .tracking(16 * -0.025)
                        .foregroundColor(primaryColor)
                        .lineLimit(1)

                    if let artist = artistName {
                        Text(artist)
                            .font(.montserrat(size: 13, weight: .medium))
                            .tracking(13 * -0.025)
                            .foregroundColor(primaryColor.opacity(0.8))
                            .lineLimit(1)
                    }
                }

                if removeSpacer == nil {
                    Spacer(minLength: 12)
                } else if !(removeSpacer ?? false) {
                    Spacer(minLength: 12)
                }

                if let plays = playCount {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(plays.formatted())
                            .font(.montserrat(size: 16, weight: .bold))
                            .tracking(16 * -0.025)
                            .foregroundColor(primaryColor)
                            .lineLimit(1)

                        Text("play" + (plays == 1 ? "" : "s"))
                            .font(.montserrat(size: 12, weight: .semibold))
                            .tracking(12 * -0.025)
                            .foregroundColor(primaryColor.opacity(0.8))
                            .lineLimit(1)
                    }
                }

                if removeEllipsis == nil || !(removeEllipsis ?? false) {
                    if let onEllipsisTap {
                        Button(action: onEllipsisTap) {
                            Image(systemName: "ellipsis")
                                .fontWeight(.bold)
                                .font(.montserrat(size: 22))
                                .foregroundColor(primaryColor)
                                .rotationEffect(.degrees(90))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .padding(.leading, -10)
                        .padding(.trailing, -8)
                    } else {
                        Menu {
                            generateMenu(menuItems)
                        } label: {
                            Image(systemName: "ellipsis")
                                .fontWeight(.bold)
                                .font(.montserrat(size: 22))
                                .foregroundColor(primaryColor)
                                .rotationEffect(.degrees(90))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .padding(.leading, -10)
                        .padding(.trailing, -8)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .contentShape(Rectangle())
        .scaleEffect(isLongPressing ? 0.96 : 1.0)
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.15)) {
                onTap()
            }
        }
        .onLongPressGesture(
            minimumDuration: 0.5,
            maximumDistance: 50,
            pressing: { pressing in
                withAnimation(.easeInOut(duration: 0.2)) { isLongPressing = pressing }
            },
            perform: {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onLongPress?()
            }
        )
    }
}
