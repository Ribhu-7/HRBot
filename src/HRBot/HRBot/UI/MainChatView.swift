import SwiftUI
import UniformTypeIdentifiers
import PDFKit // For extractTextFromPDF in coordinator

// MARK: - Main Chat View (3-Column HIG Canvas)

struct MainChatView: View {
    @EnvironmentObject private var coordinator: HRBotSessionCoordinator
    @State private var userInput: String = ""
    @State private var isDropTargeted: Bool = false
    @State private var selectedSessionID: UUID?
    @State private var selectedView: MainContentView = .chat // New state variable

    // Sheet States
    @State private var showingPolicySheet = false
    @State private var selectedPolicyTitle = ""
    @State private var selectedPolicyContent = ""

    @State private var showingCustomDocumentSheet = false
    @State private var showingGuideSheet = false
    @State private var droppedFiles: [DroppedFileInfo] = []

    var body: some View {
        HSplitView {
            // MARK: Sidebar (fixed width, always visible)
            SidebarView(
                selectedSessionID: $selectedSessionID,
                selectedView: $selectedView,
                coordinator: coordinator,
                onOpenPolicy: { title, content in
                    selectedPolicyTitle = title
                    selectedPolicyContent = content
                    showingPolicySheet = true
                },
                onAddDocument: { showingCustomDocumentSheet = true },
                onOpenGuide: { showingGuideSheet = true }
            )
            .frame(minWidth: 260, idealWidth: 280, maxWidth: 320)

            // MARK: Detail / Main Content
            Group {
                switch selectedView {
                case .chat:
                    VStack(spacing: 0) {
                        TelemetryBannerView(
                            state: coordinator.connectionState,
                            velocity: coordinator.processingVelocity,
                            privacyShield: coordinator.privacyShieldState,
                            isConnected: coordinator.ollamaConnected
                        )

                        Divider()

                        ChatScrollView(
                            messages: coordinator.messages,
                            isStreaming: coordinator.isStreaming
                        )

                        Divider()

                        InputDropZoneView(
                            text: $userInput,
                            isTargeted: $isDropTargeted,
                            isProcessing: coordinator.isProcessing,
                            droppedFiles: $droppedFiles,
                            preferences: $coordinator.preferences,
                            onAddFileClick: selectLocalFiles
                        ) {
                            Task {
                                let query = userInput
                                let files = droppedFiles
                                userInput = ""
                                droppedFiles.removeAll()

                                for file in files {
                                    await coordinator.handleFileDrop(file.url, autoAnalyze: false, silent: true)
                                }

                                await coordinator.dispatchUserQuery(query, attachments: files)
                            }
                        }
                        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
                            handleFileDrop(providers: providers)
                        }
                    }
                case .resumeAnalysis:
                    ResumeAnalysisView()
                case .jdManagement:
                    JDUploadView(onJDCreated: { jdDoc in
                        coordinator.saveJD(jdDoc)
                        // Optionally switch to resume analysis after JD is uploaded
                        selectedView = .resumeAnalysis
                    })
                case .customDocuments:
                    CustomDocumentManagementView(selectedView: $selectedView)
                }
            }
            .frame(minWidth: 400, maxWidth: .infinity)
        }
        .navigationTitle("HR-Bot")
        .task {
            await coordinator.checkOllamaConnection()
            await coordinator.loadLocalContext()
        }
        .onChange(of: selectedSessionID) { _, newValue in
            if let sessionID = newValue,
               let index = coordinator.sessions.firstIndex(where: { $0.id == sessionID }) {
                coordinator.switchToSession(at: index)
            }
        }
        .sheet(isPresented: $showingPolicySheet) {
            PolicyDocumentSheetView(title: selectedPolicyTitle, content: selectedPolicyContent)
        }
        .sheet(isPresented: $showingCustomDocumentSheet) {
            CustomDocumentSheetView()
                .environmentObject(coordinator)
        }
        .sheet(isPresented: $showingGuideSheet) {
            GuideSheetView()
        }
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        Task {
            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    do {
                        let url: URL = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
                            provider.loadFileRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { url, error in
                                if let error = error {
                                    continuation.resume(throwing: error)
                                } else if let url = url {
                                    // Copy to temp location since the provided URL is only valid during this callback
                                    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
                                    try? FileManager.default.removeItem(at: tempURL)
                                    try? FileManager.default.copyItem(at: url, to: tempURL)
                                    continuation.resume(returning: tempURL)
                                } else {
                                    continuation.resume(throwing: URLError(.badURL))
                                }
                            }
                        }
                        // Add to preview chips
                        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
                        droppedFiles.append(DroppedFileInfo(
                            url: url,
                            fileName: url.lastPathComponent,
                            fileExtension: url.pathExtension.lowercased(),
                            fileSize: fileSize
                        ))
                    } catch {
                        coordinator.connectionState = .error("File drop failed: \(error.localizedDescription)")
                    }
                }
            }
        }
        return true
    }

    private func selectLocalFiles() {
        let openPanel = NSOpenPanel()
        openPanel.title = "Select File"
        openPanel.allowsMultipleSelection = true
        openPanel.canChooseDirectories = false
        openPanel.canChooseFiles = true
        openPanel.allowedContentTypes = [
            .text,
            .pdf,
            .flatRTFD,
            UTType(filenameExtension: "docx") ?? .content,
            UTType(filenameExtension: "doc") ?? .content,
            .commaSeparatedText,
            .image
        ]

        openPanel.begin { response in
            if response == .OK {
                handleSelectedFiles(urls: openPanel.urls)
            }
        }
    }

    private func handleSelectedFiles(urls: [URL]) {
        Task {
            for url in urls {
                do {
                    // Copy to temp location since the provided URL is only valid during this callback
                    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
                    try? FileManager.default.removeItem(at: tempURL)
                    try FileManager.default.copyItem(at: url, to: tempURL)

                    // Add to preview chips
                    let fileSize = (try? FileManager.default.attributesOfItem(atPath: tempURL.path)[.size] as? Int64) ?? 0

                    await MainActor.run {
                        droppedFiles.append(DroppedFileInfo(
                            url: tempURL,
                            fileName: tempURL.lastPathComponent,
                            fileExtension: tempURL.pathExtension.lowercased(),
                            fileSize: fileSize
                        ))
                    }
                } catch {
                    await MainActor.run {
                        coordinator.connectionState = .error("File selection failed: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
}

/// Lightweight model for showing a dropped file preview chip.
struct DroppedFileInfo: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let fileName: String
    let fileExtension: String
    let fileSize: Int64

    var iconName: String {
        switch fileExtension {
        case "pdf":               return "doc.richtext.fill"
        case "txt", "md":         return "doc.text.fill"
        case "csv":               return "tablecells.fill"
        case "docx", "doc":       return "doc.fill"
        case "png", "jpg", "jpeg": return "photo.fill"
        default:                  return "doc.fill"
        }
    }

    var iconColor: Color {
        switch fileExtension {
        case "pdf":               return .red
        case "txt", "md":         return .blue
        case "csv":               return .green
        case "docx", "doc":       return .indigo
        case "png", "jpg", "jpeg": return .orange
        default:                  return .secondary
        }
    }

    var formattedSize: String {
        if fileSize < 1024 { return "\(fileSize) B" }
        if fileSize < 1_048_576 { return String(format: "%.1f KB", Double(fileSize) / 1024) }
        return String(format: "%.1f MB", Double(fileSize) / 1_048_576)
    }
}

// New enum for main content views
enum MainContentView: String, CaseIterable, Identifiable {
    case chat = "Chat"
    case resumeAnalysis = "Resume Analysis"
    case jdManagement = "JD Management"
    case customDocuments = "Custom Documents"

    var id: String { self.rawValue }
    var iconName: String {
        switch self {
        case .chat: return "message.fill"
        case .resumeAnalysis: return "doc.text.magnifyingglass"
        case .jdManagement: return "briefcase.fill"
        case .customDocuments: return "doc.on.doc.fill"
        }
    }
}

// MARK: - Sidebar View

private struct SidebarView: View {
    @Binding var selectedSessionID: UUID?
    @Binding var selectedView: MainContentView
    @ObservedObject var coordinator: HRBotSessionCoordinator
    let onOpenPolicy: (String, String) -> Void
    let onAddDocument: () -> Void
    let onOpenGuide: () -> Void

    @State private var showingNewSessionPopover = false

    var body: some View {
        List(selection: $selectedSessionID) {
            // New Session Button
            Section {
                HStack {
                    Button(action: { showingNewSessionPopover.toggle() }) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .bold))
                            Text("New Session")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 12)
                        .background(Color.accentColor.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showingNewSessionPopover, arrowEdge: .trailing) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Select Role")
                                .font(.headline)
                                .padding(.bottom, 4)

                            ForEach(HRRole.allCases, id: \.self) { role in
                                Button(action: {
                                    coordinator.createNewSession(role: role)
                                    selectedSessionID = coordinator.currentSessionID
                                    showingNewSessionPopover = false
                                }) {
                                    Label(role.displayName, systemImage: role.iconName)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .padding(.vertical, 4)
                                .padding(.horizontal, 8)
                            }
                        }
                        .padding()
                        .frame(width: 220)
                    }

                    Spacer()

                    // Connection indicator
                    Circle()
                        .fill(coordinator.ollamaConnected ? Color.green : Color.red)
                        .frame(width: 6, height: 6)
                        .help(coordinator.ollamaConnected ? "Ollama Connected" : "Ollama Disconnected")
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.clear)

            // Tools/Features Section
            Section("Tools") {
                Button(action: { selectedView = .chat }) {
                    Label(MainContentView.chat.rawValue, systemImage: MainContentView.chat.iconName)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("1", modifiers: .command)

                Button(action: { selectedView = .resumeAnalysis }) {
                    Label(MainContentView.resumeAnalysis.rawValue, systemImage: MainContentView.resumeAnalysis.iconName)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("2", modifiers: .command)

                Button(action: { selectedView = .jdManagement }) {
                    Label(MainContentView.jdManagement.rawValue, systemImage: MainContentView.jdManagement.iconName)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("3", modifiers: .command)
            }

            // Getting Started Section
            Section(header: Text("Getting Started")) {
                Button(action: onOpenGuide) {
                    Label("How to Use HR-Bot", systemImage: "sparkles.rectangle.stack")
                }
                .buttonStyle(.plain)
            }

            // Custom Documents Section
            Section(header: Text("Custom Documents")) {
                Button(action: { selectedView = .customDocuments }) {
                    Label("Manage Documents", systemImage: "doc.on.doc.fill")
                }
                .buttonStyle(.plain)

                Button(action: onAddDocument) {
                    Label("Quick Add (Session Only)", systemImage: "plus.square.dashed")
                }
                .buttonStyle(.plain)
            }

            // Session List
            Section("Recent Sessions") {
                ForEach(coordinator.sessions) { session in
                    SessionRowView(
                        session: session,
                        isActive: session.id == coordinator.currentSessionID
                    )
                    .tag(session.id)
                    .contextMenu {
                        Button("Delete Session", role: .destructive) {
                            if let index = coordinator.sessions.firstIndex(where: { $0.id == session.id }) {
                                coordinator.deleteSession(at: index)
                            }
                        }
                        .disabled(coordinator.sessions.count <= 1)
                    }
                }
                .onDelete { indices in
                    for index in indices {
                        coordinator.deleteSession(at: index)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                // Active Role row with menu picker
                HStack(spacing: 8) {
                    Image(systemName: coordinator.currentRole.iconName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 16)

                    Text("Role")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Picker("Role", selection: Binding(
                        get: { coordinator.currentRole },
                        set: { coordinator.switchRole($0) }
                    )) {
                        ForEach(HRRole.allCases, id: \.self) { role in
                            Label(role.displayName, systemImage: role.iconName).tag(role)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(maxWidth: 160)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(.regularMaterial)
            }
        }
    }
}

// MARK: - Session Row

private struct SessionRowView: View {
    let session: SessionRecord
    let isActive: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: session.assignedRole.iconName)
                .font(.system(size: 12))
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                    .lineLimit(1)
                    .layoutPriority(1)

                Text(session.lastInteractionAt, style: .relative)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Context List View (Column 2)

private struct ContextListView: View {
    let contextLoaded: Bool
    let onOpenPolicy: (String, String) -> Void
    let onAddDocument: () -> Void
    let onOpenGuide: () -> Void

    var body: some View {
        List {
            Section(header: Text("Getting Started")) {
                Button(action: onOpenGuide) {
                    Label("How to Use HR-Bot", systemImage: "book.pages.fill")
                }
                .buttonStyle(.plain)
            }

            Section(header: Text("Custom Documents")) {
                Button(action: onAddDocument) {
                    Label("Add New Document", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.plain)
            }

            Section(header: Text("Policy Documents")) {
                Button(action: {
                    onOpenPolicy("Employee Handbook", "Complete employee handbook covering workplace policies, benefits, leave entitlements, code of conduct, and performance review procedures.")
                }) {
                    Label("Employee Handbook", systemImage: "doc.text.fill")
                }
                .buttonStyle(.plain)

                Button(action: {
                    onOpenPolicy("Benefits Guide", "Comprehensive benefits guide covering health insurance, dental, vision, 401(k), life insurance, and employee assistance programs.")
                }) {
                    Label("Benefits Guide", systemImage: "heart.text.square.fill")
                }
                .buttonStyle(.plain)

                Button(action: {
                    onOpenPolicy("Compliance Manual", "Regulatory compliance manual covering FMLA, ADA, EEO, OSHA, and workplace safety requirements. Includes audit checklists and reporting procedures.")
                }) {
                    Label("Compliance Manual", systemImage: "shield.lefthalf.filled")
                }
                .buttonStyle(.plain)

                Button(action: {
                    onOpenPolicy("Recruitment Handbook", "Standardized recruitment and screening procedures. Includes interview rubrics, candidate evaluation criteria, and onboarding checklists.")
                }) {
                    Label("Recruitment Handbook", systemImage: "person.badge.plus")
                }
                .buttonStyle(.plain)
            }

            Section(header: Text("Synchronization")) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Context Synchronized")
                            .font(.caption)
                            .fontWeight(.medium)
                        Text("Local policy cache active")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }
}

// MARK: - Policy Document Detail View

private struct PolicyDocumentSheetView: View {
    @Environment(\.dismiss) var dismiss
    let title: String
    let content: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title)
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            ScrollView {
                Text(content)
                    .font(.body)
                    .textSelection(.enabled)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 400, minHeight: 300)
    }
}

// MARK: - Custom Document Creation View

private struct CustomDocumentSheetView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var coordinator: HRBotSessionCoordinator

    @State private var title: String = ""
    @State private var content: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Add Custom Document")
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save to Context") {
                    saveDocument()
                }
                .buttonStyle(.borderedProminent)
                .disabled(title.isEmpty || content.isEmpty)
            }
            .padding()

            Divider()

            Form {
                TextField("Document Title (e.g. Remote Work Policy)", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .padding(.bottom, 8)

                Text("Document Content:")
                    .font(.subheadline)
                TextEditor(text: $content)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(minHeight: 200)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )
            }
            .padding()
        }
        .frame(width: 500, height: 450)
    }

    private func saveDocument() {
        Task {
            // Save to disk so the user can find it and drag-and-drop it later
            let fileManager = FileManager.default
            var savedPath = ""
            if let docsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
                let hrBotDir = docsURL.appendingPathComponent("HR-Bot Custom Documents")
                if !fileManager.fileExists(atPath: hrBotDir.path) {
                    try? fileManager.createDirectory(at: hrBotDir, withIntermediateDirectories: true)
                }

                let safeTitle = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: " ", with: "_")
                let fileURL = hrBotDir.appendingPathComponent("\(safeTitle).txt")

                try? content.write(to: fileURL, atomically: true, encoding: .utf8)
                savedPath = fileURL.path
            }

            // Mask any PII in the custom document before adding to context
            let maskedContent = await PIIScrubber.shared.mask(text: content, sessionID: coordinator.currentSessionID)
            let chunk = ContextChunk(content: maskedContent, source: title)
            coordinator.addContextChunk(chunk)

            // Send a system message to acknowledge
            let msg = savedPath.isEmpty
                ? "📝 Custom Document '\(title)' was added to your active session context."
                : "📝 Custom Document '\(title)' was added to your active session context and saved to:\n\(savedPath)"

            coordinator.messages.append(ChatMessage(
                content: msg,
                isUser: false
            ))

            dismiss()
        }
    }
}

// MARK: - In-App Guide View

private struct GuideSheetView: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("How to Use HR-Bot")
                    .font(.title)
                    .fontWeight(.bold)
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GuideSection(
                        icon: "shield.fill",
                        title: "Privacy Shield (PII Masking)",
                        text: "HR-Bot features an on-device privacy shield that automatically detects and masks Sensitive Personal Information (SSN, Names, Emails, Salaries). It uses a volatile RAM vault to swap PII with secure tokens (e.g. [SSN_REF_1]) before sending data to the AI. Once the AI responds, the tokens are securely unmasked for you."
                    )

                    GuideSection(
                        icon: "doc.badge.plus",
                        title: "Custom Documents & Context",
                        text: "You can drag and drop PDF, TXT, CSV, or DOCX files directly into the chat input to analyze them. Alternatively, use 'Add New Document' in the sidebar to manually type or paste a policy. HR-Bot will use these as context for its answers."
                    )

                    GuideSection(
                        icon: "person.2.circle",
                        title: "RAC Engine (Roles)",
                        text: "HR-Bot uses a Role-Action-Context engine. Switch between HR Generalist, Compliance Officer, and Employee Relations using the dropdown in the bottom-left. The bot will automatically adapt its persona, strictness, and knowledge boundaries based on the selected role."
                    )

                    GuideSection(
                        icon: "cpu.fill",
                        title: "Local Ollama Daemon",
                        text: "HR-Bot is entirely local. It requires the 'Ollama' app to be running in the background on your Mac. If you see a Disconnected status, simply open your Terminal and run 'ollama serve', then check the Settings panel (Cmd + ,)."
                    )
                }
                .padding()
            }
        }
        .frame(width: 550, height: 500)
    }
}

