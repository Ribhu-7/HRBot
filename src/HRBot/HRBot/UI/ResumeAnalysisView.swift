//
//  ResumeAnalysisView.swift  (Optimised)
//  HRBot
//

import SwiftUI
import PDFKit

// MARK: - Design Tokens

private enum Token {
    static let panelRadius: CGFloat  = 12
    static let sectionRadius: CGFloat = 8
    static let panelBG      = Color(NSColor.controlBackgroundColor)
    static let subtleBorder = Color.primary.opacity(0.07)
    static let chipBG       = Color.secondary.opacity(0.10)
    static let accentAlpha  = Color.accentColor.opacity(0.12)
}

// MARK: - Resume Analysis View

struct ResumeAnalysisView: View {
    @EnvironmentObject private var coordinator: HRBotSessionCoordinator

    @State private var jobDescription: String = ""
    @State private var candidateResume: String = ""
    @State private var resumeFileURL: URL?
    @State private var isResumeDropTargeted = false

    @State private var filterShotList: [JDRequirement] = []
    @State private var jdFeatureAnalysis: JDFeatureAnalysis?
    @State private var matchScore: Int  = 0
    @State private var isAnalyzing: Bool = false
    @State private var selectedJDID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            // ── Status bar ──────────────────────────────────────────────────
            TelemetryBannerView(
                state: coordinator.connectionState,
                velocity: coordinator.processingVelocity,
                privacyShield: coordinator.privacyShieldState,
                isConnected: coordinator.ollamaConnected
            )

            Divider()

            // ── Saved JD picker bar ──────────────────────────────────────────
            if !coordinator.activeJDs.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "briefcase.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text("Saved JDs:")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)

                    Picker("", selection: $selectedJDID) {
                        Text("Select a JD…")
                            .tag(nil as UUID?)
                        ForEach(coordinator.activeJDs) { jd in
                            Text("\(jd.title) — \(jd.department)")
                                .tag(jd.id as UUID?)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 320)

                    Spacer()

                    Text("\(coordinator.activeJDs.count) JD(s) saved")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color(NSColor.controlBackgroundColor))

