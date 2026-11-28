//
//  InlineSearchBar.swift
//  Resonate
//
//  Created by Russal Arya on 14/11/2025.
//

import SwiftUI

struct InlineSearchBar: View {
    @Binding var searchText: String
    let label: String
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField(label, text: $searchText)
                .font(.montserrat(size: 17, weight: .bold))
                .tracking(17 * -0.025)
                .textFieldStyle(PlainTextFieldStyle())
                .submitLabel(.search)
                .padding(.vertical, 12)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal)
        .background(
            Capsule()
                .stroke(Color.resonatePurple.opacity(0.25), lineWidth: 1)
        )
        .glassEffect(.regular.interactive())
    }
}
