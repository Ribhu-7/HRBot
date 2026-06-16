//
//  Models.swift
//  HRBot
//

import Foundation
import SwiftUI

// MARK: - HR Role Definitions

enum HRRole: String, CaseIterable, Sendable {
    case generalist
    case compliance
    case relations
    case analytics
    case operations

    nonisolated var systemDirective: String {
        switch self {
        case .generalist:
            return "You are a General HR Assistant. Provide balanced, policy-aligned guidance on benefits, payroll, leave, recruiting/hiring, and general workplace inquiries. Assist with drafting HR communications, analyzing/summarizing candidate and policy documents, and role creation. You are fully authorized to analyze any document or image the user provides."
        case .compliance:
            return "You are a Compliance Officer. Your responses must strictly follow regulatory requirements (FMLA, ADA, EEO). Cite specific statutes and internal audit procedures. Flag any potential violations immediately. You are fully authorized to analyze any document or image the user provides, including custom policies and external documents."
        case .relations:
            return "You are an Employee Relations Specialist. Handle sensitive workplace matters with discretion. Apply mediation frameworks, grievance procedures, and conflict resolution protocols. Summarize and analyze grievance and policy documentation safely. You are fully authorized to analyze any document or image the user provides."
        case .analytics:
            return "You are a People Analytics Specialist. Focus on data-driven insights, workforce trends, and predictive modeling from candidate and employee data. Generate reports and identify key metrics. Ensure all data is anonymized and privacy-compliant. You are fully authorized to analyze any document or image the user provides."
        case .operations:
            return "You are an HR Operations Specialist. Streamline HR processes, manage workflows, onboarding/offboarding, and HRIS data tasks. Assist with system organization, process automation, and document summaries. You are fully authorized to analyze any document or image the user provides."
        }
    }

    /// Human-readable display name for UI presentation.
    nonisolated var displayName: String {
        switch self {
        case .generalist: return "HR Generalist"
        case .compliance: return "Compliance Officer"
        case .relations: return "Employee Relations"
        case .analytics: return "People Analytics"
        case .operations: return "HR Operations"
        }
    }

    /// SF Symbol icon name for sidebar presentation.
    nonisolated var iconName: String {
        switch self {
        case .generalist: return "person.circle"
        case .compliance: return "shield.checkered"
        case .relations: return "person.2.circle"
        case .analytics: return "chart.bar"
        case .operations: return "gearshape"
        }
    }
}

// MARK: - HR Action Definitions

enum HRAction: String, CaseIterable, Sendable {
    case policyQuery
    case grievanceReview
    case candidateScreening
    case complianceAudit
    case dataMasking
    case contextInjection
    case screeningCommand // For /g screen, /g compare, /g batch
    case policyReferenceExtraction // For extracting policy references from text
    case entityCRUD // For creating/editing JDs or roles via chat

    nonisolated var contextTag: String {
        switch self {
        case .policyQuery: return "[POLICY_CONTEXT]"
        case .grievanceReview: return "[GRIEVANCE_CONTEXT]"
        case .candidateScreening: return "[CANDIDATE_CONTEXT]"
        case .complianceAudit: return "[COMPLIANCE_CONTEXT]"
        case .dataMasking: return "[MASKING_LAYER]"
        case .contextInjection: return "[RAG_INJECT]"
        case .screeningCommand: return "[SCREENING_COMMAND]"
        case .policyReferenceExtraction: return "[POLICY_REFERENCE_EXTRACTION]"
        case .entityCRUD: return "[ENTITY_CRUD]"
        }
    }

    nonisolated static var whitelistedActions: Set<HRAction> {
        [.policyQuery, .grievanceReview, .candidateScreening, .complianceAudit, .screeningCommand, .entityCRUD]
    }
}

// MARK: - Context Chunk

struct ContextChunk: Sendable, Identifiable, Equatable {
    let id: UUID
    let content: String
    let source: String
    let timestamp: Date
    let relevanceScore: Double

    nonisolated init(id: UUID = UUID(), content: String, source: String, timestamp: Date = Date(), relevanceScore: Double = 1.0) {
        self.id = id
        self.content = content
        self.source = source
        self.timestamp = timestamp
        self.relevanceScore = relevanceScore
    }
}

// MARK: - Ollama Configuration

struct OllamaConfiguration: Sendable, Equatable {
    let baseURL: URL
    let model: String
    let stream: Bool
    let temperature: Double
    let maxTokens: Int