                Divider()
            }

            // ── Three-panel workspace ────────────────────────────────────────
            HSplitView {
                ResumeFilterPanel(filterShotList: $filterShotList)
                    .frame(minWidth: 260, maxWidth: 300)

                ResumeDisplayPanel(
                    resumeContent: $candidateResume,
                    isDropTargeted: $isResumeDropTargeted,
                    fileURL: $resumeFileURL
                )
                .frame(minWidth: 320)

                JDFeatureAnalysisPanel(analysis: $jdFeatureAnalysis)
                    .frame(minWidth: 260, maxWidth: 300)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            // ── JD input bar ─────────────────────────────────────────────────
            JDInputPanel(
                jobDescription: $jobDescription,
                isAnalyzing: $isAnalyzing,
                matchScore: matchScore,
                onAnalyze: { Task { await performAnalysis() } }
            )
        }
        .background(Color(NSColor.windowBackgroundColor))
        .navigationTitle("Candidate Screening")
        .toolbar {
            ToolbarItem(placement: .principal) {
                RoleBadge(role: coordinator.currentRole)
            }
        }
        .onAppear {
            // Auto-select the first JD if none is selected and we have saved JDs
            if selectedJDID == nil, let firstJD = coordinator.activeJDs.first {
                selectedJDID = firstJD.id
                loadJDIntoAnalysis(firstJD)
            }
        }
        .onChange(of: selectedJDID) { _, newValue in
            guard let id = newValue,
                  let jd = coordinator.activeJDs.first(where: { $0.id == id }) else { return }
            loadJDIntoAnalysis(jd)
        }
    }

    // MARK: Analysis Pipeline

    private func performAnalysis() async {
        guard !jobDescription.isEmpty else { return }
        isAnalyzing = true
        await generateFilterShotList()
        await generateJDFeatureAnalysis()
        await calculateMatchScore()
        isAnalyzing = false
    }

    private func generateFilterShotList() async {
        // If we have a selected JD, extract requirements from its structured data
        if let id = selectedJDID,
           let jd = coordinator.activeJDs.first(where: { $0.id == id }) {
            filterShotList = jdRequirementsFromDocument(jd)
        } else {
            filterShotList = JDRequirementExtractor.extract(from: jobDescription)
        }
    }

    private func generateJDFeatureAnalysis() async {
        jdFeatureAnalysis = await JDFeatureAnalyzer.analyze(jobDescription: jobDescription)
    }

    private func calculateMatchScore() async {
        matchScore = await MatchCalculator.score(resume: candidateResume, requirements: filterShotList)
    }

    /// Loads a saved JDDocument into the analysis panels.
    private func loadJDIntoAnalysis(_ jd: JDDocument) {
        // Build a textual representation from the structured JD
        var text = "Title: \(jd.structuredJD.title)\nDepartment: \(jd.structuredJD.department)\n\n"
        if !jd.structuredJD.responsibilities.isEmpty {
            text += "Responsibilities:\n"
            for item in jd.structuredJD.responsibilities {
                text += "- \(item.text)\n"
            }
        }
        if !jd.structuredJD.requiredSkills.isEmpty {
            text += "\nRequired Skills:\n"
            for item in jd.structuredJD.requiredSkills {
                text += "- \(item.text)\n"
            }
        }
        if !jd.structuredJD.preferredQualifications.isEmpty {
            text += "\nPreferred Qualifications:\n"
            for item in jd.structuredJD.preferredQualifications {
                text += "- \(item.text)\n"
            }
        }
        jobDescription = text
        // Auto-populate filters from the structured JD
        filterShotList = jdRequirementsFromDocument(jd)
        // Trigger full analysis
        Task { await performAnalysis() }
    }

    /// Converts a JDDocument's structured data into JDRequirements for the filter list.
    private func jdRequirementsFromDocument(_ jd: JDDocument) -> [JDRequirement] {
        var reqs: [JDRequirement] = []
        for item in jd.structuredJD.requiredSkills {
            reqs.append(JDRequirement(
                id: UUID(),
                category: .technicalSkills,
                requirement: item.text,
                isMatched: nil
            ))
        }
        for item in jd.structuredJD.responsibilities {
            reqs.append(JDRequirement(
                id: UUID(),
                category: .experience,
                requirement: item.text,
                isMatched: nil
            ))
        }
        for item in jd.structuredJD.preferredQualifications {
            reqs.append(JDRequirement(
                id: UUID(),
                category: .preferred,
                requirement: item.text,
                isMatched: nil
            ))
        }
        // Also run text-based extraction for anything not covered
        let textExtracted = JDRequirementExtractor.extract(from: jd.rawText)
        for req in textExtracted {
            if !reqs.contains(where: { $0.requirement.lowercased() == req.requirement.lowercased() }) {
                reqs.append(req)
            }
        }
        return reqs
    }
}

// MARK: - JD Feature Analysis Model

struct JDFeatureAnalysis {
    let roleTitle: String
    let seniorityLevel: Seniority
    let keyResponsibilities: [String]
    let requiredSkills: [SkillMatch]
    let softSkills: [String]
    let workEnvironment: WorkEnvironment
    let growthIndicators: [String]

    enum Seniority: String {
        case entry = "Entry", mid = "Mid-Level", senior = "Senior", lead = "Lead/Principal"
        var iconName: String {
            switch self {
            case .entry:  return "person"
            case .mid:    return "person.fill"
            case .senior: return "person.badge.shield.checkmark"
            case .lead:   return "star.fill"
            }
        }
        var color: Color {
            switch self {
            case .entry:  return .blue
            case .mid:    return .teal
            case .senior: return .orange
            case .lead:   return .purple
            }
        }
    }

    enum WorkEnvironment: String {
        case remote = "Remote", hybrid = "Hybrid", onsite = "On-site", flexible = "Flexible"
        var iconName: String {
            switch self {
            case .remote:   return "house.fill"
            case .hybrid:   return "arrow.triangle.2.circlepath"
            case .onsite:   return "building.2.fill"
            case .flexible: return "clock.arrow.2.circlepath"
            }
        }
    }

    struct SkillMatch: Identifiable {
        let id = UUID()
        let skill: String
        let isRequired: Bool
        let yearsExperience: Int?
    }
}

// MARK: - ① Resume Filter Panel (Left)

