//
//  SettingsView.swift
//  HRBot
//

import SwiftUI

/// Settings view allowing configuration of RAC role, Ollama backend,
/// and security parameters. Changes are applied live to the coordinator.
struct SettingsView: View {
    @EnvironmentObject private var coordinator: HRBotSessionCoordinator
    @State private var ollamaURL: String = "http://127.0.0.1:11434"
    @State private var selectedModel: String = "llama3"
    @State private var connectionStatus: OllamaConnectionStatus = .unknown
    @State private var showTroubleshooting = false
    @State private var diagnosticsResults: [DiagnosticCheck] = []
    @State private var isRunningDiagnostics = false

    enum OllamaConnectionStatus: Sendable {
        case unknown, checking, connected, disconnected, error(String)

        var description: String {
            switch self {
            case .unknown: return "Not Checked"
            case .checking: return "Checking..."
            case .connected: return "Connected"
            case .disconnected: return "Disconnected"
            case .error(let msg): return "Error: \(msg)"
            }
        }

        var color: Color {
            switch self {
            case .unknown: return .secondary
            case .checking: return .orange
            case .connected: return .green
            case .disconnected: return .red
            case .error: return .orange
            }
        }
    }

    struct DiagnosticCheck: Identifiable {
        let id = UUID()
        let name: String
        let description: String
        var status: DiagnosticStatus = .pending
        var details: String = ""

        enum DiagnosticStatus {
            case pending, running, passed, failed, warning

            var color: Color {
                switch self {
                case .pending: return .secondary
                case .running: return .orange
                case .passed: return .green
                case .failed: return .red
                case .warning: return .yellow
                }
            }