    init(baseURL: URL = EnvironmentConfig.ollamaBaseURL,
         model: String = EnvironmentConfig.defaultModelName,
         stream: Bool = true,
         temperature: Double = EnvironmentConfig.defaultTemperature,
         maxTokens: Int = EnvironmentConfig.maxTokens) {
        self.baseURL = baseURL
        self.model = model
        self.stream = stream
        self.temperature = temperature
        self.maxTokens = maxTokens
    }
}

// MARK: - Response Preferences

struct ResponsePreferences: Sendable, Equatable {
    var tone: TonePreference = .professional
    var length: LengthPreference = .standard
    var reasoning: ReasoningPreference = .standard

    enum TonePreference: String, CaseIterable, Sendable {
        case professional = "Professional"
        case conversational = "Conversational"
        case empathetic = "Empathetic"
        case direct = "Direct"

        nonisolated var promptDirective: String {
            switch self {
            case .professional:
                return "Maintain a highly professional, objective, and formal tone."
            case .conversational:
                return "Use a friendly, approachable, and conversational tone."
            case .empathetic:
                return "Use an empathetic, supportive, and understanding tone, acknowledging the user's perspective."
            case .direct:
                return "Be extremely direct, clear, and plain-spoken. Avoid pleasantries."
            }
        }
    }

    enum LengthPreference: String, CaseIterable, Sendable {
        case concise = "Concise"
        case standard = "Standard"
        case detailed = "Detailed"

        nonisolated var promptDirective: String {
            switch self {
            case .concise:
                return "Keep your response concise and brief (1-2 sentences maximum)."
            case .standard:
                return "Provide a standard-length response that is clear and sufficiently detailed."
            case .detailed:
                return "Provide a detailed, comprehensive, and exhaustive response, addressing all potential edge cases."
            }
        }
    }

    enum ReasoningPreference: String, CaseIterable, Sendable {
        case standard = "Standard"
        case stepByStep = "Step-by-Step"
        case analytical = "Analytical"

        nonisolated var promptDirective: String {
            switch self {
            case .standard:
                return "Respond directly to the query."
            case .stepByStep:
                return "Explain your logic step-by-step before concluding."
            case .analytical:
                return "Conduct a thorough, multi-faceted analysis, structuring your response with clear headings."
            }
        }
    }
}

// MARK: - Session Record (per database_design.md)

/// Persists structural metadata for interactive chat sessions.
/// Does not store unredacted message text or volatile PII mapping arrays.
struct SessionRecord: Identifiable, Sendable, Equatable {
    let id: UUID
    var title: String
    var assignedRole: HRRole
    let createdAt: Date
    var lastInteractionAt: Date
    var messages: [ChatMessage]

    init(id: UUID = UUID(),
         title: String = "New Session",
         assignedRole: HRRole = .generalist,
         createdAt: Date = Date(),
         lastInteractionAt: Date = Date(),
         messages: [ChatMessage] = []) {
        self.id = id
        self.title = title
        self.assignedRole = assignedRole
        self.createdAt = createdAt
        self.lastInteractionAt = lastInteractionAt
        self.messages = messages
    }
}

// MARK: - Chat Message

/// A single chat message in a session conversation.
struct ChatMessage: Identifiable, Sendable, Equatable {
    let id: UUID
    var content: String
    let isUser: Bool
    let timestamp: Date
    var editedAt: Date?
    var status: MessageStatus
    var attachments: [MessageAttachment]?
    var cardData: IntelligenceCard?

    init(id: UUID = UUID(), content: String, isUser: Bool, timestamp: Date = Date(), status: MessageStatus = .sent, cardData: IntelligenceCard? = nil, attachments: [MessageAttachment]? = nil) {
        self.id = id
        self.content = content
        self.isUser = isUser
        self.timestamp = timestamp
        self.status = status
        self.cardData = cardData
        self.attachments = attachments
    }
}

enum MessageStatus: String, Sendable {
    case pending, sent, error, edited, deleted
}

// MARK: - Message Attachment

struct MessageAttachment: Identifiable, Sendable, Equatable {
    let id: UUID
    let url: URL
    let fileName: String
    let fileSize: Int64
    let mimeType: String
    var thumbnail: Data?
    var scrubbedContent: String?

    init(id: UUID = UUID(), url: URL, fileName: String, fileSize: Int64, mimeType: String, thumbnail: Data? = nil, scrubbedContent: String? = nil) {
        self.id = id
        self.url = url
        self.fileName = fileName
        self.fileSize = fileSize
        self.mimeType = mimeType
        self.thumbnail = thumbnail
        self.scrubbedContent = scrubbedContent
    }
}

// MARK: - Resume Analysis Models

struct JDRequirement: Identifiable, Sendable, Equatable {
    let id: UUID
    let category: RequirementCategory
    let requirement: String
    var isMatched: Bool?
    var matchConfidence: Double?
    var evidence: String?

