//
//  RACEngine.swift
//  HRBot
//

import Foundation

/// RAC (Role, Action, Context) Middleware Engine.
/// Enforces strict corporate policy boundaries, standardized tone normalization,
/// and action classification for all user prompts.
actor RACEngine {
    private var role: HRRole
    private let piiScrubber: PIIScrubber

    init(role: HRRole, piiScrubber: PIIScrubber = .shared) {
        self.role = role
        self.piiScrubber = piiScrubber
    }

    /// Updates the active role for the RAC engine session.
    func updateRole(_ newRole: HRRole) {
        self.role = newRole
    }

    /// Returns the currently active role.
    func currentRole() -> HRRole {
        return role
    }

    func classifyAndValidateAction(from input: String) async -> Result<HRAction, HRBotError> {
        let normalizedInput = input.lowercased()

        // Check for slash commands first
        if normalizedInput.hasPrefix("/g screen") ||
           normalizedInput.hasPrefix("/g compare") ||
           normalizedInput.hasPrefix("/g batch") {
            return .success(.screeningCommand)
        }

        let actionKeywords: [HRAction: [String]] = [
            .entityCRUD: ["create role", "new role", "add role", "create job", "new job", "add job", "create jd", "new jd"],
            .policyQuery: ["policy", "benefit", "payroll", "leave", "vacation", "sick", "handbook", "guideline", "procedure", "rule", "help", "general", "question", "how", "what", "tell me"],
            .grievanceReview: ["grievance", "complaint", "conflict", "mediation", "issue", "dispute", "harassment", "misconduct", "workplace", "hostile"],
            .candidateScreening: ["candidate", "resume", "portfolio", "screening", "interview", "hire", "recruit", "talent", "applicant", "job"],
            .complianceAudit: ["compliance", "audit", "regulation", "statute", "violation", "fmla", "ada", "eeo", "legal", "law"]
        ]

        for (action, keywords) in actionKeywords {
            if keywords.contains(where: { normalizedInput.contains($0) }) {
                if !HRAction.whitelistedActions.contains(action) {
                    return .failure(.invalidAction(action.rawValue))
                }
                return .success(action)
            }
        }

        // Fallback to default policyQuery action for unrecognized inputs
        return .success(.policyQuery)
    }

    /// Assembles a complete structured prompt payload with system directives,
    /// action context tags, RAG context chunks, and PII-masked user input.
    func assembleStructuredPayload(userInput: String,
                                   sessionID: UUID,
                                   action: HRAction,
                                   contextChunks: [ContextChunk] = [],
                                   preferences: ResponsePreferences) async throws -> String {
        let maskedInput = await piiScrubber.mask(text: userInput, sessionID: sessionID)

        let contextPrefix: String
        if contextChunks.isEmpty {
            contextPrefix = ""
        } else {
            contextPrefix = "\nRelevant Context:\n" + contextChunks
                .prefix(5)
                .map { "[\($0.source)]: \($0.content)" }
                .joined(separator: "\n")
        }

        let preferenceDirectives = """
        Response Guidelines:
        - Tone: \(preferences.tone.promptDirective)
        - Length: \(preferences.length.promptDirective)
        - Reasoning: \(preferences.reasoning.promptDirective)
        """

        let scopeDirective = """
        Scope Enforcement:
        - Act only within your designated HR role parameters.
        - You are fully authorized to assist with all HR inquiries, recruiting/hiring tasks, candidate evaluations, drafting/writing workplace emails/communications, policy clarifications, and summarizing corporate/candidate files and documents.
        - If the user explicitly provides context (such as uploading an image, dropping a file, or attaching a document), you MUST analyze that context and answer the user's questions about it, even if it falls outside standard HR policies.
        - If the query is completely unrelated to HR, workplace matters, or corporate policies (and no file context is provided), respond ONLY with: "This query is outside my authorized scope. Please redirect to the appropriate department."
        """

        let payload = """
        \(role.systemDirective)

        \(preferenceDirectives)

        \(scopeDirective)

        \(action.contextTag)
        \(contextPrefix)

        User Query: \(maskedInput)
        """

        return payload
    }

    /// Extracts policy references from the given text based on the current role's patterns.
    func extractPolicyReferences(text: String) async -> [PolicyReference] {
        let normalizedText = text.lowercased()
        var references: [PolicyReference] = []

        // Define policy patterns based on role
        let policyPatterns: [String: [String]]
        switch role {
        case .compliance:
            policyPatterns = [
                "FMLA": ["fmla", "family medical leave act"],
                "ADA": ["ada", "americans with disabilities act"],
                "EEO": ["eeo", "equal employment opportunity"],
                "OSHA": ["osha", "occupational safety and health administration"],
                "GDPR": ["gdpr", "general data protection regulation"],
                "HIPAA": ["hipaa", "health insurance portability and accountability act"]
            ]
        case .generalist, .relations, .analytics, .operations:
            policyPatterns = [
                "Compensation": ["salary", "pay", "compensation", "wage", "equity", "bonus"],
                "Benefits": ["benefits", "health insurance", "401k", "retirement", "dental", "vision"],
                "Leave": ["leave", "vacation", "pto", "sick leave", "bereavement"],
                "Conduct": ["conduct", "harassment", "discrimination", "ethics", "code of conduct"],
                "Remote Work": ["remote", "work from home", "hybrid", "telecommute"]
            ]
        }

        for (category, keywords) in policyPatterns {
            for keyword in keywords {
                if normalizedText.contains(keyword) {
                    references.append(PolicyReference(
                        id: UUID(),
                        category: category,
                        keyword: keyword,
                        requiresReview: role == .compliance
                    ))
                    break // Only add one reference per category
                }
            }
        }
        return references
    }
}
