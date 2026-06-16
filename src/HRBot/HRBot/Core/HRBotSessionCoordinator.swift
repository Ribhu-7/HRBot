//
//  HRBotSessionCoordinator.swift
//  HRBot
//

import Foundation
import SwiftUI
import Combine
import PDFKit

/// Central coordinator managing session state, RAC middleware dispatching,
/// and UI state bindings. Runs on MainActor to guarantee SwiftUI state alignment.
@MainActor
final class HRBotSessionCoordinator: ObservableObject {
    // MARK: - Published State

    @Published var messages: [ChatMessage] = []
    @Published var connectionState: ConnectionState = .idle
    @Published var isProcessing: Bool = false
    @Published var processingVelocity: Double = 0.0
    @Published var currentRole: HRRole = .generalist
    @Published var privacyShieldState: PrivacyShieldState = .enforced
    @Published var ollamaConnected: Bool = false
    @Published var availableModels: [String] = []

    /// All session records for history navigation.
    @Published var sessions: [SessionRecord] = []
    @Published var activeSessionIndex: Int = 0

    /// Currently streaming response text (for real-time token display).
    @Published var streamingText: String = ""
    @Published var isStreaming: Bool = false
    @Published var screeningSessions: [ScreeningSession] = []

    /// Stored Job Descriptions for the session
    @Published var activeJDs: [JDDocument] = []

    // MARK: - Private Dependencies

    private var racEngine: RACEngine
    private var ollamaClient: OllamaClient
    private let dataSyncManager: DataSyncManager
    private let piiScrubber: PIIScrubber

    @Published var currentSessionID: UUID = UUID()
    private var contextChunks: [ContextChunk] = []
    @Published var ollamaConfig: OllamaConfiguration = OllamaConfiguration()
    @Published var preferences: ResponsePreferences = ResponsePreferences()

    // MARK: - State Enums

    enum ConnectionState: Sendable, Equatable {
        case idle
        case connecting
        case streaming
        case masking
        case error(String)
    }

    enum PrivacyShieldState: String, Sendable {
        case enforced = "ENFORCED"
        case isolating = "ISOLATING"
        case demasking = "DE-MASKING"
    }

    // MARK: - Initialization

    init() {
        self.racEngine = RACEngine(role: .generalist)
        self.ollamaClient = OllamaClient()
        self.dataSyncManager = DataSyncManager.shared
        self.piiScrubber = .shared

        // Create initial session
        let initialSession = SessionRecord(
            title: "HR Generalist Session",
            assignedRole: .generalist
        )
        self.sessions = [initialSession]
        self.currentSessionID = initialSession.id

        injectMockJD()
        initializePolicyDocuments()
    }

    // MARK: - Policy Initialization

