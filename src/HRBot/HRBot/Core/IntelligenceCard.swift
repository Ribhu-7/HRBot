//
//  IntelligenceCard.swift
//  HRBot
//

import Foundation
import SwiftUI

// MARK: - Intelligence Card

struct IntelligenceCard: Identifiable, Sendable, Equatable {
    let id: UUID
    let type: CardType
    let role: HRRole
    var sections: [CardSection]
    var actions: [CardAction]
    var metadata: CardMetadata

    enum CardType: String, Sendable, Equatable {
        // Generalist cards
        case policyAnswer, procedureGuide, benefitsSummary, faq
        // Compliance cards
        case auditFinding, regulatoryCitation, riskAssessment, checklist
        // Relations cards
        case mediationPlan, grievanceAnalysis, confidentialNote, escalationPath, resumeAnalysis
        // Analytics cards
        case metric, trendAnalysis, cohortComparison, predictiveInsight
        // Operations cards
        case workflow, taskQueue, systemStatus, bulkAction
    }

    struct CardSection: Identifiable, Sendable, Equatable {
        let id: UUID
        let title: String
        let content: String
        let sectionType: SectionType
        var isExpanded: Bool
        var priority: Priority

        enum SectionType: String, Sendable, Equatable {
            case summary, actionItems, legalBasis, riskFlags, sources, technical
            case matchScore, skillAlignment, experienceVerify, redFlags, recommendations
        }

        enum Priority: Int, Sendable, Equatable {
            case critical = 1
            case high = 2
            case medium = 3
            case low = 4
        }
    }

    struct CardAction: Identifiable, Sendable, Equatable {
        let id: UUID
        let label: String
        let systemImage: String
        let actionType: ActionType

        enum ActionType: String, Sendable, Equatable {
            case copy, export, share, bookmark, save, regenerate, viewDetails
        }
    }

    struct CardMetadata: Sendable, Equatable {
        let timestamp: Date
        var confidenceScore: Double?
        var sourceReferences: [String]?
    }
}