struct ResumeFilterPanel: View {
    @Binding var filterShotList: [JDRequirement]
    @State private var selectedCategory: JDRequirement.RequirementCategory?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Panel header
            PanelHeader(title: "JD Filter Shot List", icon: "checklist") {
                HStack(spacing: 6) {
                    Text("\(filterShotList.count)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(filterShotList.isEmpty ? Color.secondary : Color.accentColor, in: Capsule())

                    Button(action: {}) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Refresh requirements")
                }
            }

            // Category chips — scrollable horizontally
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    CategoryChip(
                        title: "All",
                        icon: "square.grid.2x2",
                        isSelected: selectedCategory == nil,
                        color: .accentColor
                    ) { selectedCategory = nil }

                    ForEach(JDRequirement.RequirementCategory.allCases, id: \.self) { cat in
                        CategoryChip(
                            title: cat.rawValue,
                            icon: cat.iconName,
                            isSelected: selectedCategory == cat,
                            color: cat.color
                        ) { selectedCategory = selectedCategory == cat ? nil : cat }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .fixedSize(horizontal: false, vertical: true)

            Divider()

            // Requirements list — scrollable vertically
            if filteredRequirements.isEmpty {
                PanelEmptyState(
                    icon: "text.badge.checkmark",
                    message: filterShotList.isEmpty
                        ? "Analyze a job description\nto generate requirements"
                        : "No requirements in this category"
                )
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredRequirements) { req in
                            RequirementItemRowStatic(
                                requirement: req,
                                matchStatus: evaluateMatch(for: req)
                            )
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }

            // Match summary footer
            if !filterShotList.isEmpty {
                MatchSummaryFooter(
                    matched: matchedCount,
                    total: filterShotList.count
                )
            }
        }
        .background(Token.panelBG)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Token.subtleBorder)
                .frame(width: 1)
        }
    }

    private var filteredRequirements: [JDRequirement] {
        guard let cat = selectedCategory else { return filterShotList }
        return filterShotList.filter { $0.category == cat }
    }

    private var matchedCount: Int {
        filterShotList.filter { $0.isMatched == true }.count
    }

    private func evaluateMatch(for req: JDRequirement) -> MatchStatus {
        guard let isMatched = req.isMatched else { return .unknown }
        if isMatched { return .matched }
        if let conf = req.matchConfidence, conf > 0.5 { return .partial }
        return .unmatched
    }
}

/// Non-binding requirement row (read-only) for use in ScrollView
struct RequirementItemRowStatic: View {
    let requirement: JDRequirement
    let matchStatus: MatchStatus

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: requirement.category.iconName)
                .font(.system(size: 11))
                .foregroundStyle(requirement.category.color)
                .frame(width: 18, height: 18)
                .background(requirement.category.color.opacity(0.10), in: RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 3) {
                Text(requirement.requirement)
                    .font(.caption.weight(.medium))
                    .lineLimit(2)

                if let ev = requirement.evidence {
                    Text(ev)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: matchStatus.iconName)
                .font(.system(size: 12))
                .foregroundStyle(matchStatus.color)
        }
        .padding(8)
        .background(Token.panelBG, in: RoundedRectangle(cornerRadius: Token.sectionRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Token.sectionRadius)
                .strokeBorder(Token.subtleBorder, lineWidth: 1)
        )
    }
}

// MARK: - ② Resume Display Panel (Centre)

struct ResumeDisplayPanel: View {
    @Binding var resumeContent: String
    @Binding var isDropTargeted: Bool
    @Binding var fileURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader(title: "Candidate Resume", icon: "doc.text") {
                if fileURL != nil {
                    Button("Clear") {
                        resumeContent = ""
                        fileURL = nil
                    }
                    .font(.caption)
                    .controlSize(.mini)
                    .buttonStyle(.bordered)
                }
            }

            ZStack {
                // Editable text layer
                TextEditor(text: $resumeContent)
                    .font(.system(size: 12.5, design: .rounded))
                    .scrollContentBackground(.hidden)
                    .padding(12)

                // Drop / empty state overlay
                if resumeContent.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "doc.text")
                            .font(.system(size: 40))
                            .foregroundStyle(isDropTargeted ? Color.accentColor : Color.secondary)
                            .animation(.spring(duration: 0.25), value: isDropTargeted)

                        Text(isDropTargeted ? "Drop to load resume" : "Drop file or paste content")
                            .font(.subheadline)
                            .foregroundStyle(isDropTargeted ? Color.accentColor : Color.secondary)