    private func initializePolicyDocuments() {
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("HR-Bot Custom Documents") else { return }
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let defaultPolicies = [
            ("Employee Handbook", "Welcome to the company! This handbook outlines our general policies, procedures, and expectations for all employees. Our core values include integrity, collaboration, and continuous improvement..."),
            ("Benefits Guide", "Our comprehensive benefits package includes medical, dental, and vision coverage, a 401(k) matching program, flexible spending accounts, and generous paid time off..."),
            ("Compliance Manual", "This manual details our adherence to FMLA, ADA, EEO, and other regulatory requirements. All employees must undergo annual compliance training..."),
            ("Recruitment Handbook", "Our recruitment process is designed to be fair, transparent, and objective. We utilize standardized scorecards and structured interviews to evaluate candidates based on merit...")
        ]

        for (name, content) in defaultPolicies {
            let fileURL = dir.appendingPathComponent("\(name).txt")
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                try? content.write(to: fileURL, atomically: true, encoding: .utf8)
            }
        }
    }

    // MARK: - JD Management

    func saveJD(_ jd: JDDocument) {
        if let index = activeJDs.firstIndex(where: { $0.id == jd.id }) {
            activeJDs[index] = jd
        } else {
            activeJDs.append(jd)
        }
    }

    private func injectMockJD() {
        let mockJD = JDDocument(
            title: "Senior iOS Engineer",
            department: "Engineering",
            source: .manualEntry,
            rawText: "We are looking for a Senior iOS Engineer...",
            structuredJD: JobDescription(
                id: UUID(),
                title: "Senior iOS Engineer",
                department: "Engineering",
                responsibilities: [
                    JobDescription.JDItem(id: UUID(), text: "Design and build advanced applications for the iOS platform", priority: .critical, keywords: ["iOS", "Swift", "Design"], category: "Responsibilities")
                ],
                requiredSkills: [
                    JobDescription.JDItem(id: UUID(), text: "Swift", priority: .critical, keywords: ["Swift"], category: "Skills"),
                    JobDescription.JDItem(id: UUID(), text: "SwiftUI", priority: .critical, keywords: ["SwiftUI"], category: "Skills")
                ],
                preferredQualifications: [],
                companyContext: [],
                sourceDocument: nil
            )
        )
        saveJD(mockJD)
    }

    // MARK: - Ollama Connection

    /// Checks Ollama daemon connectivity and fetches available models.
    func checkOllamaConnection() async {
        connectionState = .connecting
        let result = await ollamaClient.checkHealth(config: ollamaConfig)
        ollamaConnected = result.isConnected
        availableModels = result.models

        if result.isConnected {
            connectionState = .idle
        } else {
            connectionState = .error("Ollama daemon is not running. Start it with: ollama serve")
        }
    }

    // MARK: - Query Dispatch with Real-Time Streaming

    func dispatchUserQuery(_ input: String, attachments: [DroppedFileInfo] = []) async {
        let trimmedInput = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedInput.isEmpty || !attachments.isEmpty else { return }

        let messageAttachments = attachments.map {
            MessageAttachment(
                url: $0.url,
                fileName: $0.fileName,
                fileSize: $0.fileSize,
                mimeType: $0.fileExtension,
                thumbnail: nil,
                scrubbedContent: nil
            )
        }

        messages.append(ChatMessage(content: trimmedInput, isUser: true, attachments: messageAttachments))
        updateActiveSession()

        isProcessing = true
        privacyShieldState = .isolating
        connectionState = .masking

        do {
            // Step 1: Classify and validate the action
            let actionResult = await racEngine.classifyAndValidateAction(from: trimmedInput)

            guard case .success(let action) = actionResult else {
                if case .failure(let error) = actionResult {
                    let errorMsg = error.localizedDescription
                    connectionState = .error(errorMsg)
                    messages.append(ChatMessage(content: "⚠️ \(errorMsg)", isUser: false))
                }
                isProcessing = false
                privacyShieldState = .enforced
                return
            }

            var additionalContext = ""
            if action == .screeningCommand {
                // Extract policy references for screening commands
                let policyRefs = await racEngine.extractPolicyReferences(text: trimmedInput)
                if !policyRefs.isEmpty {
                    // For now, just add to context, later this will be used for structured cards
                    additionalContext = "\nPolicy References Detected: " + policyRefs.map { $0.keyword }.joined(separator: ", ")
                    // Log audit event
                    addScreeningAuditEvent(to: currentSessionID, event: ScreeningAuditEvent(
                        id: UUID(),
                        timestamp: Date(),
                        action: .policyReferenceQueried,
                        candidateName: nil,
                        policyRef: policyRefs.first?.keyword,
                        note: "Policy references extracted from screening command."
                    ))
                }
            } else if action == .entityCRUD {
                additionalContext = """

                You must output a raw JSON object representing a Job Description based on the user's request. Do not wrap in markdown blocks, just raw JSON.
                The JSON must strictly match this structure:
                {
                  "title": "Job Title",
                  "department": "Department Name",
                  "responsibilities": ["Resp 1", "Resp 2"],
                  "requiredSkills": ["Skill 1", "Skill 2"]
                }
                """
            }

            // Step 2: Assemble payload with PII masking
            connectionState = .connecting

            // Gather relevant context chunks (static policy + dynamic database chunks)
            var dynamicChunks = contextChunks

            // Check relevance of activeJDs
            for jd in activeJDs {
                let jdContent = """
                Job Title: \(jd.title)
                Department: \(jd.department)
                Responsibilities: \(jd.structuredJD.responsibilities.map { $0.text }.joined(separator: ", "))
                Required Skills: \(jd.structuredJD.requiredSkills.map { $0.text }.joined(separator: ", "))
                """

                let queryLower = trimmedInput.lowercased()
                let isRelevant = queryLower.contains(jd.title.lowercased()) ||
                                 queryLower.contains(jd.department.lowercased()) ||
                                 queryLower.contains("job description") ||
                                 queryLower.contains(" jd ") ||
                                 queryLower.contains("role") ||
                                 queryLower.contains("position") ||
                                 queryLower.contains("hiring")

                if isRelevant {
                    dynamicChunks.append(ContextChunk(
                        id: jd.id,
                        content: jdContent,
                        source: "Database - Job Description: \(jd.title)",
                        relevanceScore: 1.0
                    ))
                }
            }

            // Check relevance of screeningSessions candidates
            for session in screeningSessions {
                for candidate in session.candidates {
                    let strengths = candidate.jdRequirements.filter { $0.isMatched == true }.map { $0.requirement }.joined(separator: ", ")
                    let weaknesses = candidate.jdRequirements.filter { $0.isMatched == false }.map { $0.requirement }.joined(separator: ", ")

                    let evaluationContent = """
                    Candidate Name: \(candidate.candidateName)
                    Applying For: \(session.jobTitle)
                    Match Score: \(Int(candidate.matchScore * 100))%
                    Key Strengths: \(strengths.isEmpty ? "None" : strengths)
                    Gaps/Weaknesses: \(weaknesses.isEmpty ? "None" : weaknesses)
                    Red Flags: \(candidate.redFlags.joined(separator: ", "))
                    Recommendations: \(candidate.recommendations.joined(separator: ", "))
                    """

                    let queryLower = trimmedInput.lowercased()
                    let isRelevant = queryLower.contains(candidate.candidateName.lowercased()) ||
                                     queryLower.contains("candidate") ||
                                     queryLower.contains("resume") ||
                                     queryLower.contains("applicant") ||
                                     queryLower.contains("evaluation") ||
                                     queryLower.contains("screening")

                    if isRelevant {
                        dynamicChunks.append(ContextChunk(
                            id: candidate.id,
                            content: evaluationContent,
                            source: "Database - Candidate Evaluation: \(candidate.candidateName)",
                            relevanceScore: 1.0
                        ))
                    }
                }
            }

            let payload = try await racEngine.assembleStructuredPayload(
                userInput: trimmedInput + additionalContext,
                sessionID: currentSessionID,
                action: action,
                contextChunks: dynamicChunks,
                preferences: preferences
            )

            // Step 3: Stream response tokens in real-time
            connectionState = .streaming
            privacyShieldState = .demasking

            streamingText = ""
            isStreaming = true

            // Create a placeholder message for streaming
            let streamingMessageID = UUID()
            messages.append(ChatMessage(id: streamingMessageID, content: "", isUser: false))

            var tokenCount = 0
            let startTime = Date()

            do {
                for try await token in ollamaClient.generateStream(prompt: payload, config: ollamaConfig) {
                    streamingText += token
                    tokenCount += 1

                    // Update the last message with accumulated streaming text
                    if let lastIndex = messages.lastIndex(where: { $0.id == streamingMessageID }) {
                        // Unmask as we go for display
                        let displayText = await piiScrubber.unmask(text: streamingText, sessionID: currentSessionID)
                        messages[lastIndex] = ChatMessage(
                            id: streamingMessageID,
                            content: displayText,
                            isUser: false,
                            timestamp: messages[lastIndex].timestamp
                        )
                    }
                }
            } catch {
                let errorDescription: String
                if let hrError = error as? HRBotError {
                    errorDescription = hrError.localizedDescription
                } else {
                    errorDescription = error.localizedDescription
                }

                connectionState = .error(errorDescription)

                // Update the streaming message with error
                if let lastIndex = messages.lastIndex(where: { $0.id == streamingMessageID }) {
                    if streamingText.isEmpty {
                        messages[lastIndex] = ChatMessage(
                            id: streamingMessageID,
                            content: "⚠️ Connection Error: \(errorDescription)\n\n💡 Make sure Ollama is running: `ollama serve`",
                            isUser: false,
                            timestamp: messages[lastIndex].timestamp
                        )
                    }
                }

                isProcessing = false
                isStreaming = false
                privacyShieldState = .enforced
                return
            }

            // Step 4: Finalize response
            isStreaming = false

            // Final unmask of the complete response
            let finalResponse = await piiScrubber.unmask(text: streamingText, sessionID: currentSessionID)

            // Check for CRUD actions to parse
            var finalMessageContent = finalResponse
            var finalCardData: IntelligenceCard?

            if action == .entityCRUD {
                // Try to parse JSON from the response
                if let jsonData = finalResponse.data(using: .utf8),
                   let jsonObj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {

                    let title = jsonObj["title"] as? String ?? "New Role"
                    let department = jsonObj["department"] as? String ?? "General"
                    let respArray = jsonObj["responsibilities"] as? [String] ?? []
                    let skillsArray = jsonObj["requiredSkills"] as? [String] ?? []

                    let jd = JobDescription(
                        id: UUID(),
                        title: title,
                        department: department,
                        responsibilities: respArray.map { JobDescription.JDItem(id: UUID(), text: $0, priority: .important, keywords: [], category: "Responsibilities") },
                        requiredSkills: skillsArray.map { JobDescription.JDItem(id: UUID(), text: $0, priority: .critical, keywords: [], category: "Skills") },
                        preferredQualifications: [],
                        companyContext: [],
                        sourceDocument: nil
                    )

                    let jdDoc = JDDocument(
                        id: UUID(),
                        title: title,
                        department: department,
                        version: 1,
                        source: .aiGenerated(from: "Chat"),
                        rawText: finalResponse,
                        structuredJD: jd,
                        createdAt: Date(),
                        updatedAt: Date(),
                        createdBy: "HR-Bot",
                        tags: []
                    )
                    self.saveJD(jdDoc)

                    // Replace the raw JSON output with a friendly message and a card
                    finalMessageContent = "I've created a new Job Description for \(title)."
                    finalCardData = IntelligenceCard(
                        id: UUID(),
                        type: .workflow,
                        role: self.currentRole,
                        sections: [
                            IntelligenceCard.CardSection(id: UUID(), title: "Role Created", content: "The Job Description for **\(title)** in the **\(department)** department has been generated and saved. You can view or edit it in the JD Management section.", sectionType: .summary, isExpanded: true, priority: .high)
                        ],
                        actions: [
                            IntelligenceCard.CardAction(id: UUID(), label: "View in JD Management", systemImage: "briefcase.fill", actionType: .viewDetails)
                        ],
                        metadata: IntelligenceCard.CardMetadata(timestamp: Date(), confidenceScore: 1.0, sourceReferences: nil)
                    )
                } else {
                    finalMessageContent = "I tried to create the role, but the response was not formatted correctly. Here is the output:\n\n" + finalResponse
                }
            }

            if let lastIndex = messages.lastIndex(where: { $0.id == streamingMessageID }) {
                messages[lastIndex] = ChatMessage(
                    id: streamingMessageID,
                    content: finalMessageContent,
                    isUser: false,
                    timestamp: messages[lastIndex].timestamp,
                    cardData: finalCardData
                )
            }

            // Calculate processing velocity
            let elapsed = Date().timeIntervalSince(startTime)
            processingVelocity = elapsed > 0 ? Double(tokenCount) / elapsed : 0.0

            connectionState = .idle
            privacyShieldState = .enforced
            streamingText = ""

            updateActiveSession()

        } catch {
            connectionState = .error(error.localizedDescription)
            messages.append(ChatMessage(
                content: "⚠️ Error: \(error.localizedDescription)",
                isUser: false
            ))
            privacyShieldState = .enforced
        }

        isProcessing = false
    }

    // MARK: - Role Switching

    /// Switches the active RAC role and updates the engine.
    func switchRole(_ role: HRRole) {
        currentRole = role
        Task {
            await racEngine.updateRole(role)
        }
        // Update active session's role
        if sessions.indices.contains(activeSessionIndex) {
            sessions[activeSessionIndex].assignedRole = role
        }
    }

    // MARK: - Settings Integration

    /// Applies updated Ollama configuration from Settings.
    func applyConfiguration(baseURL: URL, model: String) {
        ollamaConfig = OllamaConfiguration(
            baseURL: baseURL,
            model: model,
            stream: true,
            temperature: ollamaConfig.temperature,
            maxTokens: ollamaConfig.maxTokens
        )
        ollamaClient = OllamaClient()
        Task {
            await checkOllamaConnection()
        }
    }

    // MARK: - Context Management

    func updateContext(searchKeyword: String) async {
        contextChunks = await dataSyncManager.searchContext(keyword: searchKeyword, chunks: contextChunks)
    }

    func addContextChunk(_ chunk: ContextChunk) {
        if contextChunks.count < 5 {
            contextChunks.append(chunk)
        }
    }

    /// Loads pre-seeded local context chunks for demo/offline mode.
    func loadLocalContext() async {
        let localChunks = await dataSyncManager.loadLocalContextChunks()
        for chunk in localChunks where contextChunks.count < 5 {
            contextChunks.append(chunk)
        }
    }

    // MARK: - File Drop Handling

    func handleFileDrop(_ url: URL, autoAnalyze: Bool = false, silent: Bool = false) async {
        do {
            let fileExtension = url.pathExtension.lowercased()
            let fileContent: String

            switch fileExtension {
            case "txt", "md", "csv", "json":
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8) else {
                    throw HRBotError.fileProcessingFailed("Could not read text file encoding")
                }
                fileContent = text
            case "pdf":
                fileContent = extractTextFromPDF(url: url) ?? "PDF document: \(url.lastPathComponent) (binary content — text extraction failed)"
            case "docx":
                fileContent = "DOCX document: \(url.lastPathComponent) (content loaded for context)"
            case "png", "jpg", "jpeg":
                fileContent = "Image file: \(url.lastPathComponent) (multimodal processing required — cloud fallback recommended)"
            default:
                if let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) {
                    fileContent = text
                } else {
                    fileContent = "Document: \(url.lastPathComponent) (Unsupported extension .\(fileExtension), loaded as context only)"
                }
            }

            let maskedContent = await piiScrubber.mask(text: fileContent, sessionID: currentSessionID)
            let chunk = ContextChunk(content: maskedContent, source: url.lastPathComponent)
            addContextChunk(chunk)

            if !silent {
                messages.append(ChatMessage(
                    content: "📎 File loaded: \(url.lastPathComponent) — added to context.",
                    isUser: false
                ))
            }

            if autoAnalyze {
                let isResume = url.lastPathComponent.lowercased().contains("resume") || url.lastPathComponent.lowercased().contains("cv")
                let isJD = url.lastPathComponent.lowercased().contains("jd") || url.lastPathComponent.lowercased().contains("job")

                if isResume {
                    Task { await dispatchUserQuery("I have uploaded a resume (\(url.lastPathComponent)). Please provide a brief screening summary, highlighting key skills, experience, and potential red flags.") }
                } else if isJD {
                    Task { await dispatchUserQuery("I have uploaded a job description (\(url.lastPathComponent)). Please analyze it and list the core responsibilities and mandatory skills required.") }
                } else {
                    Task { await dispatchUserQuery("I've uploaded a document (\(url.lastPathComponent)). Can you provide a very brief 2-sentence summary of what this document is about for HR context?") }
                }
            }

        } catch let error as HRBotError {
            connectionState = .error(error.localizedDescription)
            messages.append(ChatMessage(
                content: "⚠️ \(error.localizedDescription)",
                isUser: false
            ))
        } catch {
            connectionState = .error("File drop failed: \(error.localizedDescription)")
            messages.append(ChatMessage(
                content: "⚠️ File drop failed: \(error.localizedDescription)",
                isUser: false
            ))
        }
    }

    /// Extracts text content from a PDF file using PDFKit.
    private func extractTextFromPDF(url: URL) -> String? {
        guard let document = PDFDocument(url: url) else { return nil }
        var fullText = ""
        for i in 0..<document.pageCount {
            if let page = document.page(at: i), let text = page.string {
                fullText += text + "\n"
            }
        }
        return fullText.isEmpty ? nil : fullText
    }

    // MARK: - Session Management

    /// Creates a new session with the specified role.
    func createNewSession(role: HRRole = .generalist) {
        // Save current messages to active session
        updateActiveSession()

        // Clean up PII vault for old session
        Task {
            await piiScrubber.untrackSession(currentSessionID)
        }

        // Create new session
        let newSession = SessionRecord(
            title: "\(role.displayName) Session",
            assignedRole: role
        )
        sessions.append(newSession)

        // Inject mock JD data
        injectMockJD()

        activeSessionIndex = sessions.count - 1
        currentSessionID = newSession.id
        messages = []
        contextChunks = []
        connectionState = .idle
        streamingText = ""
        switchRole(role)
    }

    /// Switches to an existing session by index.
    func switchToSession(at index: Int) {
        guard sessions.indices.contains(index) else { return }

        // Save current session state
        updateActiveSession()

        // Switch to new session
        activeSessionIndex = index
        let session = sessions[index]
        currentSessionID = session.id
        messages = session.messages
        switchRole(session.assignedRole)
        connectionState = .idle
        streamingText = ""

        // Update the destination session's timestamp so the UI reflects "just now"
        sessions[index].lastInteractionAt = Date()
    }

    /// Starts a new session (legacy compatibility).
    func startNewSession() {
        createNewSession(role: currentRole)
    }

    /// Deletes a session by index.
    func deleteSession(at index: Int) {
        guard sessions.indices.contains(index), sessions.count > 1 else { return }

        let sessionToDelete = sessions[index]
        Task {
            await piiScrubber.untrackSession(sessionToDelete.id)
        }

        sessions.remove(at: index)

        if activeSessionIndex >= sessions.count {
            activeSessionIndex = sessions.count - 1
        }
        if index == activeSessionIndex || activeSessionIndex >= sessions.count {
            switchToSession(at: max(0, activeSessionIndex))
        }
    }

    /// Updates the active session record with current messages.
    private func updateActiveSession() {
        guard sessions.indices.contains(activeSessionIndex) else { return }
        sessions[activeSessionIndex].messages = messages
        sessions[activeSessionIndex].lastInteractionAt = Date()
        if let firstUserMessage = messages.first(where: { $0.isUser }) {
            let title = String(firstUserMessage.content.prefix(40))
            sessions[activeSessionIndex].title = title.isEmpty ? "New Session" : title
        }
    }

    // MARK: - Screening Session Management

    /// Creates a new screening session for a given job title.
    func createScreeningSession(for jobTitle: String) -> ScreeningSession {
        let session = ScreeningSession(
            id: UUID(),
            jobTitle: jobTitle,
            createdAt: Date(),
            candidates: [],
            policyContext: [],
            auditLog: []
        )
        screeningSessions.append(session)
        return session
    }

    /// Adds policy context to an existing screening session.
    func addPolicyContext(to sessionID: UUID, references: [PolicyReference]) {
        guard let index = screeningSessions.firstIndex(where: { $0.id == sessionID }) else { return }
        screeningSessions[index].policyContext.append(contentsOf: references)
    }

    /// Adds an audit event to an existing screening session.
    func addScreeningAuditEvent(to sessionID: UUID, event: ScreeningAuditEvent) {
        guard let index = screeningSessions.firstIndex(where: { $0.id == sessionID }) else { return }
        screeningSessions[index].auditLog.append(event)
    }
}