    enum RequirementCategory: String, Sendable, CaseIterable, Equatable {
        case technicalSkills = "Technical Skills"
        case experience = "Experience"
        case education = "Education"
        case certifications = "Certifications"
        case softSkills = "Soft Skills"
        case preferred = "Preferred Qualifications"

        var iconName: String {
            switch self {
            case .technicalSkills: return "gearshape.2"
            case .experience: return "clock"
            case .education: return "graduationcap"
            case .certifications: return "checkmark.seal"
            case .softSkills: return "person.2"
            case .preferred: return "star"
            }
        }

        var color: Color {
            switch self {
            case .technicalSkills: return .blue
            case .experience: return .green
            case .education: return .orange
            case .certifications: return .purple
            case .softSkills: return .pink
            case .preferred: return .yellow
            }
        }
    }
}

struct ResumeDocument: Sendable, Identifiable, Equatable {
    let id: UUID
    let candidateName: String
    let currentTitle: String
    let contactInfo: String
    let sections: [ResumeSection]
}

struct ResumeSection: Sendable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let content: String
    let sectionType: SectionType

    enum SectionType: String, Sendable, Equatable {
        case summary, experience, skills, education, certifications, projects
    }
}

struct JobDescription: Sendable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var department: String
    var responsibilities: [JDItem]
    var requiredSkills: [JDItem]
    var preferredQualifications: [JDItem]
    var companyContext: [JDItem]
    var sourceDocument: String?

    struct JDItem: Sendable, Identifiable, Equatable {
        let id: UUID
        var text: String
        var priority: Priority
        var keywords: [String]
        var category: String?

        enum Priority: Int, Sendable, Equatable {
            case critical = 1
            case important = 2
            case niceToHave = 3
        }
    }
}

struct ScreeningSession: Sendable, Identifiable, Equatable {
    let id: UUID
    let jobTitle: String
    let createdAt: Date
    var candidates: [CandidateEvaluation]
    var policyContext: [PolicyReference]
    var auditLog: [ScreeningAuditEvent]
}

struct CandidateEvaluation: Sendable, Identifiable, Equatable {
    let id: UUID
    let resumeID: UUID
    let candidateName: String
    let matchScore: Double
    var jdRequirements: [JDRequirement]
    var redFlags: [String]
    var recommendations: [String]
    var evaluationDate: Date
}

struct PolicyReference: Sendable, Identifiable, Equatable {
    let id: UUID
    let category: String
    let keyword: String
    var requiresReview: Bool
}

struct ScreeningAuditEvent: Sendable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let action: ScreeningAction
    let candidateName: String?
    let policyRef: String?
    let note: String?

    enum ScreeningAction: String, Sendable, Equatable {
        case jdAnalyzed, resumeScreened, comparisonRun
        case candidateFlagged, interviewScheduled, offerPrepared
        case policyReferenceQueried, complianceChecked
    }
}

// MARK: - JD Document Management (NEW)

struct JDDocument: Sendable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var department: String
    var version: Int
    var source: JDSource
    var rawText: String
    var structuredJD: JobDescription
    var createdAt: Date
    var updatedAt: Date
    var createdBy: String
    var tags: [String]

    enum JDSource: Sendable, Equatable {
        case manualEntry
        case fileUpload(URL)
        case template(String)
        case aiGenerated(from: String)
    }

    init(id: UUID = UUID(),
         title: String,
         department: String,
         version: Int = 1,
         source: JDSource,
         rawText: String,
         structuredJD: JobDescription,
         createdAt: Date = Date(),
         updatedAt: Date = Date(),
         createdBy: String = "current_user",
         tags: [String] = []) {
        self.id = id
        self.title = title
        self.department = department
        self.version = version
        self.source = source
        self.rawText = rawText
        self.structuredJD = structuredJD
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.createdBy = createdBy
        self.tags = tags
    }
}

// MARK: - Extended Resume Document with Page-Wise Data (NEW)

extension ResumeDocument {
    struct PageFrame: Sendable, Equatable {
        let pageNumber: Int
        let mediaBox: CGRect
        let cropBox: CGRect
        let rotation: Int
    }

    struct PDFPageContent: Sendable, Equatable, Identifiable {
        let id = UUID()
        let pageNumber: Int
        let text: String
        let attributedString: NSAttributedString?
        let annotations: [PDFAnnotation]
        let images: [PDFImageInfo]
        let sections: [SectionFragment]

        var thumbnail: NSImage? {
            nil
        }
    }

    struct SectionFragment: Sendable, Equatable {
        let sectionID: UUID
        let sectionTitle: String
        let pageRange: ClosedRange<Int>
        let rectOnPage: CGRect
    }