private struct GuideSection: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(text)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Telemetry Banner (Status HUD)

internal struct TelemetryBannerView: View {
    let state: HRBotSessionCoordinator.ConnectionState
    let velocity: Double
    let privacyShield: HRBotSessionCoordinator.PrivacyShieldState
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 16) {
            // System Status
            HStack(spacing: 6) {
                Circle()
                    .fill(stateColor)
                    .frame(width: 10, height: 10)
                    .shadow(color: stateColor.opacity(0.5), radius: 3)
                Text(stateText)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }

            Spacer()

            // Engine Status
            HStack(spacing: 4) {
                Image(systemName: isConnected ? "cpu.fill" : "cpu")
                    .font(.system(size: 10))
                Text("Engine: \(isConnected ? "Local Ollama" : "Disconnected")")
                    .font(.system(size: 11, design: .monospaced))
            }
            .foregroundStyle(isConnected ? Color.primary : Color.red)

            // Velocity
            if velocity > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "gauge.with.dots.needle.33percent")
                        .font(.system(size: 10))
                    Text("\(Int(velocity)) tok/s")
                        .font(.system(size: 11, design: .monospaced))
                }
                .foregroundStyle(.secondary)
            }

            // Privacy Shield
            PrivacyShieldIndicator(state: privacyShield)
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private var stateColor: Color {
        switch state {
        case .idle: return .green
        case .connecting, .masking: return .orange
        case .streaming: return .blue
        case .error: return .red
        }
    }

    private var stateText: String {
        switch state {
        case .idle: return "READY"
        case .connecting: return "CONNECTING"
        case .masking: return "MASKING"
        case .streaming: return "STREAMING"
        case .error(let message):
            return "ERROR: \(String(message.prefix(50)))"
        }
    }
}

