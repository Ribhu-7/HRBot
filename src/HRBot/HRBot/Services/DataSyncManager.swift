//
//  DataSyncManager.swift
//  HRBot
//

import Foundation
import CryptoKit

/// Manages synchronization of corporate context data from internal REST APIs.
/// Uses SHA-256 delta hashing to avoid re-indexing unchanged entries.
actor DataSyncManager {
    static let shared = DataSyncManager()

    private let session: URLSession
    private let fileManager: FileManager
    private let sandboxContainerURL: URL

    /// Local hash cache for delta comparison (stores hash strings, not raw data).
    private var hashCache: [String: String] = [:]

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = true
        self.session = URLSession(configuration: configuration)
        self.fileManager = .default

        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        sandboxContainerURL = appSupportURL.appendingPathComponent("com.hrbot.architecture").appendingPathComponent("Data")
    }

    /// Ensures the sandbox container directory exists.
    func ensureSandboxContainer() async throws {
        try fileManager.createDirectory(at: sandboxContainerURL, withIntermediateDirectories: true, attributes: nil)
    }

    /// Computes SHA-256 hash of the given data, returning a hex string.
    nonisolated func computeSHA256(for data: Data) -> String {
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    /// Syncs context data from a remote endpoint using delta comparison.
    /// Only processes data when the content has changed (SHA-256 fingerprint mismatch).
    func syncDelta(from endpoint: URL, localCacheKey: String) async throws -> [ContextChunk] {
        let (data, _) = try await session.data(from: endpoint)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw HRBotError.dataSyncFailed("Invalid JSON response")
        }

        let fingerprint = computeSHA256(for: data)

        // Compare fingerprint strings directly (not re-hashing stored data)
        if let existingHash = hashCache[localCacheKey], existingHash == fingerprint {
            return []  // Data unchanged, skip re-indexing
        }

        // Store the new fingerprint
        hashCache[localCacheKey] = fingerprint

        // Also persist to disk for cross-session recovery
        let hashFileURL = sandboxContainerURL.appendingPathComponent("\(localCacheKey).hash")
        try? fingerprint.data(using: .utf8)?.write(to: hashFileURL)

        guard let records = json["records"] as? [[String: Any]] else {
            return []
        }

        let chunks: [ContextChunk] = records.compactMap { record in
            guard let content = record["content"] as? String,
                  let source = record["source"] as? String else {
                return nil
            }
            return ContextChunk(id: UUID(), content: content, source: source, timestamp: Date(), relevanceScore: 1.0)
        }

        return chunks
    }

    /// Searches context chunks by keyword with case-insensitive matching.
    func searchContext(keyword: String, chunks: [ContextChunk]) async -> [ContextChunk] {
        guard !keyword.isEmpty else { return [] }

        let normalizedKeyword = keyword.lowercased()
        return chunks.filter { chunk in
            chunk.content.lowercased().contains(normalizedKeyword) ||
            chunk.source.lowercased().contains(normalizedKeyword)
        }.sorted { $0.relevanceScore > $1.relevanceScore }
    }

    /// Retrieves the cached hash for a given key.
    func hashForCacheKey(_ key: String) async -> String {
        if let cached = hashCache[key] {
            return cached
        }
        // Fallback to disk
        let hashFileURL = sandboxContainerURL.appendingPathComponent("\(key).hash")
        guard let data = try? Data(contentsOf: hashFileURL),
              let hashString = String(data: data, encoding: .utf8) else {
            return ""
        }
        hashCache[key] = hashString
        return hashString
    }

    /// Provides pre-seeded policy context chunks for offline/demo mode.
    func loadLocalContextChunks() async -> [ContextChunk] {
        return [
            ContextChunk(
                content: "Employees are entitled to 15 days of paid vacation per year. Unused days may be carried forward up to a maximum of 5 days. Vacation requests must be submitted 2 weeks in advance.",
                source: "Employee Handbook - Leave Policy",
                relevanceScore: 1.0
            ),
            ContextChunk(
                content: "All employees must complete annual compliance training by December 31. Failure to complete training may result in disciplinary action. Training covers FMLA, ADA, EEO, and workplace safety regulations.",
                source: "Compliance Manual - Training Requirements",
                relevanceScore: 1.0
            ),
            ContextChunk(
                content: "Grievance procedures require formal written documentation within 5 business days of the incident. HR will acknowledge receipt within 48 hours and schedule mediation within 10 business days.",
                source: "Policy Manual - Grievance Procedures",
                relevanceScore: 1.0
            ),
            ContextChunk(
                content: "Health benefits include medical, dental, and vision coverage. Open enrollment occurs annually in November. Dependents may be added within 30 days of qualifying life events.",
                source: "Benefits Guide - Health Coverage",
                relevanceScore: 1.0
            ),
            ContextChunk(
                content: "Candidate screening must follow a standardized rubric. Technical assessments should evaluate problem-solving, code quality, and system design. All interview notes must be submitted within 24 hours.",
                source: "Recruitment Handbook - Screening Standards",
                relevanceScore: 1.0
            )
        ]
    }
}
