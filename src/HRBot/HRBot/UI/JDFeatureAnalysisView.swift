//
//  JDFeatureAnalysisView.swift  (Optimised)
//  HRBot
//

import SwiftUI

// Standalone card version used inside ResumeAnalysisCard.
struct JDFeatureAnalysisView: View {
    let jobDescription: JobDescription
    let onReanalyze: () -> Void

    @State private var expandedResponsibilities      = true
    @State private var expandedRequiredSkills        = true
    @State private var expandedPreferredQualifications = false
    @State private var expandedCompanyContext        = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Job header ─────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 3) {
                Text(jobDescription.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.accentColor)

                HStack(spacing: 5) {
                    Image(systemName: "building.2")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(jobDescription.department)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Divider() }

            // ── Disclosure sections ────────────────────────────────────────
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    JDDisclosureSection(
                        title: "Core Responsibilities",
                        icon: "list.bullet.rectangle.fill",
                        count: jobDescription.responsibilities.count,
                        isExpanded: $expandedResponsibilities
                    ) {
                        ForEach(jobDescription.responsibilities) { JDListItemView(item: $0) }
                    }

                    JDDisclosureSection(
                        title: "Required Skills",
                        icon: "checkmark.seal.fill",
                        count: jobDescription.requiredSkills.count,
                        isExpanded: $expandedRequiredSkills
                    ) {
                        ForEach(jobDescription.requiredSkills) { JDListItemView(item: $0) }
                    }

                    JDDisclosureSection(
                        title: "Preferred Qualifications",
                        icon: "star.fill",
                        count: jobDescription.preferredQualifications.count,
                        isExpanded: $expandedPreferredQualifications
                    ) {
                        ForEach(jobDescription.preferredQualifications) { JDListItemView(item: $0) }
                    }

                    JDDisclosureSection(
                        title: "Company Context",
                        icon: "building.columns.fill",
                        count: jobDescription.companyContext.count,
                        isExpanded: $expandedCompanyContext
                    ) {
                        ForEach(jobDescription.companyContext) { JDListItemView(item: $0) }
                    }
                }
                .padding(10)
            }

            // ── Actions ────────────────────────────────────────────────────
            HStack(spacing: 8) {
                Button(action: {}) {
                    Label("View Full JD", systemImage: "doc.text")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(action: onReanalyze) {
                    Label("Re-analyze", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial)
            .overlay(alignment: .top) { Divider() }
        }
        .frame(minWidth: 280)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

// MARK: - Disclosure Section

private struct JDDisclosureSection<Content: View>: View {
    let title: String
    let icon: String
    let count: Int
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header row (tap to toggle)
            Button(action: { withAnimation(.spring(duration: 0.25)) { isExpanded.toggle() } }) {
                HStack(spacing: 7) {
                    Image(systemName: icon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 16)

                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.10), in: Capsule())

                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .animation(.spring(duration: 0.25), value: isExpanded)
                }
                .contentShape(.rect)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
            }
            .buttonStyle(.plain)

            // Expandable content
            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    content
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(Color.secondary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.primary.opacity(0.05), lineWidth: 1)
        )
    }
}

// MARK: - JD List Item

struct JDListItemView: View {
    let item: JobDescription.JDItem

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Priority dot
            Circle()
                .fill(priorityColor)
                .frame(width: 6, height: 6)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.text)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.primary.opacity(0.85))
                    .lineSpacing(2)

                if !item.keywords.isEmpty {
                    // Keyword tags
                    HStack(spacing: 4) {
                        ForEach(item.keywords.prefix(4), id: \.self) { kw in
                            Text(kw)
                                .font(.system(size: 9, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.08),
                                            in: RoundedRectangle(cornerRadius: 3))
                                .foregroundStyle(Color.accentColor.opacity(0.8))
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            // Priority badge
            Text(item.priority == .critical ? "Required" : "Preferred")
                .font(.system(size: 9, weight: .medium))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    item.priority == .critical
                        ? Color.red.opacity(0.12)
                        : Color.secondary.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 3)
                )
                .foregroundStyle(item.priority == .critical ? .red : .secondary)
        }
        .padding(.vertical, 3)
    }

    private var priorityColor: Color {
        switch item.priority {
        case .critical:   return .red
        case .important:  return .orange
        case .niceToHave: return .blue
        }
    }
}