// MARK: - Privacy Shield Indicator (Dynamic)

private struct PrivacyShieldIndicator: View {
    let state: HRBotSessionCoordinator.PrivacyShieldState

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: shieldIcon)
                .font(.system(size: 10))
            Text("Shield: \(state.rawValue)")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(shieldColor)
    }

    private var shieldIcon: String {
        switch state {
        case .enforced: return "shield.fill"
        case .isolating: return "shield.lefthalf.filled"
        case .demasking: return "shield.checkered"
        }
    }

    private var shieldColor: Color {
        switch state {
        case .enforced: return .green
        case .isolating: return .orange
        case .demasking: return .blue
        }
    }
}

// MARK: - Chat Scroll View

private struct ChatScrollView: View {
    let messages: [ChatMessage]
    let isStreaming: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if messages.isEmpty {
                        EmptyStateView()
                    }

                    ForEach(messages) { message in
                        MessageBubble(
                            message: message,
                            isLastMessage: message.id == messages.last?.id,
                            isStreaming: isStreaming && message.id == messages.last?.id && !message.isUser
                        )
                        .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: messages.count) { _, _ in
                if let lastID = messages.last?.id {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
            .onChange(of: messages.last?.content) { _, _ in
                if let lastID = messages.last?.id {
                    proxy.scrollTo(lastID, anchor: .bottom)
                }
            }
        }
    }
}

