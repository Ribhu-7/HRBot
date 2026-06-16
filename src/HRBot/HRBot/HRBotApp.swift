//
//  HRBotApp.swift
//  HRBot
//

import SwiftUI

@main
struct HRBotApp: App {
    @StateObject private var coordinator = HRBotSessionCoordinator()
    @State private var showingResumeAnalysisSheet = false

    var body: some Scene {
        // Main Application Window
        WindowGroup {
            MainChatView()
                .environmentObject(coordinator)
                .frame(minWidth: 900, minHeight: 600)
                .sheet(isPresented: $showingResumeAnalysisSheet) {
                    ResumeAnalysisView()
                        .environmentObject(coordinator)
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 750)
        .commands {
            // Replace default New Window with New Session
            CommandGroup(replacing: .newItem) {
                Button("New HR Session") {
                    coordinator.startNewSession()
                }
                .keyboardShortcut("N", modifiers: .command)
            }

            // HR-Bot menu commands
            CommandMenu("HR-Bot") {
                // Resume Analysis (Relations/Analytics roles)
                Button("Resume Analysis") {
                    showingResumeAnalysisSheet = true
                }
                .keyboardShortcut("R", modifiers: [.command, .shift])

                // Role switching submenu
                Menu("Switch Role") {
                    ForEach(HRRole.allCases, id: \.self) { role in
                        Button(role.displayName) {
                            coordinator.switchRole(role)
                        }
                    }
                }

                Divider()

                Button("Check Ollama Connection") {
                    Task {
                        await coordinator.checkOllamaConnection()
                    }
                }
                .keyboardShortcut("K", modifiers: [.command, .shift])

                Button("Load Local Context") {
                    Task {
                        await coordinator.loadLocalContext()
                    }
                }
                .keyboardShortcut("L", modifiers: [.command, .shift])

                Button("Sync Corporate Data") {
                    // Would trigger Syncro
                }
                .keyboardShortcut("S", modifiers: [.command, .shift])
            }
        }

        // Native macOS Settings Window (Cmd+,)
        Settings {
            SettingsView()
                .environmentObject(coordinator)
        }
    }
}
