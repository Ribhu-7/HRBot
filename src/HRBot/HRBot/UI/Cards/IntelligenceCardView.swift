//
//  IntelligenceCardView.swift
//  HRBot
//

import SwiftUI

struct IntelligenceCardView: View {
    let card: IntelligenceCard
    @State private var expandedSections: Set<UUID> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeaderView(card: card)

            ForEach(card.sections) { section in
                CardSectionView(
                    section: section,
                    isExpanded: Binding(
                        get: { expandedSections.contains(section.id) },
                        set: { newValue in
                            if newValue { expandedSections.insert(section.id) } else { expandedSections.remove(section.id) }
                        }
                    )
                )
            }

            CardActionsView(actions: card.actions)
        }
        .modifier(GlassCardModifier(roleColor: card.role.primaryColor))
        .cornerRadius(16)
    }
}

struct CardHeaderView: View {
    let card: IntelligenceCard

    var body: some View {
        HStack {
            Image(systemName: card.type.iconName)
                .font(.title2)
                .foregroundStyle(card.role.primaryColor)
            Text(card.type.displayName)
                .font(.title2)
                .fontWeight(.bold)
            Spacer()
            // Add actions like Copy, Export, etc.
            ForEach(card.actions.filter { $0.actionType == .copy || $0.actionType == .export }) { action in
                Button(action: {}) {
                    Image(systemName: action.systemImage)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal)
        .padding(.top)
    }
}

struct CardSectionView: View {
    let section: IntelligenceCard.CardSection
    @Binding var isExpanded: Bool

    var body: some View {
        DisclosureGroup(
            isExpanded: $isExpanded,
            content: {
                Text(section.content)
                    .font(.body)
                    .padding(.horizontal)
                    .padding(.bottom)
            },
            label: {
                HStack {
                    Text(section.title)
                        .font(.headline)
                    Spacer()
                    if section.priority == .critical {
                        Text("CRITICAL")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.2))
                            .cornerRadius(4)
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
        )
    }
}

struct CardActionsView: View {
    let actions: [IntelligenceCard.CardAction]

    var body: some View {
        HStack {
            ForEach(actions.filter { $0.actionType != .copy && $0.actionType != .export }) { action in
                Button(action: {}) {
                    Label(action.label, systemImage: action.systemImage)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
}

struct GlassCardModifier: ViewModifier {
    let roleColor: Color

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(NSColor.controlBackgroundColor).opacity(0.7))
                    .blur(radius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
            )
            .overlay(
                Rectangle()
                    .frame(width: 3)
                    .foregroundStyle(roleColor),
                alignment: .leading
            )
    }
}

// MARK: - Helper Extensions for HRRole and CardType

extension HRRole {
    var primaryColor: Color {
        switch self {
        case .generalist: return Color(red: 0.0, green: 0.4, blue: 1.0)
        case .compliance: return Color(red: 0.0, green: 0.67, blue: 0.27)
        case .relations: return Color(red: 1.0, green: 0.42, blue: 0.0)
        case .analytics: return Color(red: 0.53, green: 0.27, blue: 1.0)
        case .operations: return Color(red: 0.0, green: 0.8, blue: 0.67)
        }
    }
}

extension IntelligenceCard.CardType {
    var displayName: String {
        switch self {
        case .policyAnswer: return "Policy Answer"
        case .procedureGuide: return "Procedure Guide"
        case .benefitsSummary: return "Benefits Summary"
        case .faq: return "FAQ"
        case .auditFinding: return "Audit Finding"
        case .regulatoryCitation: return "Regulatory Citation"
        case .riskAssessment: return "Risk Assessment"
        case .checklist: return "Checklist"
        case .mediationPlan: return "Mediation Plan"
        case .grievanceAnalysis: return "Grievance Analysis"
        case .confidentialNote: return "Confidential Note"
        case .escalationPath: return "Escalation Path"
        case .resumeAnalysis: return "Resume Analysis"
        case .metric: return "Metric Card"
        case .trendAnalysis: return "Trend Analysis"
        case .cohortComparison: return "Cohort Comparison"
        case .predictiveInsight: return "Predictive Insight"
        case .workflow: return "Workflow Card"
        case .taskQueue: return "Task Queue"
        case .systemStatus: return "System Status"
        case .bulkAction: return "Bulk Action"
        }
    }

    var iconName: String {
        switch self {
        case .policyAnswer: return "book.closed.fill"
        case .procedureGuide: return "list.bullet.rectangle"
        case .benefitsSummary: return "heart.text.square.fill"
        case .faq: return "questionmark.circle.fill"
        case .auditFinding: return "checkmark.shield.fill"
        case .regulatoryCitation: return "scroll.fill"
        case .riskAssessment: return "exclamationmark.triangle.fill"
        case .checklist: return "checklist"
        case .mediationPlan: return "handshake.fill"
        case .grievanceAnalysis: return "person.crop.circle.badge.exclamationmark.fill"
        case .confidentialNote: return "lock.fill"
        case .escalationPath: return "arrow.up.right.and.arrow.down.left.rectangle.fill"
        case .resumeAnalysis: return "person.text.rectangle.fill"
        case .metric: return "chart.bar.fill"
        case .trendAnalysis: return "chart.line.uptrend.rectangle.fill"
        case .cohortComparison: return "person.3.fill"
        case .predictiveInsight: return "lightbulb.fill"
        case .workflow: return "arrow.triangle.branch"
        case .taskQueue: return "checklist.checked"
        case .systemStatus: return "desktopcomputer"
        case .bulkAction: return "square.stack.3d.up.fill"
        }
    }
}

struct IntelligenceCardView_Previews: PreviewProvider {
    static var previews: some View {
        IntelligenceCardView(card: IntelligenceCard(
            id: UUID(),
            type: .resumeAnalysis,
            role: .operations,
            sections: [
                IntelligenceCard.CardSection(id: UUID(), title: "Summary", content: "Candidate is a strong match for the Senior iOS Developer role.", sectionType: .summary, isExpanded: true, priority: .critical),
                IntelligenceCard.CardSection(id: UUID(), title: "Skills Alignment", content: "Proficient in Swift, SwiftUI, and Combine. Lacks experience in cloud deployment.", sectionType: .skillAlignment, isExpanded: false, priority: .high),
                IntelligenceCard.CardSection(id: UUID(), title: "Red Flags", content: "Employment gap of 8 months in 2023.", sectionType: .redFlags, isExpanded: true, priority: .critical)
            ],
            actions: [
                IntelligenceCard.CardAction(id: UUID(), label: "Export", systemImage: "square.and.arrow.up", actionType: .export),
                IntelligenceCard.CardAction(id: UUID(), label: "Schedule Interview", systemImage: "calendar.badge.plus", actionType: .viewDetails)
            ],
            metadata: IntelligenceCard.CardMetadata(timestamp: Date(), confidenceScore: 0.85)
        ))
        .frame(width: 600)
        .padding()
        .previewLayout(.sizeThatFits)
    }
}