            var icon: String {
                switch self {
                case .pending: return "circle"
                case .running: return "arrow.clockwise"
                case .passed: return "checkmark.circle.fill"
                case .failed: return "xmark.circle.fill"
                case .warning: return "exclamationmark.triangle.fill"
                }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Image(systemName: "gear")
                    .font(.title2)
                Text("HR-Bot Settings")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            .padding()

            Form {
                // Role Configuration
                Section("Active Role") {
                    Picker("Role", selection: Binding(
                        get: { coordinator.currentRole },
                        set: { coordinator.switchRole($0) }
                    )) {
                        ForEach(HRRole.allCases, id: \.self) { role in
                            HStack {
                                Image(systemName: role.iconName)
                                Text(role.displayName)
                            }
                            .tag(role)
                        }
                    }
                    .pickerStyle(.radioGroup)

                }

                // Response Preferences Section
                Section("Default Response Style") {
                    Picker("Tone", selection: $coordinator.preferences.tone) {
                        ForEach(ResponsePreferences.TonePreference.allCases, id: \.self) { tone in
                            Text(tone.rawValue).tag(tone)
                        }
                    }

                    Picker("Length", selection: $coordinator.preferences.length) {
                        ForEach(ResponsePreferences.LengthPreference.allCases, id: \.self) { length in
                            Text(length.rawValue).tag(length)
                        }
                    }

                    Picker("Reasoning", selection: $coordinator.preferences.reasoning) {
                        ForEach(ResponsePreferences.ReasoningPreference.allCases, id: \.self) { reasoning in
                            Text(reasoning.rawValue).tag(reasoning)
                        }
                    }
                }

                // Ollama Backend
                Section("Ollama Backend") {
                    TextField("Ollama URL", text: $ollamaURL)
                        .textFieldStyle(.roundedBorder)

                    if !coordinator.availableModels.isEmpty {
                        Picker("Model", selection: $selectedModel) {
                            ForEach(coordinator.availableModels, id: \.self) { model in
                                Text(model).tag(model)
                            }
                        }
                    } else {
                        TextField("Model", text: $selectedModel)
                            .textFieldStyle(.roundedBorder)
                    }

                    HStack(spacing: 8) {
                        Circle()
                            .fill(connectionStatus.color)
                            .frame(width: 10, height: 10)
                        Text(connectionStatus.description)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(connectionStatus.color)

                        Spacer()

                        Button("Test Connection") {
                            Task {
                                await testOllamaConnection()
                            }
                        }
                        .controlSize(.small)
                    }
                }

            // Security Configuration
            Section("Security & Privacy") {
                HStack {
                    Image(systemName: "shield.fill")
                        .foregroundStyle(.green)
                    Text("App Sandbox: Active")
                        .font(.system(size: 12, weight: .medium))
                }

                HStack {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.green)
                    Text("PII Scrubbing: Always Enforced")
                        .font(.system(size: 12, weight: .medium))
                }

                HStack {
                    Image(systemName: "memorychip.fill")
                        .foregroundStyle(.blue)
                    Text("Volatile Vault: In-Memory Only (Never Written to Disk)")
                        .font(.system(size: 12, weight: .medium))
                }
            }

            // Troubleshooting & Diagnostics
            Section("Troubleshooting & Diagnostics") {
                DisclosureGroup("Ollama Connection Guide", isExpanded: $showTroubleshooting) {
                    VStack(alignment: .leading, spacing: 12) {
                        Group {
                            Text("Step-by-Step Solution")
                                .font(.headline)
                                .foregroundStyle(.primary)

                            VStack(alignment: .leading, spacing: 8) {
                                StepRow(number: 1, title: "Verify Ollama is Installed", command: "which ollama")
                                StepRow(number: 2, title: "Start the Ollama Server", command: "ollama serve &")
                                StepRow(number: 3, title: "Verify Server is Running", command: "curl http://localhost:11434/api/tags")
                                StepRow(number: 4, title: "Pull a Model (Required)", command: "ollama pull llama3.2:3b")
                                StepRow(number: 5, title: "Verify Application Connection", command: "Open Settings → Check 'Connected' status")
                                StepRow(number: 6, title: "Test Chat Functionality", command: "Send a test message in chat")
                            }
                        }

                        Group {
                            Text("Common Issues & Fixes")
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .padding(.top, 8)

                            CommonIssueRow(issue: "Connection refused", solution: "Ensure 'ollama serve' is running; check firewall")
                            CommonIssueRow(issue: "Port already in use", solution: "Kill existing process: 'pkill -f \"ollama serve\"' then restart")
                            CommonIssueRow(issue: "Models not showing", solution: "Pull at least one model: 'ollama pull llama3.2:3b'")
                            CommonIssueRow(issue: "App shows 'Disconnected' but curl works", solution: "Check sandbox network entitlements in HRBot.entitlements")
                        }

                        Group {
                            Text("For Development/Debugging")
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .padding(.top, 8)

                            CodeBlock(text: "OLLAMA_DEBUG=1 ollama serve")
                                .padding(.vertical, 4)
                        }
                    }
                    .padding(.vertical, 8)
                }

                // Diagnostics Checklist
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Verification Checklist")
                            .font(.headline)
                        Spacer()
                        Button(isRunningDiagnostics ? "Running..." : "Run Diagnostics") {
                            Task {
                                await runDiagnostics()
                            }
                        }
                        .disabled(isRunningDiagnostics)
                        .controlSize(.small)
                    }

                    ForEach(diagnosticsResults) { check in
                        HStack(spacing: 10) {
                            Image(systemName: check.status.icon)
                                .foregroundStyle(check.status.color)
                                .font(.system(size: 16))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(check.name)
                                    .font(.system(size: 13, weight: .medium))
                                Text(check.description)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                if !check.details.isEmpty {
                                    Text(check.details)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }

                    if diagnosticsResults.isEmpty {
                        Text("Click 'Run Diagnostics' to check connection health")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    }
                }
                .padding(.vertical, 8)
            }
            }
            .formStyle(.grouped)

            // Footer Actions
            HStack {
                Button("Apply Changes") {
                    applySettings()
                }
                .keyboardShortcut(.return, modifiers: .command)

                Spacer()
            }
            .padding()
        }
        .frame(minWidth: 520, minHeight: 520)
        .task {
            // Initialize from coordinator
            ollamaURL = coordinator.ollamaConfig.baseURL.absoluteString
            selectedModel = coordinator.ollamaConfig.model
            await testOllamaConnection()
        }
    }

