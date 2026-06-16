//
//  PIIScrubber.swift
//  HRBot
//

import Foundation

// MARK: - PII Map Entry

private struct PIIMapEntry: Sendable {
    let label: String
    let value: String
    let patternType: PIIPatternType

    enum PIIPatternType: String, Sendable {
        case ssn
        case email
        case phone
        case salary
        case name
    }
}

// MARK: - Volatile PII Vault (In-Memory Only)

/// Isolated actor managing an in-memory dictionary of PII mappings.
/// This dictionary is never written to disk and is completely wiped
/// immediately when the session terminates.
private actor PIIScrubberVault {
    static let shared = PIIScrubberVault()

    private var vault: [UUID: [String: PIIMapEntry]] = [:]

    func store(sessionID: UUID, entries: [String: PIIMapEntry]) async {
        if var existing = vault[sessionID] {
            existing.merge(entries) { _, new in new }
            vault[sessionID] = existing
        } else {
            vault[sessionID] = entries
        }
    }

    func retrieve(sessionID: UUID, token: String) async -> PIIMapEntry? {
        return vault[sessionID]?[token]
    }

    func clear(sessionID: UUID) async {
        vault.removeValue(forKey: sessionID)
    }

    func getAllEntries(for sessionID: UUID) async -> [String: PIIMapEntry] {
        return vault[sessionID] ?? [:]
    }
}

// MARK: - PII Scrubber Actor

/// On-device PII scrubber that intercepts text and replaces PII with tracked
/// reference codes. Uses regex pattern matching for SSN, email, phone, salary,
/// and name detection. All mappings are stored in volatile RAM only.
actor PIIScrubber {
    static let shared = PIIScrubber()

    private let vault = PIIScrubberVault.shared

    private init() {}

    /// Masks PII patterns in the given text and stores mappings in the volatile vault.
    /// Processes matches in reverse order to prevent range invalidation.
    func mask(text: String, sessionID: UUID) async -> String {
        guard !text.isEmpty else { return text }

        var maskedText = text
        var entries: [String: PIIMapEntry] = [:]

        let ssnRegex = try! NSRegularExpression(pattern: "\\b\\d{3}-\\d{2}-\\d{4}\\b", options: .caseInsensitive)
        let emailRegex = try! NSRegularExpression(pattern: "\\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}\\b", options: .caseInsensitive)
        let phoneRegex = try! NSRegularExpression(pattern: "\\b\\(?\\d{3}\\)?[-.\\s]?\\d{3}[-.\\s]?\\d{4}\\b", options: .caseInsensitive)
        let salaryRegex = try! NSRegularExpression(pattern: "\\$(\\d{1,3}(?:,\\d{3})*|\\d+)(?:\\.\\d{2})?", options: .caseInsensitive)
        let nameRegex = try! NSRegularExpression(pattern: "\\b([A-Z][a-z]{1,20})\\s([A-Z][a-z]{1,20})\\b", options: [])

        let patterns: [(type: PIIMapEntry.PIIPatternType, regex: NSRegularExpression)] = [
            (.ssn, ssnRegex),
            (.email, emailRegex),
            (.phone, phoneRegex),
            (.salary, salaryRegex),
            (.name, nameRegex)
        ]

        for (patternIndex, (patternType, regex)) in patterns.enumerated() {
            let range = NSRange(maskedText.startIndex..., in: maskedText)
            let matches = regex.matches(in: maskedText, options: [], range: range)

            // Process matches in reverse order to prevent range invalidation
            for (matchIndex, match) in matches.enumerated().reversed() {
                guard let matchRange = Range(match.range, in: maskedText) else { continue }

                let matchedText = String(maskedText[matchRange])

                // Skip very short name matches and common words
                if patternType == .name {
                    let skipWords = ["New", "The", "For", "Not", "All", "Are", "But", "Can", "Did", "Get", "Has", "Her", "His", "How", "Its", "Let", "May", "Our", "Out", "Own", "Say", "She", "Too", "Use", "Way", "Who", "Act", "Add", "Age", "Also", "Any", "Ask"]
                    let components = matchedText.components(separatedBy: " ")
                    if components.contains(where: { skipWords.contains($0) }) {
                        continue
                    }
                }

                let token = "[\(patternType.rawValue.uppercased())_REF_\(sessionID.uuidString.prefix(8))_\(patternIndex)_\(matchIndex)]"

                entries[token] = PIIMapEntry(label: token, value: matchedText, patternType: patternType)
                maskedText.replaceSubrange(matchRange, with: token)
            }
        }

        await vault.store(sessionID: sessionID, entries: entries)
        return maskedText
    }

    /// Restores original PII values from reference codes in the response text.
    /// Re-substitution occurs purely in volatile RAM.
    func unmask(text: String, sessionID: UUID) async -> String {
        var unmaskedText = text
        let entries = await vault.getAllEntries(for: sessionID)

        // Sort by token length descending to avoid partial replacements
        let sortedEntries = entries.sorted { $0.key.count > $1.key.count }
        for (token, entry) in sortedEntries {
            unmaskedText = unmaskedText.replacingOccurrences(of: token, with: entry.value)
        }

        return unmaskedText
    }

    /// Wipes all PII mappings for a session from volatile memory.
    func untrackSession(_ sessionID: UUID) async {
        await vault.clear(sessionID: sessionID)
    }
}
