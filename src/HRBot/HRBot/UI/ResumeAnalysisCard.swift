//
//  ResumeAnalysisCard.swift  (Optimised)
//  HRBot
//

import SwiftUI

struct ResumeAnalysisCard: View {
    let jobDescription: JobDescription
    let resume: ResumeDocument
    @Binding var requirements: [JDRequirement]
    let attachments: [MessageAttachment]
    let matchScore: Double
    let onRegenerateAnalysis: () -> Void
    let onReanalyzeJD: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Card header ────────────────────────────────────────────────
            HStack(spacing: 10) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accentColor)

                Text("Resume Analysis")
                    .font(.system(size: 15, weight: .bold))

                Spacer()

                // Overall match score
                MatchScoreBadge(score: Int(matchScore))

                Button(action: onRegenerateAnalysis) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Divider() }

            // ── Three-column layout ────────────────────────────────────────
            HStack(alignment: .top, spacing: 10) {
                ResumeFilterShotListView(
                    requirements: $requirements,
                    matchScore: matchScore,
                    onRegenerate: onRegenerateAnalysis
                )
                .frame(minWidth: 220, maxWidth: 280)

                ResumeDisplayView(resume: resume, attachments: attachments)
                    .frame(minWidth: 260, maxWidth: .infinity)

                JDFeatureAnalysisView(
                    jobDescription: jobDescription,
                    onReanalyze: onReanalyzeJD
                )
                .frame(minWidth: 220, maxWidth: 280)
            }
            .padding(10)
        }
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 3)
    }
}

// MARK: - Card Header (reusable)

struct CardHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(title)
                .font(.system(size: 14, weight: .bold))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Divider() }
    }
}