                        Text("Supports .pdf · .docx · .txt · .md")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .allowsHitTesting(false)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: Token.panelRadius)
                    .fill(isDropTargeted ? Token.accentAlpha : Color.clear)
                    .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Token.panelRadius)
                    .strokeBorder(
                        isDropTargeted ? Color.accentColor : Color.clear,
                        style: StrokeStyle(lineWidth: 1.5, dash: [6])
                    )
                    .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
            )
            .padding(10)
        }
        .background(Token.panelBG)
    }
}

// MARK: - ③ JD Feature Analysis Panel (Right)

struct JDFeatureAnalysisPanel: View {
    @Binding var analysis: JDFeatureAnalysis?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader(title: "JD Analysis", icon: "doc.text.magnifyingglass") {
                if analysis != nil {
                    Button(action: exportAnalysis) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Export analysis")
                }
            }

            ScrollView {
                if let a = analysis {
                    VStack(alignment: .leading, spacing: 14) {
                        // ── Role overview ──────────────────────────────────
                        AnalysisSection(title: "Role Overview", icon: "briefcase.fill") {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(a.roleTitle.isEmpty ? "Untitled Position" : a.roleTitle)
                                    .font(.subheadline.weight(.semibold))

                                HStack(spacing: 8) {
                                    TagPill(
                                        label: a.seniorityLevel.rawValue,
                                        icon: a.seniorityLevel.iconName,
                                        color: a.seniorityLevel.color
                                    )
                                    TagPill(
                                        label: a.workEnvironment.rawValue,
                                        icon: a.workEnvironment.iconName,
                                        color: .secondary
                                    )
                                }
                            }
                        }

                        // ── Responsibilities ───────────────────────────────
                        AnalysisSection(title: "Key Responsibilities", icon: "list.bullet.rectangle.fill") {
                            VStack(alignment: .leading, spacing: 5) {
                                ForEach(a.keyResponsibilities, id: \.self) { item in
                                    HStack(alignment: .top, spacing: 7) {
                                        Circle()
                                            .fill(Color.accentColor)
                                            .frame(width: 4, height: 4)
                                            .padding(.top, 5)
                                        Text(item)
                                            .font(.caption)
                                            .foregroundStyle(.primary.opacity(0.85))
                                    }
                                }
                            }
                        }

                        // ── Skills matrix ──────────────────────────────────
                        AnalysisSection(title: "Skills Matrix", icon: "chart.bar.fill") {
                            VStack(spacing: 9) {
                                ForEach(a.requiredSkills) { skill in
                                    SkillBar(skill: skill)
                                }
                            }
                        }

                        // ── Soft skills ────────────────────────────────────
                        AnalysisSection(title: "Soft Skills", icon: "person.2.fill") {
                            FlowLayout(spacing: 5) {
                                ForEach(a.softSkills, id: \.self) { skill in
                                    Text(skill)
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Token.chipBG, in: RoundedRectangle(cornerRadius: 4))
                                }
                            }
                        }

                        // ── Growth ─────────────────────────────────────────
                        if !a.growthIndicators.isEmpty {
                            AnalysisSection(title: "Growth Signals", icon: "arrow.up.forward.circle.fill") {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(a.growthIndicators, id: \.self) { item in
                                        Label(item, systemImage: "arrow.up.right")
                                            .font(.caption)
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                } else {
                    PanelEmptyState(
                        icon: "doc.text.magnifyingglass",
                        message: "Paste a job description\nbelow and tap Analyze"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(Token.panelBG)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Token.subtleBorder)
                .frame(width: 1)
        }
    }

    private func exportAnalysis() {}
}

// MARK: - JD Input Bar

struct JDInputPanel: View {
    @Binding var jobDescription: String
    @Binding var isAnalyzing: Bool
    let matchScore: Int
    let onAnalyze: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 10) {
                // JD text input
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $jobDescription)
                        .font(.system(size: 12, design: .rounded))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 56, maxHeight: 110)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: Token.sectionRadius)
                                .fill(Color(NSColor.textBackgroundColor))
                                .overlay(
                                    RoundedRectangle(cornerRadius: Token.sectionRadius)
                                        .strokeBorder(Token.subtleBorder, lineWidth: 1)
                                )
                        )

                    if jobDescription.isEmpty {
                        Text("Paste job description here…")
                            .font(.system(size: 12))
                            .foregroundStyle(.quaternary)
                            .padding(.top, 14)
                            .padding(.leading, 14)
                            .allowsHitTesting(false)
                    }
                }

                // Action column
                VStack(alignment: .trailing, spacing: 6) {
                    // Match score badge (shows after analysis)
                    if matchScore > 0 {
                        MatchScoreBadge(score: matchScore)
                    }

                    Button(action: onAnalyze) {
                        HStack(spacing: 5) {
                            if isAnalyzing {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            Text(isAnalyzing ? "Analyzing…" : "Analyze")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(jobDescription.isEmpty || isAnalyzing
                                      ? Color.secondary.opacity(0.15)
                                      : Color.accentColor)
                        )
                        .foregroundStyle((jobDescription.isEmpty || isAnalyzing) ? Color.secondary : Color.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(jobDescription.isEmpty || isAnalyzing)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
}

// MARK: - Shared Panel Components

/// Consistent panel header bar
struct PanelHeader<Trailing: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            trailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Token.panelBG)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }
}

