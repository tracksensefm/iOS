//
//  LoadingView.swift
//  TrackSense
//
//  Created by Russal Arya on 17/9/2025.
//

import SwiftUI
import MusicKit

struct LoadingView: View {
    var message: String = ""
    var progress: Double = 0

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        ZStack {
            Color.resonateWhite.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(colorScheme == .dark ? "AppIconImageDark" : "AppIconImage")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)

                if !message.isEmpty {
                    VStack(spacing: 12) {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                            .tint(.resonatePurple)
                            .frame(width: 220, height: 12)
                            .animation(.easeInOut(duration: 0.2), value: progress)

                        Text(message)
                            .font(.montserrat(size: 15, weight: .medium))
                            .tracking(15 * -0.025)
                            .foregroundStyle(.secondary)
                            .animation(.none, value: message)
                    }
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.3), value: message)
                }
            }
        }
    }
}
