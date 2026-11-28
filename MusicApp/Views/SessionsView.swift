//
//  SessionsView.swift
//  TrackSense
//
//  Created by Russal Arya on 15/4/2026.
//

import SwiftUI
import MusicKit

struct SessionsView: View {
    // MARK: - Managers
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var songLibraryManager: SongLibraryManager
    @EnvironmentObject var sessionManager: SessionManager
    
    @State private var isSettingsVisible = false
    @State private var navigateToSession = false

    var color: Color = .primary
    var bgColor: Color = Color(.systemBackground)

    var body: some View {
        NavigationStack {
            ScrollView() {
                // MARK: - Heading
                HStack(alignment: .center, spacing: 10) {
                    Button(action: { isSettingsVisible = true }) {
                        Image(systemName: "person.circle")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Color.resonatePurple)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                    
                    PageHeader(text: "Sessions")
                    
                    Spacer()
                }
                .padding(.horizontal)
                // MARK: - Active session
                VStack {
                    if sessionManager.isSessionActive {
                        VStack(spacing: 4) {
                            HStack(alignment: .center) {
                                Text("Active Session")
                                    .font(.montserrat(size: 14, weight: .bold))
                                    .tracking(14 * -0.025)
                                
                                Spacer()
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 6)
                            
                            VStack(alignment: .leading, spacing: 36) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(sessionManager.sessionName)
                                        .font(.montserrat(size: 20, weight: .bold))
                                        .tracking(20 * -0.025)
                                    
                                    Text(sessionManager.sessionDescription)
                                        .font(.montserrat(size: 14))
                                        .tracking(14 * -0.025)
                                }
                                
                                HStack {
                                    StandardButton(label: "View") {
                                        navigateToSession = true
                                    }
                                    
                                    StandardButton(label: "End", bgColor: .red, color: .resonateWhite) {
                                        sessionManager.endSession()
                                    }
                                }
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.resonateWhite)
                            )
                        }
                        .padding(4)
                        .background(
                            RoundedRectangle(cornerRadius: 18)
                                .fill(Color.resonatePurple.opacity(0.12))
                                .stroke(Color.resonatePurple.opacity(0.25), lineWidth: 1)
                        )
                        .padding(.horizontal)
                        
                    } else {
                        // MARK: - Empty session
                        VStack {
                            NoActiveSessionView(color: color, sessionManager: sessionManager)
                        }
                        .padding(.vertical)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.resonatePurple.opacity(0.25), lineWidth: 1)
                        )
                        .padding(.horizontal)
                    }
                }
                
                // MARK: - History
                SectionHeader(title: "History", subtitle: "See all your previous sessions")
                ViewSpacer()
            }
        }
        .navigationDestination(isPresented: $navigateToSession) {
            ActiveSessionView()
                .environmentObject(sessionManager)
        }
        // MARK: - Settings
        .sheet(isPresented: $isSettingsVisible) {
            SettingsView()
                .environmentObject(authManager)
                .environmentObject(songLibraryManager)
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Helpers
    func startSession() async {
        let player = ApplicationMusicPlayer.shared
        var song: Song? = nil
        if let entry = player.queue.currentEntry, case .song(let s) = entry.item {
            song = s
        }
        sessionManager.startSession(currentSong: song)
    }
}