/// Reusable empty state
struct PanelEmptyState: View {
    let icon: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundStyle(.quaternary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

/// Match summary at bottom of filter panel
struct MatchSummaryFooter: View {
    let matched: Int
    let total: Int

    private var ratio: Double { total > 0 ? Double(matched) / Double(total) : 0 }
    private var tint: Color { ratio >= 0.8 ? .green : ratio >= 0.5 ? .orange : .red }

    var body: some View {
        VStack(spacing: 6) {
            Divider()
            HStack {
                Text("Match Summary")
                    .font(.caption.weight(.medium))
                Spacer()
                Text("\(matched) / \(total)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)

            ProgressView(value: Double(matched), total: Double(total))
                .tint(tint)
                .padding(.horizontal, 12)
        }
        .padding(.vertical, 8)
        .background(.regularMaterial)
    }
}

/// Small coloured tag pill
struct TagPill: View {
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        Label(label, systemImage: icon)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(color)
    }
}

/// Category filter chip
struct CategoryChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2)
                Text(title).font(.caption.weight(.medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? color.opacity(0.18) : Token.chipBG)
            )
            .foregroundStyle(isSelected ? color : Color.secondary)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isSelected ? color.opacity(0.4) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Match score circle badge in JD input bar
struct MatchScoreBadge: View {
    let score: Int
    private var color: Color { score >= 80 ? .green : score >= 50 ? .orange : .red }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .trim(from: 0, to: Double(score) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 16, height: 16)
            Text("\(score)%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Requirement row (used in filter panel list)
struct RequirementItemRow: View {
    @Binding var requirement: JDRequirement
    let matchStatus: MatchStatus

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Category icon
            Image(systemName: requirement.category.iconName)
                .font(.system(size: 11))
                .foregroundStyle(requirement.category.color)
                .frame(width: 18, height: 18)
                .background(requirement.category.color.opacity(0.10), in: RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 3) {
                Text(requirement.requirement)
                    .font(.caption.weight(.medium))
                    .lineLimit(2)

                if let ev = requirement.evidence {
                    Text(ev)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: matchStatus.iconName)
                .font(.system(size: 12))
                .foregroundStyle(matchStatus.color)
        }
        .padding(8)
        .background(Token.panelBG, in: RoundedRectangle(cornerRadius: Token.sectionRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Token.sectionRadius)
                .strokeBorder(Token.subtleBorder, lineWidth: 1)
        )
    }
}

/// Analysis section with icon + title header
struct AnalysisSection<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .kerning(0.4)
            }

            content
                .padding(.leading, 2)
        }
        .padding(10)
        .background(Token.chipBG, in: RoundedRectangle(cornerRadius: Token.sectionRadius))
    }
}

/// Skill experience bar
struct SkillBar: View {
    let skill: JDFeatureAnalysis.SkillMatch

    var body: some View {
        HStack(spacing: 8) {
            // Required dot
            Circle()
                .fill(skill.isRequired ? Color.accentColor : Color.secondary.opacity(0.4))
                .frame(width: 5, height: 5)

            Text(skill.skill)
                .font(.caption)
                .frame(minWidth: 70, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.12))
                        .frame(height: 5)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(skill.isRequired ? Color.accentColor : Color.secondary.opacity(0.5))
                        .frame(width: geo.size.width * min(Double(skill.yearsExperience ?? 0) / 10, 1), height: 5)
                }
            }
            .frame(height: 5)

            if let yrs = skill.yearsExperience {
                Text("\(yrs)y")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(width: 22, alignment: .trailing)
            }
        }
    }
}

