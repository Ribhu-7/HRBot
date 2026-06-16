//
//  ResumeFilterShotListView.swift  (Optimised)
//  HRBot
//

import SwiftUI

// Standalone card-wrapped version of the filter list,
// used inside ResumeAnalysisCard.
struct ResumeFilterShotListView: View {
    @Binding var requirements: [JDRequirement]
    let matchScore: Double
    let onRegenerate: () -> Void

    @State private var selectedCategory: JDRequirement.RequirementCategory?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Header ────────────────────────────────────────────────────
            HStack {
                Label("Requirements", systemImage: "checklist")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)

                Spacer()

                MatchScoreBadge(score: Int(matchScore))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .overlay(alignment: .bottom) { Divider() }

            // ── Category filter ───────────────────────────────────────────
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    CategoryChip(title: "All", icon: "square.grid.2x2",
                                 isSelected: selectedCategory == nil,
                                 color: .accentColor) { selectedCategory = nil }

                    ForEach(JDRequirement.RequirementCategory.allCases, id: \.self) { cat in
                        CategoryChip(title: cat.rawValue, icon: cat.iconName,
                                     isSelected: selectedCategory == cat,
                                     color: cat.color) {
                            selectedCategory = selectedCategory == cat ? nil : cat
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }

            Divider()

            // ── List ──────────────────────────────────────────────────────
            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach($requirements.filter { req in
                        selectedCategory == nil || req.wrappedValue.category == selectedCategory
                    }) { $req in
                        RequirementItemRow(
                            requirement: $req,
                            matchStatus: evaluateMatch(for: req)
                        )
                    }
                }
                .padding(10)
            }

            // ── Summary footer ────────────────────────────────────────────
            if !requirements.isEmpty {
                MatchSummaryFooter(matched: matchedCount, total: requirements.count)
            }

            // ── Regenerate button ─────────────────────────────────────────
            HStack {
                Spacer()
                Button(action: onRegenerate) {
                    Label("Regenerate", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial)
            .overlay(alignment: .top) { Divider() }
        }
        .frame(minWidth: 240)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    // MARK: Helpers

    private var matchedCount: Int {
        requirements.filter { $0.isMatched == true }.count
    }

    private func evaluateMatch(for req: JDRequirement) -> MatchStatus {
        guard let isMatched = req.isMatched else { return .unknown }
        if isMatched { return .matched }
        if let conf = req.matchConfidence, conf > 0.5 { return .partial }
        return .unmatched
    }
}
