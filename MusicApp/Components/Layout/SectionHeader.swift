//
//  SectionHeader.swift
//  TrackSense
//
//  Created by Russal Arya on 12/4/2026.
//

import SwiftUI

struct SectionHeader: View {
    let title: String
    let subtitle: String
    var margin: CGFloat = 22
    var showSubtitle = true
    var hasLeadingPadding: Bool = true
    
    var body: some View {
        Group {
            if hasLeadingPadding {
                headerContent
                    .padding(.leading)
            } else {
                headerContent
            }
        }
        .padding(.bottom, 4)
    }
    
    private var headerContent: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.montserrat(size: 20, weight: .bold))
                    .tracking(20 * -0.025)
                    .foregroundStyle(.primary)
                
                if showSubtitle {
                    Text(subtitle)
                        .font(.montserrat(size: 14))
                        .tracking(14 * -0.025)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }
}