/// Role badge for toolbar
struct RoleBadge: View {
    let role: HRRole

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: role.iconName)
                .font(.caption2)
            Text(role.displayName)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(roleColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
        .foregroundStyle(roleColor)
    }

    private var roleColor: Color {
        switch role {
        case .generalist:  return .blue
        case .compliance:  return .green
        case .relations:   return .orange
        case .analytics:   return .purple
        case .operations:  return .teal
        }
    }
}

// MARK: - FlowLayout (wrapping HStack)

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x + s.width > maxW, x > 0 { y += rowH + spacing; x = 0; rowH = 0 }
            rowH = max(rowH, s.height)
            x += s.width + spacing
        }
        return CGSize(width: maxW, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxW = bounds.width
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { y += rowH + spacing; x = bounds.minX; rowH = 0 }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            rowH = max(rowH, s.height)
            x += s.width + spacing
        }
        _ = maxW // suppress warning
    }
}

// MARK: - Helper Services (unchanged logic)

// MARK: - Helper Services (unchanged logic)

enum JDRequirementExtractor {
    static func extract(from text: String) -> [JDRequirement] {
        var requirements: [JDRequirement] = []
        let normalized = text.lowercased()

        let skillPatterns = ["experience with", "proficient in", "knowledge of", "skills:", "competencies:"]
        for pattern in skillPatterns {
            if let range = normalized.range(of: pattern) {
                let extracted = String(text[range.upperBound...]).prefix(50)
                    .trimmingCharacters(in: .punctuationCharacters)
                requirements.append(JDRequirement(id: UUID(), category: .technicalSkills, requirement: String(extracted), isMatched: nil))
            }
        }

        if normalized.contains("bachelor") || normalized.contains("degree") {
            requirements.append(JDRequirement(id: UUID(), category: .education, requirement: extractEducation(text), isMatched: nil))
        }

        for pattern in ["certified", "certification", "aws", "pmp", "shrm"] {
            if normalized.contains(pattern) {
                requirements.append(JDRequirement(id: UUID(), category: .certifications, requirement: pattern.capitalized, isMatched: nil))
            }
        }
        return requirements
    }

    private static func extractEducation(_ text: String) -> String {
        let l = text.lowercased()
        if l.contains("master") { return "Master's Degree" }
        if l.contains("bachelor") { return "Bachelor's Degree" }
        return "Relevant Degree"
    }
}

actor JDFeatureAnalyzer {
    static func analyze(jobDescription: String) async -> JDFeatureAnalysis {
        JDFeatureAnalysis(
            roleTitle: extractRoleTitle(jobDescription),
            seniorityLevel: detectSeniority(jobDescription),
            keyResponsibilities: extractResponsibilities(jobDescription),
            requiredSkills: extractSkills(jobDescription),
            softSkills: ["Communication", "Problem Solving", "Teamwork"],
            workEnvironment: .hybrid,
            growthIndicators: ["Leadership opportunities", "Career advancement"]
        )
    }
    private static func extractRoleTitle(_ text: String) -> String { "Software Engineer" }
    private static func detectSeniority(_ text: String) -> JDFeatureAnalysis.Seniority {
        let l = text.lowercased()
        if l.contains("senior") || l.contains("lead") { return .senior }
        if l.contains("junior") || l.contains("entry") { return .entry }
        if l.contains("principal") || l.contains("staff") { return .lead }
        return .mid
    }
    private static func extractResponsibilities(_ text: String) -> [String] {
        ["Design and implement software solutions", "Collaborate with cross-functional teams", "Code review and mentoring"]
    }
    private static func extractSkills(_ text: String) -> [JDFeatureAnalysis.SkillMatch] {
        [
            .init(skill: "Swift", isRequired: true, yearsExperience: 3),
            .init(skill: "Python", isRequired: true, yearsExperience: 2),
            .init(skill: "AWS", isRequired: false, yearsExperience: 1)
        ]
    }
}

enum MatchCalculator {
    static func score(resume: String, requirements: [JDRequirement]) async -> Int {
        guard !resume.isEmpty else { return 0 }
        let matched = requirements.filter { resume.lowercased().contains($0.requirement.lowercased()) }.count
        return requirements.isEmpty ? 0 : min(Int(Double(matched) / Double(requirements.count) * 100), 100)
    }
}
