//
//  JDUploadView.swift
//  HRBot
//

import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct JDUploadView: View {
    @EnvironmentObject var coordinator: HRBotSessionCoordinator
    @State private var uploadState: UploadState = .idle
    @State private var manualJDText: String = ""
    @State private var selectedTemplate: JDTemplate?
    @State private var showingTemplatePicker = false
    @State private var parsedJDDocument: JDDocument?
    @State private var showingPreview = false

    let onJDCreated: (JDDocument) -> Void

    enum UploadState: Equatable {
        case idle
        case dragging
        case processing(progress: Double)
        case success(JDDocument)
        case failure(String)

        static func == (lhs: UploadState, rhs: UploadState) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.dragging, .dragging):
                return true
            case (.processing(let p1), .processing(let p2)):
                return p1 == p2
            case (.success(let d1), .success(let d2)):
                return d1.id == d2.id
            case (.failure(let e1), .failure(let e2)):
                return e1 == e2
            default:
                return false
            }
        }
    }

    private let acceptedTypes: [UTType] = [.pdf, .plainText, .rtf, UTType(filenameExtension: "docx")!]

    var body: some View {
        VStack(spacing: 16) {
            headerSection

            // Drop Zone
            DropZoneView(
                isTargeted: Binding(
                    get: { uploadState == .dragging },
                    set: { uploadState = $0 ? .dragging : .idle }
                ),
                acceptedTypes: acceptedTypes,
                onDrop: { providers in
                    Task {
                        await handleFileDrop(providers)
                    }
                    return true
                }
            )

            // Or divider
            HStack {
                Rectangle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(height: 1)
                Text("OR")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                Rectangle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(height: 1)
            }
            .padding(.vertical, 8)

            // Template Selector
            templateSelectorSection

            // Manual Entry
            manualEntrySection

            // Processing Indicator
            if case .processing(let progress) = uploadState {
                ProgressView(value: progress) {
                    Text("Processing JD: \(Int(progress * 100))%")
                        .font(.caption)
                }
                .padding(.horizontal)
            }

            // Error Display
            if case .failure(let error) = uploadState {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            // Action Buttons
            actionButtons
        }
        .padding()
        .sheet(isPresented: $showingTemplatePicker) {
            JDTemplatePickerView(selectedTemplate: $selectedTemplate)
        }
        .sheet(isPresented: $showingPreview) {
            if let jdDoc = parsedJDDocument {
                JDPreviewSheet(jdDocument: jdDoc, onConfirm: { confirmedJD in
                    if let confirmedJD = confirmedJD {
                        onJDCreated(confirmedJD)
                    }
                    showingPreview = false
                })
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Job Description", systemImage: "doc.text.fill")
                .font(.headline)
            Text("Upload, paste, or select a template to create a structured JD for screening")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var templateSelectorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Use Template")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button("Browse Templates") {
                    showingTemplatePicker = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let template = selectedTemplate {
                TemplateCard(template: template) {
                    loadTemplate(template)
                }
            }
        }
    }

    private var manualEntrySection: some View {
        DisclosureGroup("Paste JD Text") {
            TextEditor(text: $manualJDText)
                .font(.system(size: 12, design: .rounded))
                .frame(minHeight: 150)
                .scrollContentBackground(.hidden)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(NSColor.textBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                )
                .overlay(alignment: .topLeading) {
                    if manualJDText.isEmpty {
                        Text("Paste job description here...")
                            .font(.system(size: 12))
                            .foregroundStyle(.quaternary)
                            .padding(.top, 12)
                            .padding(.leading, 12)
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    private var actionButtons: some View {
        HStack {
            Spacer()

            if case .success = uploadState {
                Button("Preview & Edit JD") {
                    showingPreview = true
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            } else if !manualJDText.isEmpty || selectedTemplate != nil {
                Button("Analyze & Create JD") {
                    Task { await processManualOrTemplateJD() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(uploadState == .processing(progress: 0))
            }
        }
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) async -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) ||
               provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) ||
               provider.hasItemConformingToTypeIdentifier(UTType.rtf.identifier) ||
               provider.hasItemConformingToTypeIdentifier("com.microsoft.word.docx") {

                uploadState = .processing(progress: 0.1)

                do {
                    let url: URL = try await withCheckedThrowingContinuation { continuation in
                        provider.loadFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, error in
                            if let error = error {
                                continuation.resume(throwing: error)
                            } else if let url = url {
                                let tempURL = FileManager.default.temporaryDirectory
                                    .appendingPathComponent(UUID().uuidString)
                                    .appendingPathExtension(url.pathExtension)
                                try? FileManager.default.removeItem(at: tempURL)
                                try? FileManager.default.copyItem(at: url, to: tempURL)
                                continuation.resume(returning: tempURL)
                            } else {
                                continuation.resume(throwing: URLError(.badURL))
                            }
                        }
                    }

                    await processJDFile(url)
                    return true
                } catch {
                    uploadState = .failure("File processing failed: \(error.localizedDescription)")
                    return false
                }
            }
        }
        return false
    }

    private func processJDFile(_ url: URL) async {
        uploadState = .processing(progress: 0.2)

        // Extract text based on file type
        let extractedText: String
        if url.pathExtension.lowercased() == "pdf" {
            extractedText = await extractTextFromPDF(url)
        } else {
            extractedText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        }

        uploadState = .processing(progress: 0.5)

        // Scrub PII
        let maskedText = await PIIScrubber.shared.mask(text: extractedText, sessionID: coordinator.currentSessionID)

        uploadState = .processing(progress: 0.7)

        // Analyze with JDFeatureAnalyzer
        let structuredJD = await JDFeatureAnalyzer.analyze(jobDescription: maskedText)

        uploadState = .processing(progress: 0.9)

        // Create JDDocument
        let jdDoc = JDDocument(
            title: structuredJD.roleTitle.isEmpty ? "Untitled Position" : structuredJD.roleTitle,
            department: structuredJD.workEnvironment.rawValue,
            source: .fileUpload(url),
            rawText: maskedText,
            structuredJD: JobDescription(
                id: UUID(),
                title: structuredJD.roleTitle,
                department: structuredJD.workEnvironment.rawValue,
                responsibilities: structuredJD.keyResponsibilities.map {
                    JobDescription.JDItem(id: UUID(), text: $0, priority: .critical, keywords: [], category: "Responsibilities")
                },
                requiredSkills: structuredJD.requiredSkills.map {
                    JobDescription.JDItem(id: UUID(), text: $0.skill, priority: $0.isRequired ? .critical : .important, keywords: [], category: "Skills")
                },
                preferredQualifications: [],
                companyContext: structuredJD.growthIndicators.map {
                    JobDescription.JDItem(id: UUID(), text: $0, priority: .niceToHave, keywords: [], category: "Growth")
                },
                sourceDocument: maskedText
            )
        )

        parsedJDDocument = jdDoc
        uploadState = .success(jdDoc)
    }

    private func extractTextFromPDF(_ url: URL) async -> String {
        guard let doc = PDFDocument(url: url) else { return "" }
        var text = ""
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i), let pageText = page.string {
                text += pageText + "\n\n"
            }
        }
        return text
    }

    private func loadTemplate(_ template: JDTemplate) {
        manualJDText = template.content
        selectedTemplate = template
    }

    private func processManualOrTemplateJD() async {
        let text = manualJDText.isEmpty ? (selectedTemplate?.content ?? "") : manualJDText
        guard !text.isEmpty else { return }

        uploadState = .processing(progress: 0.3)

        let maskedText = await PIIScrubber.shared.mask(text: text, sessionID: coordinator.currentSessionID)
        let structuredJD = await JDFeatureAnalyzer.analyze(jobDescription: maskedText)

        let jdDoc = JDDocument(
            title: structuredJD.roleTitle.isEmpty ? "Untitled Position" : structuredJD.roleTitle,
            department: structuredJD.workEnvironment.rawValue,
            source: manualJDText.isEmpty ? .template(selectedTemplate?.name ?? "Custom") : .manualEntry,
            rawText: maskedText,
            structuredJD: JobDescription(
                id: UUID(),
                title: structuredJD.roleTitle,
                department: structuredJD.workEnvironment.rawValue,
                responsibilities: structuredJD.keyResponsibilities.map {
                    JobDescription.JDItem(id: UUID(), text: $0, priority: .critical, keywords: [], category: "Responsibilities")
                },
                requiredSkills: structuredJD.requiredSkills.map {
                    JobDescription.JDItem(id: UUID(), text: $0.skill, priority: $0.isRequired ? .critical : .important, keywords: [], category: "Skills")
                },
                preferredQualifications: [],
                companyContext: structuredJD.growthIndicators.map {
                    JobDescription.JDItem(id: UUID(), text: $0, priority: .niceToHave, keywords: [], category: "Growth")
                },
                sourceDocument: maskedText
            )
        )

        parsedJDDocument = jdDoc
        uploadState = .success(jdDoc)
    }
}

// MARK: - Supporting Views

struct DropZoneView: View {
    @Binding var isTargeted: Bool
    let acceptedTypes: [UTType]
    let onDrop: ([NSItemProvider]) -> Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8]))
                .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary.opacity(0.3))
                .animation(.easeInOut(duration: 0.2), value: isTargeted)

            RoundedRectangle(cornerRadius: 12)
                .fill(isTargeted ? Color.accentColor.opacity(0.08) : Color.clear)
                .animation(.easeInOut(duration: 0.2), value: isTargeted)

            VStack(spacing: 12) {
                Image(systemName: isTargeted ? "arrow.down.doc.fill" : "doc.badge.plus")
                    .font(.system(size: 36))
                    .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary)

                Text(isTargeted ? "Drop JD file here" : "Drag & Drop Job Description")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isTargeted ? Color.accentColor : Color.primary)

                Text("PDF, TXT, RTF, DOCX")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(24)
        }
        .frame(minHeight: 140)
        .onDrop(of: acceptedTypes.map(\.identifier), isTargeted: $isTargeted, perform: onDrop)
    }
}