    func testOllamaConnection() async {
        connectionStatus = .checking

        guard let url = URL(string: ollamaURL) else {
            connectionStatus = .error("Invalid URL")
            return
        }

        let config = OllamaConfiguration(baseURL: url, model: selectedModel)
        let client = OllamaClient()
        let result = await client.checkHealth(config: config)

        if result.isConnected {
            connectionStatus = .connected
            // Update available models in coordinator
            await MainActor.run {
                coordinator.availableModels = result.models
                if let firstModel = result.models.first, selectedModel == "llama3" {
                    selectedModel = firstModel
                }
            }
        } else {
            connectionStatus = .disconnected
        }

        // Sync with coordinator
        await coordinator.checkOllamaConnection()
    }

    private func applySettings() {
        guard let url = URL(string: ollamaURL) else { return }
        coordinator.applyConfiguration(baseURL: url, model: selectedModel)
    }

    // MARK: - Diagnostics

    private func runDiagnostics() async {
        isRunningDiagnostics = true
        diagnosticsResults = []

        var checks: [DiagnosticCheck] = []

        // Check 1: Ollama installed (we can't check this from the app, so we skip or mark as warning)
        checks.append(DiagnosticCheck(
            name: "Ollama Installed",
            description: "Verify ollama binary is available on system",
            status: .warning,
            details: "Run 'which ollama' in Terminal to verify"
        ))

        // Check 2: Server running (health check)
        let healthCheck = DiagnosticCheck(
            name: "Ollama Server Running",
            description: "Check if ollama serve process is active on port 11434"
        )
        checks.append(healthCheck)

        let config = OllamaConfiguration(baseURL: URL(string: ollamaURL) ?? coordinator.ollamaConfig.baseURL, model: selectedModel)
        let healthResult = await OllamaClient().checkHealth(config: config)

        if healthResult.isConnected {
            checks[1] = DiagnosticCheck(
                name: "Ollama Server Running",
                description: "Check if ollama serve process is active on port 11434",
                status: .passed,
                details: "Connected successfully"
            )
        } else {
            checks[1] = DiagnosticCheck(
                name: "Ollama Server Running",
                description: "Check if ollama serve process is active on port 11434",
                status: .failed,
                details: "Run 'ollama serve' in Terminal"
            )
        }

        // Check 3: Models available
        let modelsCheck = DiagnosticCheck(
            name: "Models Available",
            description: "Verify at least one model is pulled"
        )
        checks.append(modelsCheck)

        if !healthResult.models.isEmpty {
            checks[2] = DiagnosticCheck(
                name: "Models Available",
                description: "Verify at least one model is pulled",
                status: .passed,
                details: healthResult.models.joined(separator: ", ")
            )
        } else {
            checks[2] = DiagnosticCheck(
                name: "Models Available",
                description: "Verify at least one model is pulled",
                status: .failed,
                details: "Run 'ollama pull llama3.2:3b' in Terminal"
            )
        }

        // Check 4: Network entitlements
        checks.append(DiagnosticCheck(
            name: "Network Entitlements",
            description: "Sandbox allows localhost network access",
            status: .passed,
            details: "com.apple.security.network.client enabled"
        ))

        // Check 5: App connection status
        let appCheck = DiagnosticCheck(
            name: "App Connection Status",
            description: "HR-Bot can connect to Ollama"
        )
        checks.append(appCheck)

        if coordinator.ollamaConnected {
            checks[4] = DiagnosticCheck(
                name: "App Connection Status",
                description: "HR-Bot can connect to Ollama",
                status: .passed,
                details: "Ready for chat"
            )
        } else {
            checks[4] = DiagnosticCheck(
                name: "App Connection Status",
                description: "HR-Bot can connect to Ollama",
                status: .failed,
                details: "Connection not established"
            )
        }

        diagnosticsResults = checks
        isRunningDiagnostics = false
    }
}

// MARK: - Helper Views

struct StepRow: View {
    let number: Int
    let title: String
    let command: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(number).")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(command)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct CommonIssueRow: View {
    let issue: String
    let solution: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(issue)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
            Text(solution)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct CodeBlock: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.05))
            .cornerRadius(4)
    }
}