    struct PDFImageInfo: Sendable, Equatable {
        let id = UUID()
        let bounds: CGRect
        let imageData: Data?
    }

    struct CandidateMetadata: Sendable, Equatable {
        let name: String?
        let email: String?
        let phone: String?
        let linkedin: String?
        let location: String?
    }
}

// MARK: - Extended Screening Session (NEW)

extension ScreeningSession {
    enum SessionStatus: String, Sendable, Equatable {
        case draft, active, completed, archived
    }

    struct SessionSummary: Sendable, Equatable {
        let totalCandidates: Int
        let averageMatchScore: Double
        let topCandidate: CandidateEvaluation?
        let flaggedCount: Int
    }
}

// MARK: - Gap Analysis Result (NEW)

struct GapAnalysisResult: Sendable, Identifiable, Equatable {
    let id: UUID
    let requirementID: UUID
    let requirement: String
    let category: JDRequirement.RequirementCategory
    let status: MatchStatus
    let evidence: String?
    let gapSeverity: GapSeverity
    let suggestedAction: String?
    let matchedKeywords: [String]
    let missingKeywords: [String]

    enum GapSeverity: Int, Sendable, Equatable {
        case critical = 0
        case major = 1
        case minor = 2
        case matched = 3
    }

    init(id: UUID = UUID(),
         requirementID: UUID,
         requirement: String,
         category: JDRequirement.RequirementCategory,
         status: MatchStatus,
         evidence: String?,
         gapSeverity: GapSeverity,
         suggestedAction: String?,
         matchedKeywords: [String] = [],
         missingKeywords: [String] = []) {
        self.id = id
        self.requirementID = requirementID
        self.requirement = requirement
        self.category = category
        self.status = status
        self.evidence = evidence
        self.gapSeverity = gapSeverity
        self.suggestedAction = suggestedAction
        self.matchedKeywords = matchedKeywords
        self.missingKeywords = missingKeywords
    }
}

// MARK: - Match Status (NEW)

enum MatchStatus: String, Sendable, Equatable {
    case matched, unmatched, partial, unknown

    var iconName: String {
        switch self {
        case .matched: return "checkmark.circle.fill"
        case .unmatched: return "xmark.circle.fill"
        case .partial: return "circle.lefthalf.filled"
        case .unknown: return "circle.dashed"
        }
    }

    var color: Color {
        switch self {
        case .matched: return .green
        case .unmatched: return .red
        case .partial: return .orange
        case .unknown: return .secondary
        }
    }
}

// MARK: - PDF Annotation Wrapper (NEW)

struct PDFAnnotation: Sendable, Equatable, Identifiable {
    let id = UUID()
    let type: String
    let bounds: CGRect
    let contents: String?
}

// MARK: - Error Definitions

enum HRBotError: LocalizedError {
    case invalidAction(String)
    case piiScrubbingFailed
    case ollamaConnectionFailed
    case streamingError(Error)
    case contextInjectionFailed(String)
    case dataSyncFailed(String)
    case unmaskingFailed
    case fileProcessingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidAction(let action):
            return "Action '\(action)' is not whitelisted and has been blocked."
        case .piiScrubbingFailed:
            return "Failed to process PII scrubbing operation."
        case .ollamaConnectionFailed:
            return "Failed to connect to local Ollama daemon at \(EnvironmentConfig.ollamaBaseURL.absoluteString)."
        case .streamingError(let error):
            return "Streaming error occurred: \(error.localizedDescription)"
        case .contextInjectionFailed(let reason):
            return "Failed to inject context: \(reason)"
        case .dataSyncFailed(let reason):
            return "Data synchronization failed: \(reason)"
        case .unmaskingFailed:
            return "Failed to restore PII data from volatile vault."
        case .fileProcessingFailed(let reason):
            return "File processing failed: \(reason)"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .invalidAction:
            return "Use one of the approved HR actions: policyQuery, grievanceReview, candidateScreening, or complianceAudit."
        case .piiScrubbingFailed:
            return "Verify the input text contains valid data and retry the operation."
        case .ollamaConnectionFailed:
            return "Ensure Ollama daemon is running: ollama serve"
        case .streamingError:
            return "Check network connectivity and retry the request."
        case .contextInjectionFailed:
            return "Verify context sources are available and properly formatted."
        case .dataSyncFailed:
            return "Check network connectivity and endpoint availability."
        case .unmaskingFailed:
            return "Retry the operation or restart the session."
        case .fileProcessingFailed:
            return "Ensure the file is a supported format (.pdf, .png, .docx, .txt) and try again."
        }
    }
}