// MARK: - Empty State

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "bubble.left.and.text.bubble.right")
                .font(.system(size: 48))
                .foregroundStyle(.quaternary)

            Text("Start an HR Conversation")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            Text("Ask about policies, benefits, compliance, grievances, or candidate screening. Drop documents for contextual analysis.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - Message Bubble

private struct MessageBubble: View {
    let message: ChatMessage
    let isLastMessage: Bool
    let isStreaming: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            if message.isUser {
                Spacer(minLength: 60)
            } else {
                // AI Avatar (Gemini-inspired)
                Image(systemName: "sparkles")
                    .font(.system(size: 14))
                    .foregroundStyle(.purple)
                    .frame(width: 28, height: 28)
                    .background(Color.purple.opacity(0.1))
                    .clipShape(Circle())
                    .padding(.top, 2)
            }

            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 6) {
                if let cardData = message.cardData {
                    IntelligenceCardView(card: cardData)
                        .frame(maxWidth: 700)
                } else {
                    if message.isUser {
                        // User message: distinct bubble
                        VStack(alignment: .trailing, spacing: 6) {
                            if let attachments = message.attachments, !attachments.isEmpty {
                                HStack(spacing: 8) {
                                    ForEach(attachments) { attachment in
                                        if ["jpg", "jpeg", "png", "gif"].contains(attachment.mimeType), let nsImage = NSImage(contentsOf: attachment.url) {
                                            Image(nsImage: nsImage)
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 80, height: 80)
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                                )
                                        } else {
                                            HStack(spacing: 6) {
                                                Image(systemName: "doc.fill")
                                                    .font(.system(size: 10))
                                                Text(attachment.fileName)
                                                    .font(.system(size: 11, weight: .medium))
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
                                            .clipShape(Capsule())
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                            )
                                        }
                                    }
                                }
                            }
                            if !message.content.isEmpty {
                                Text(message.content)
                                    .textSelection(.enabled)
                                    .font(.system(size: 14, weight: .regular))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
                                    .cornerRadius(16)
                            }
                        }
                    } else {
                        // AI message: plain text with markdown, no bubble
                        Text(LocalizedStringKey(message.content))
                            .textSelection(.enabled)
                            .font(.system(size: 14, weight: .regular))
                            .lineSpacing(4)
                            .padding(.top, 6)
                    }
                }

                if isStreaming {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
                        Text("Thinking...")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }
            }

            if !message.isUser {
                Spacer(minLength: 60)
            } else {
                // User Avatar (optional, can be omitted for a cleaner look)
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Input Drop Zone

private struct InputDropZoneView: View {
    @Binding var text: String
    @Binding var isTargeted: Bool
    let isProcessing: Bool
    @Binding var droppedFiles: [DroppedFileInfo]
    @Binding var preferences: ResponsePreferences
    let onAddFileClick: () -> Void
    let onSubmit: () -> Void

    @State private var showingPreferencesPopover = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // ── Dropped file preview chips ───────────────────────────────
            if !droppedFiles.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(droppedFiles) { file in
                            HStack(spacing: 6) {
                                if ["jpg", "jpeg", "png", "gif"].contains(file.fileExtension), let nsImage = NSImage(contentsOf: file.url) {
                                    Image(nsImage: nsImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 32, height: 32)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                } else {
                                    Image(systemName: file.iconName)
                                        .font(.system(size: 12))
                                        .foregroundStyle(file.iconColor)
                                }

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(file.fileName)
                                        .font(.system(size: 11, weight: .medium))
                                        .lineLimit(1)
                                    Text(file.formattedSize)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }

                                Button {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        droppedFiles.removeAll { $0.id == file.id }
                                    }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Remove file")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(NSColor.controlBackgroundColor))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(file.iconColor.opacity(0.3), lineWidth: 1)
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(alignment: .bottom, spacing: 12) {
                // File upload icon button
                Button(action: onAddFileClick) {
                    Image(systemName: isTargeted ? "arrow.down.doc.fill" : "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .help("Add file from local")
                .padding(.bottom, 8)

                // Preferences button with popover
                Button(action: { showingPreferencesPopover.toggle() }) {
                    Image(systemName: "sliders.horizontal.3")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
                .help("Response Preferences")
                .padding(.bottom, 8)
                .popover(isPresented: $showingPreferencesPopover, arrowEdge: .top) {
                    PreferencesPopoverView(preferences: $preferences)
                }

                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .font(.system(size: 14, weight: .regular))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 24, maxHeight: 120)
                        .padding(.vertical, 8)
                        .disabled(isProcessing)

                    if text.isEmpty && droppedFiles.isEmpty {
                        Text("Ask HR-Bot anything...")
                            .foregroundStyle(.tertiary)
                            .font(.system(size: 14))
                            .padding(.top, 8)
                            .padding(.leading, 4)
                            .allowsHitTesting(false)
                    }
                }

                if isProcessing {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.bottom, 10)
                } else {
                    Button(action: onSubmit) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle((text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && droppedFiles.isEmpty) ? Color.secondary.opacity(0.5) : Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled((text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && droppedFiles.isEmpty) || isProcessing)
                    .padding(.bottom, 6)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(isTargeted ? Color.accentColor.opacity(0.05) : Color(NSColor.windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(isTargeted ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: isTargeted ? 2 : 1)
                .animation(.easeInOut(duration: 0.2), value: isTargeted)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 4)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - Preferences Popover

private struct PreferencesPopoverView: View {
    @Binding var preferences: ResponsePreferences

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Response Style")
                .font(.system(size: 13, weight: .bold))
                .padding(.bottom, 2)

            // Tone Picker
            VStack(alignment: .leading, spacing: 4) {
                Text("Tone")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("", selection: $preferences.tone) {
                    ForEach(ResponsePreferences.TonePreference.allCases, id: \.self) { tone in
                        Text(tone.rawValue).tag(tone)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            // Length Picker
            VStack(alignment: .leading, spacing: 4) {
                Text("Length")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("", selection: $preferences.length) {
                    ForEach(ResponsePreferences.LengthPreference.allCases, id: \.self) { len in
                        Text(len.rawValue).tag(len)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            // Reasoning Picker
            VStack(alignment: .leading, spacing: 4) {
                Text("Reasoning")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Picker("", selection: $preferences.reasoning) {
                    ForEach(ResponsePreferences.ReasoningPreference.allCases, id: \.self) { reasoning in
                        Text(reasoning.rawValue).tag(reasoning)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding()
        .frame(width: 250)
    }
}
struct CustomDocumentInfo: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
}

struct CustomDocumentManagementView: View {
    @EnvironmentObject private var coordinator: HRBotSessionCoordinator
    @Binding var selectedView: MainContentView

    @State private var documents: [CustomDocumentInfo] = []
    @State private var selectedDocument: CustomDocumentInfo?
    @State private var editorContent: String = ""
    @State private var newDocumentName: String = ""
    @State private var isShowingNewDocAlert = false
    @State private var showSaveToast = false

    var body: some View {
        HStack(spacing: 0) {
            // Document List
            VStack(spacing: 0) {
                HStack {
                    Text("Documents")
                        .font(.headline)
                    Spacer()
                    Button(action: { isShowingNewDocAlert = true }) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.plain)
                    .help("Create New Document")
                }
                .padding()

                Divider()

                List(selection: $selectedDocument) {
                    ForEach(documents) { doc in
                        Text(doc.name)
                            .tag(doc)
                    }
                }
                .listStyle(.sidebar)
            }
            .frame(width: 200)

            Divider()

            // Editor
            VStack(spacing: 0) {
                if let selected = selectedDocument {
                    HStack {
                        Text(selected.name)
                            .font(.title3)
                            .fontWeight(.semibold)

                        Spacer()

                        Button(action: deleteSelected) {
                            Label("Delete", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)

                        Button(action: useInChat) {
                            Label("Use in Chat", systemImage: "paperplane.fill")
                        }
                        .buttonStyle(.bordered)
                        .tint(.blue)

                        Button(action: saveContent) {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()

                    Divider()

                    TextEditor(text: $editorContent)
                        .font(.system(size: 14, design: .monospaced))
                        .padding()
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 48))
                            .foregroundStyle(.tertiary)
                        Text("Select a document to edit")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onAppear(perform: loadDocuments)
        .onChange(of: selectedDocument) { _, newSelection in
            loadContent(for: newSelection)
        }
        .alert("New Document", isPresented: $isShowingNewDocAlert) {
            TextField("Document Name", text: $newDocumentName)
            Button("Create", action: createNewDocument)
            Button("Cancel", role: .cancel) { newDocumentName = "" }
        }
        .overlay(
            Group {
                if showSaveToast {
                    VStack {
                        Spacer()
                        Text("Saved successfully")
                            .font(.subheadline)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.green.opacity(0.8))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .padding(.bottom, 20)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
        )
    }

    // MARK: - File Management

    private var customDocsDir: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("HR-Bot Custom Documents")
    }

    private func ensureDirExists() {
        guard let dir = customDocsDir else { return }
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    private func loadDocuments() {
        ensureDirExists()
        guard let dir = customDocsDir else { return }

        do {
            let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            documents = files
                .filter { $0.pathExtension == "txt" }
                .map { CustomDocumentInfo(url: $0, name: $0.deletingPathExtension().lastPathComponent) }
                .sorted { $0.name < $1.name }
        } catch {
            print("Failed to load custom documents: \(error)")
        }
    }

    private func loadContent(for document: CustomDocumentInfo?) {
        guard let doc = document else {
            editorContent = ""
            return
        }
        do {
            editorContent = try String(contentsOf: doc.url, encoding: .utf8)
        } catch {
            editorContent = "Error loading document: \(error.localizedDescription)"
        }
    }

    private func saveContent() {
        guard let doc = selectedDocument else { return }
        do {
            try editorContent.write(to: doc.url, atomically: true, encoding: .utf8)
            withAnimation { showSaveToast = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation { showSaveToast = false }
            }
        } catch {
            coordinator.messages.append(ChatMessage(content: "⚠️ Failed to save \(doc.name): \(error.localizedDescription)", isUser: false))
        }
    }

    private func deleteSelected() {
        guard let doc = selectedDocument else { return }
        do {
            try FileManager.default.removeItem(at: doc.url)
            selectedDocument = nil
            editorContent = ""
            loadDocuments()
        } catch {
            coordinator.messages.append(ChatMessage(content: "⚠️ Failed to delete \(doc.name): \(error.localizedDescription)", isUser: false))
        }
    }

    private func createNewDocument() {
        let trimmed = newDocumentName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let safeName = trimmed.replacingOccurrences(of: "/", with: "-")
        guard let dir = customDocsDir else { return }

        let newURL = dir.appendingPathComponent("\(safeName).txt")
        do {
            try "".write(to: newURL, atomically: true, encoding: .utf8)
            newDocumentName = ""
            loadDocuments()
            if let newDoc = documents.first(where: { $0.url == newURL }) {
                selectedDocument = newDoc
            }
        } catch {
            coordinator.messages.append(ChatMessage(content: "⚠️ Failed to create document: \(error.localizedDescription)", isUser: false))
        }
    }

    private func useInChat() {
        guard let doc = selectedDocument else { return }
        Task {
            let maskedContent = await PIIScrubber.shared.mask(text: editorContent, sessionID: coordinator.currentSessionID)
            let chunk = ContextChunk(content: maskedContent, source: doc.name)
            coordinator.addContextChunk(chunk)

            coordinator.messages.append(ChatMessage(
                content: "📝 Custom Document '\(doc.name)' has been loaded into your active session context.",
                isUser: false
            ))

            await MainActor.run {
                selectedView = .chat
            }
        }
    }
}