struct TemplateCard: View {
    let template: JDTemplate
    let onLoad: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(template.name)
                    .font(.subheadline.weight(.semibold))
                Text(template.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Use", action: onLoad)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

struct JDTemplate: Identifiable {
    let id = UUID()
    let name: String
    let description: String
    let category: String
    let content: String
}

struct JDTemplatePickerView: View {
    @Binding var selectedTemplate: JDTemplate?
    @Environment(\.dismiss) var dismiss

    let templates: [JDTemplate] = [
        JDTemplate(name: "Software Engineer", description: "Full-stack development role", category: "Engineering", content: "We are seeking a Software Engineer..."),
        JDTemplate(name: "HR Generalist", description: "General HR operations role", category: "HR", content: "HR Generalist responsible for..."),
        JDTemplate(name: "Compliance Officer", description: "Regulatory compliance focus", category: "Compliance", content: "Compliance Officer to ensure..."),
        JDTemplate(name: "Data Analyst", description: "Analytics and reporting role", category: "Analytics", content: "Data Analyst to drive insights..."),
        JDTemplate(name: "Project Manager", description: "Project delivery and coordination", category: "Operations", content: "Project Manager to lead...")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Select JD Template")
                    .font(.headline)
                Spacer()
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()
            .overlay(alignment: .bottom) { Divider() }

            List(templates) { template in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.name).font(.subheadline.weight(.medium))
                        Text(template.category).font(.caption).foregroundStyle(.secondary)
                        Text(template.description).font(.caption).foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Button("Select") {
                        selectedTemplate = template
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.vertical, 4)
            }
        }
        .frame(width: 450, height: 400)
    }
}

