//
//  EnvironmentConfig.swift
//  HRBot
//

import Foundation

/// Centralized configuration manager to avoid hardcoded constants in the codebase.
/// Reads from ProcessInfo (environment variables) or provides sensible defaults.
enum EnvironmentConfig {
    
    // MARK: - API Endpoints
    
    /// The base URL for the local Ollama daemon.
    static var ollamaBaseURL: URL {
        if let envURLString = ProcessInfo.processInfo.environment["OLLAMA_BASE_URL"],
           let url = URL(string: envURLString) {
            return url
        }
        return URL(string: "http://127.0.0.1:11434")!
    }
    
    // MARK: - Model Configuration
    
    /// The default LLM model to use for inference.
    static var defaultModelName: String {
        return ProcessInfo.processInfo.environment["DEFAULT_LLM_MODEL"] ?? "llama3.1:8b"
    }
    
    /// Default generation temperature
    static var defaultTemperature: Double {
        if let tempStr = ProcessInfo.processInfo.environment["DEFAULT_LLM_TEMPERATURE"],
           let temp = Double(tempStr) {
            return temp
        }
        return 0.7
    }
    
    /// Maximum tokens to generate
    static var maxTokens: Int {
        if let tokenStr = ProcessInfo.processInfo.environment["DEFAULT_LLM_MAX_TOKENS"],
           let tokens = Int(tokenStr) {
            return tokens
        }
        return 2048
    }
}
