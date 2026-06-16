//
//  OllamaClient.swift
//  HRBot
//

import Foundation

/// Manages communication with the local Ollama daemon over HTTP streaming.
/// Uses ephemeral URLSession configuration to prevent storage leakage outside sandbox.
final class OllamaClient: @unchecked Sendable {
    static let shared: OllamaClient = {
        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 30.0
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        return OllamaClient(configuration: config, decoder: decoder)
    }()

    private let session: URLSession
    private let decoder: JSONDecoder

    init(configuration: URLSessionConfiguration = URLSessionConfiguration.ephemeral, decoder: JSONDecoder? = nil) {
        self.session = URLSession(configuration: configuration)
        if let decoder = decoder {
            self.decoder = decoder
        } else {
            let d = JSONDecoder()
            d.keyDecodingStrategy = .convertFromSnakeCase
            self.decoder = d
        }
    }

    /// Ollama streaming response line format.
    struct OllamaStreamResponse: Sendable, Decodable {
        let model: String?
        let createdAt: String?
        let response: String
        let done: Bool
        let context: [Int]?
        let totalDuration: Int?
        let loadDuration: Int?
        let promptEvalCount: Int?
        let promptEvalDuration: Int?
        let evalCount: Int?
        let evalDuration: Int?
    }

    /// Checks if the Ollama daemon is reachable and returns the list of available models.
    func checkHealth(config: OllamaConfiguration) async -> (isConnected: Bool, models: [String]) {
        let url = config.baseURL.appendingPathComponent("api/tags")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 5.0

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                return (false, [])
            }

            // Parse model names from the response
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let models = json["models"] as? [[String: Any]] {
                let modelNames = models.compactMap { $0["name"] as? String }
                return (true, modelNames)
            }
            return (true, [])
        } catch {
            return (false, [])
        }
    }

    /// Streams tokens from the Ollama generate endpoint.
    /// Yields individual response tokens as they arrive over the HTTP byte stream.
    func generateStream(prompt: String, config: OllamaConfiguration) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let request = try createGenerateRequest(prompt: prompt, config: config)
                    let (bytes, response) = try await session.bytes(for: request)

                    // Verify HTTP status
                    if let httpResponse = response as? HTTPURLResponse,
                       httpResponse.statusCode != 200 {
                        continuation.finish(throwing: HRBotError.ollamaConnectionFailed)
                        return
                    }

                    for try await line in bytes.lines {
                        let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedLine.isEmpty else { continue }

                        if let jsonData = trimmedLine.data(using: .utf8),
                           let parsed = try? self.decoder.decode(OllamaStreamResponse.self, from: jsonData) {
                            if !parsed.response.isEmpty {
                                continuation.yield(parsed.response)
                            }
                            if parsed.done {
                                continuation.finish()
                                return
                            }
                        }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: HRBotError.streamingError(error))
                }
            }
        }
    }

    private func createGenerateRequest(prompt: String, config: OllamaConfiguration) throws -> URLRequest {
        // Use "api/generate" without leading slash to avoid double-slash in URL path
        let url = config.baseURL.appendingPathComponent("api/generate")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = OllamaStreamRequest(
            model: config.model,
            prompt: prompt,
            stream: config.stream,
            options: OllamaRequestOptions(
                temperature: config.temperature,
                numPredict: config.maxTokens
            )
        )
        request.httpBody = try JSONEncoder().encode(body)

        return request
    }
}

// MARK: - Request Models

/// Ollama API request body structure.
/// Uses `options` dict with `num_predict` instead of top-level `max_tokens`.
private struct OllamaStreamRequest: Encodable {
    let model: String
    let prompt: String
    let stream: Bool
    let options: OllamaRequestOptions
}

/// Ollama options block for controlling generation parameters.
private struct OllamaRequestOptions: Encodable {
    let temperature: Double
    let numPredict: Int

    enum CodingKeys: String, CodingKey {
        case temperature
        case numPredict = "num_predict"
    }
}