struct JDPreviewSheet: View {
    @State var jdDocument: JDDocument
    let onConfirm: (JDDocument?) -> Void
    @Environment(\.dismiss) var dismiss
    @State private var isEditing = false

    init(jdDocument: JDDocument, onConfirm: @escaping (JDDocument?) -> Void) {
        self._jdDocument = State(initialValue: jdDocument)
        self.onConfirm = onConfirm
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("JD Preview")
                    .font(.title2.weight(.bold))
                Spacer()
                Button("Cancel") { onConfirm(nil) }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()
            .overlay(alignment: .bottom) { Divider() }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text(jdDocument.title)
                            .font(.title2.weight(.bold))
                        Text(jdDocument.department)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Label("Version \(jdDocument.version)", systemImage: "number")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }

                    Divider()

                    // Responsibilities
                    if !jdDocument.structuredJD.responsibilities.isEmpty {
                        JDSectionView(title: "Responsibilities", items: jdDocument.structuredJD.responsibilities)
                    }

                    // Skills
                    if !jdDocument.structuredJD.requiredSkills.isEmpty {
                        JDSectionView(title: "Required Skills", items: jdDocument.structuredJD.requiredSkills)
                    }

                    // Preferred
                    if !jdDocument.structuredJD.preferredQualifications.isEmpty {
                        JDSectionView(title: "Preferred Qualifications", items: jdDocument.structuredJD.preferredQualifications)
                    }

                    // Company Context
                    if !jdDocument.structuredJD.companyContext.isEmpty {
                        JDSectionView(title: "Company Context", items: jdDocument.structuredJD.companyContext)
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button("Edit") { isEditing = true }
                    .buttonStyle(.bordered)
                Button("Confirm & Use") { onConfirm(jdDocument) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 500, height: 500)
        .sheet(isPresented: $isEditing) {
            JDEditView(jdDocument: $jdDocument)
        }
    }
}

struct JDSectionView: View {
    let title: String
    let items: [JobDescription.JDItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)

            ForEach(items) { item in
                HStack(alignment: .top, spacing: 8) {
                    Circle()
                        .fill(priorityColor(item.priority))
                        .frame(width: 6, height: 6)
                        .padding(.top, 5)
                    Text(item.text)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Spacer()
                }
            }
        }
    }

    private func priorityColor(_ priority: JobDescription.JDItem.Priority) -> Color {
        switch priority {
        case .critical: return .red
        case .important: return .orange
        case .niceToHave: return .blue
        }
    }
}
