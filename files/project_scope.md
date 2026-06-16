# Project Scope & Technical Stack Selection

This document outlines the project scope, deliverables, functional/non-functional requirements, technical stack selection, Key Performance Indicators (KPIs) with constraints, and the official project stopping point for the **HR-Bot** macOS application.

---

## 🎯 1. Business Goals & Objectives
The primary objective of HR-Bot is to deploy an isolated, native macOS desktop workflow tool that securely accelerates corporate HR task completion by 50% while guaranteeing zero raw Personally Identifiable Information (PII) exposure to public cloud infrastructure.

---

## 💻 2. In-Scope Development Portion

The following system layers, engines, and features are strictly in-scope for development:

### 2.1 Native Presentation Layer (macOS Desktop App)
*   **Three-Column Navigation Layout:** Standardized navigation including Sidebar, Detail lists, and Main workspace.
*   **Role-Adaptive Styling:** UI automatically adapts colors and themes based on the active role (Generalist, Compliance, Relations, Analytics, Operations).
*   **Telemetry Banner (Status HUD):** Real-time monitoring showing Ollama connection status, processing velocity (tok/s), connection state, and active Privacy Shield state.
*   **Syncro Control Panel:** Sidebar panel for tracking enterprise connection, last sync timestamp, and manual sync triggers.
*   **Interactive Multi-Format Drop Zone:** Native drag-and-drop targets supporting immediate localized ingestion of `.pdf`, `.png`, and `.docx` files.
*   **Intelligence Card System:** Glass-morphism card components displaying structured LLM outputs with progressive detail disclosure.
*   **Message CRUD Panel:** Full inline support for editing, deleting, and regenerating messages, complete with file attachment previews.

### 2.2 RAC (Role, Action, Context) Middleware Engine
*   **Deterministic Role Enforcer:** Hard-coded prompt injection block that enforces specific personas and system guidelines on the model's communication style.
*   **Strict Action Guard:** Real-time token classification blocking bounds (e.g. database write queries).
*   **RAG Context Injector:** Module retrieving and injecting local vector/text context chunks directly into the prompt payload.

### 2.3 Data Defense & Security
*   **On-Device PII Scrubber:** High-performance local regex and NER parsing intercepting text and replacing names, SSNs, emails, and salaries with tracking references.
*   **Dynamic Response Unmasker:** Post-processing utility restoring original PII values back into the streaming UI response within volatile RAM only.

### 2.4 Local Intelligence Core
*   **Ollama Daemon Interop:** Loopback port connectivity (`localhost:11434`) executing quantized models (e.g., `llama3:8b-instruct-q4_K_M`) 100% offline.
*   **Multimodal Cloud Gateway:** Conditional, authenticated router fallback to cloud LLMs (e.g., OpenAI/Anthropic) only for complex structural/visual layout processing.

### 2.5 Ingestion & REST Sync Engine
*   **REST JSON Delta Syncer:** Background delta update processor comparing SHA-256 hashes of internal files to prevent re-indexing of unchanged resources.

---

## 🛠️ 3. Technology Stack Selection

This section defines the production-ready technology stack for the HR-Bot – covering frontend (macOS/iOS), backend, AI/LLM pipeline, data storage, and devops. All choices prioritize corporate security, maintainability, and a native Apple user experience.

### 3.1 Overview
The HR-Bot application is built on a modern, native macOS stack optimized for performance, strict sandbox compliance, and local execution safety.

```
┌───────────────────────────────────────────────────────────────────────────┐
│                          USER INTERFACE LAYER                             │
│       SwiftUI Framework  │  Apple HIG Compliance  │  Native Combine       │
└─────────────────────────────────────┬─────────────────────────────────────┘
                                      ▼
┌───────────────────────────────────────────────────────────────────────────┐
│                     CORE LOGIC & CONCURRENCY SYSTEM                       │
│     Swift 6 Strict Concurrency  │  Isolated Actors  │  Sendable Models    │
└─────────────────────────────────────┬─────────────────────────────────────┘
                                      ▼
┌───────────────────────────────────────────────────────────────────────────┐
│                      DATA COMPLIANCE & PRIVACY                            │
│     PIIScrubber Engine  │  Volatile In-Memory Maps  │  CryptoKit Hashing   │
└─────────────────────────────────────┬─────────────────────────────────────┘
                                      ▼
┌───────────────────────────────────────────────────────────────────────────┐
│                     LOCAL STORAGE & INFERENCE CORE                        │
│   App Sandbox Container  │  JSON Staging Cache  │  Ollama Local Daemon    │
└───────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Frontend (Native macOS & iOS)
| Component | Technology | Version | Rationale |
| :--- | :--- | :--- | :--- |
| **UI Framework** | SwiftUI | iOS 16+, macOS 13+ | Cross-platform, declarative, excellent performance, native look & feel |
| **Business Logic** | Swift Package (shared) | Swift 5.9+ | Single codebase for networking, caching, auth – reduces duplication |
| **Local Persistence** | SwiftData (for iOS/macOS) | iOS 17+ (Core Data fallback) | Seamless with SwiftUI; Core Data for iOS 16 compat |
| **Networking** | `URLSession` + async/await | Native | No external dependency; integrates with custom API client |
| **Authentication** | `ASWebAuthenticationSession` (iOS) + `WKWebView` (macOS) | Native | OAuth2 PKCE flow with Azure AD |
| **Keychain Storage** | `KeychainSwift` (or native `Security` framework) | – | Store credentials and auth tokens securely |
| **Push Notifications** | APNs via `UserNotifications` framework | Native | Required for macOS/iOS background alerts |
| **Analytics & Crash Reporting** | Sentry (self-hosted or cloud) + Firebase Analytics | Latest | Sentry for crashes, Firebase for anonymized user events (opt-out available) |
| **Accessibility** | SwiftUI accessibility modifiers | Built-in | VoiceOver, Dynamic Type, and Reduce Motion compliance |
| **Dependency Management** | Swift Package Manager (SPM) | – | Apple native integration without CocoaPods/Carthage |

*   **Development Tools:** Xcode 15+, GitHub Actions CI (macOS runners for build & test), SwiftLint, SwiftFormat.

### 3.3 Backend API & Services
| Component | Technology | Version | Rationale |
| :--- | :--- | :--- | :--- |
| **API Framework** | FastAPI (Python 3.11+) | Latest | High performance, async support, automatic OpenAPI docs, easy integration with LLM libs |
| **Hosting** | Azure Container Apps (or AKS) | – | Serverless scaling, scales to zero, built-in KEDA for event-driven indexing |
| **Reverse Proxy / Gateway** | Azure API Management | – | Rate limiting, OAuth2 validation, request logging, developer portal |
| **Authentication Middleware** | Microsoft Entra ID (Azure AD) | – | OAuth2 JWT validation; FastAPI `azure-ad-verify-token` library |
| **Background Jobs** | Celery + Redis | 5.3+ | For document ingestion, embedding generation, Slack-style async tasks |

#### 3.3.1 AI & LLM Pipeline
| Component | Technology | Version | Rationale |
| :--- | :--- | :--- | :--- |
| **LLM (Chat Completion)** | Azure OpenAI GPT-4 (or GPT-3.5-Turbo) | 1106-preview | Enterprise data privacy, no training on prompts, high accuracy |
| **Embedding Model** | `text-embedding-3-small` (Azure OpenAI) | – | 1536 dimensions, low latency, cost effective |
| **Orchestration** | LangChain (Python) | 0.1.x | RAG chains, prompt templates, output parsers, source citation |
| **Vector Database** | PostgreSQL 16 + pgvector | 0.5.0+ | Reuses existing corporate DB expertise; ACID compliance; simpler than Pinecone/Weaviate |
| **Document Chunking** | `langchain-text-splitter` (RecursiveCharacterTextSplitter) | – | 512 token chunks, 128 token overlap for context preservation |
| **PII Scrubber** | Microsoft Presidio (Python) | 2.2+ | Regex + NLP-based redaction of names, emails, phone numbers before sending to LLM |

### 3.4 Data Storage
| Use Case | Technology | Justification |
| :--- | :--- | :--- |
| **Conversation history** (admin audit) | PostgreSQL | ACID compliance, strict schema – chose PostgreSQL for v1 simplicity |
| **Cached FAQ & session state** | Redis Cache (Azure Cache for Redis) | Sub-millisecond latency, TTL for sessions (24 hours) |
| **User preferences** | App-side SwiftData (no backend) | No need to store server-side |
| **Document source storage** | Azure Blob Storage (original files) | Cheap, versioned, integrated with SharePoint sync |

### 3.5 Integration Connectors
| Integration | Technology | Details |
| :--- | :--- | :--- |
| **SharePoint Online** | Microsoft Graph API (REST + webhooks) | Service principal with `Sites.Read.All` permission; webhook for `/drives/{drive-id}/root` changes |
| **Azure AD SSO** | OAuth 2.0 / OpenID Connect | Authorization code flow + PKCE; mobile redirect URI scheme `com.company.hrchat://auth` |
| **IT Ticketing (ServiceNow)** | REST API (outbound from chatbot) | Create incident when user clicks “Create ticket” with conversation transcript |
| **Monitoring** | DataDog (APM + logs) + Azure Monitor | DataDog agent on container apps; send custom metrics (e.g., token usage) |

### 3.6 DevOps & CI/CD
| Tool | Purpose |
| :--- | :--- |
| **GitHub** | Source control (branch protection on `main`, PR required) |
| **GitHub Actions** | Build, test, deploy. Workflows: iOS/macOS build (macOS 14 runner), backend unit test, Docker build push to ACR |
| **Terraform** | Infrastructure as code (Azure resources: AKS, PostgreSQL, Redis, Storage) |
| **Docker** | Containerize FastAPI app, Celery workers, and webhook listener |
| **Azure Container Registry (ACR)** | Store private images |
| **Fastlane** | Automate App Store / TestFlight distribution for both macOS and iOS |

### 3.7 Security & Compliance Stack
*   **Secrets management:** Azure Key Vault (API keys, connection strings, private keys)
*   **Static analysis:** SwiftLint (mobile), Bandit (Python), SonarQube
*   **Dependency scanning:** `pip-audit`, `swift package show-dependencies`, GitHub Dependabot
*   **Runtime security:** Azure AD Conditional Access (require compliant device)
*   **Data at rest:** PostgreSQL encryption at rest (Azure-managed), TLS 1.3 for all internal/external communication

### 3.8 Development & Testing Tools
| Area | Tools |
| :--- | :--- |
| **Local backend dev** | Docker Compose (PostgreSQL+pgvector, Redis, FastAPI hot-reload) |
| **LLM testing** | Promptfoo (evaluate response quality against test set) |
| **Mobile UI testing** | XCTest, XCUITest (with GitHub Actions on macOS 14 runner) |
| **Load testing** | k6 (simulate 1000 concurrent chat sessions) |
| **API validation** | Postman + Newman (run in CI) |

### 3.9 Rationale Summary
*   **SwiftUI** for maximum code reuse between macOS and iOS while retaining native performance.
*   **FastAPI + Azure OpenAI** for rapid iteration, enterprise compliance, and easy integration with Microsoft ecosystem.
*   **pgvector** avoids additional vector DB operational overhead – PostgreSQL is already approved by corporate IT.
*   **No React Native / Flutter** – requirement demanded native Apple experience and full access to latest OS features (e.g., SwiftData, async/await on main actor).

---

## 🚫 4. Out-of-Scope Portion

The following deliverables and features are explicitly out of scope:
*   **Mobile App Development:** iOS or Android application wrappers (the app is strictly desktop macOS).
*   **Web Client Interface:** Cross-platform web browsers (excluding internal mock REST test tools).
*   **Production Database Writes:** Direct database modifications on enterprise human resources databases.
*   **Persistent PII Vault Storage:** Storing unmasked PII to disk (all data mappings must remain in volatile memory and be purged per session).

---

## 🎛️ 5. Functional & Non-Functional Requirements

### 5.1 Functional Requirements (FR)
| Req ID | Feature Name | Description | Acceptance Criteria |
| :--- | :--- | :--- | :--- |
| **FR-1.1** | **Local Ollama Daemon Interop** | Local quantized model execution over loopback port `11434`. | Must pull and execute `llama3` completely offline. |
| **FR-1.2** | **Multimodal Cloud Gateway** | Routing interface to cloud LLMs for complex layout processing. | Triggers fallback to cloud only when processing images or tables. |
| **FR-2.1** | **Deterministic Role Enforcer** | Intermediation layer mapping active session to specialized roles. | Injects non-bypassable directives controlling tone. |
| **FR-2.2** | **Strict Action Guard** | Input classification checking query bounds in real-time. | Instantly halts execution if a query lies outside authorized domains. |
| **FR-2.3** | **RAG Context Injector** | Local knowledge-retrieval loop adding corporate rules to prompt. | Formats and prepends local tokens inside the prompt payload. |
| **FR-3.1** | **On-Device PII Scrubber** | Regex/NER parsing replacing PII with reference hash codes. | 100% of names, SSNs, emails, and salaries must be replaced. |
| **FR-3.2** | **Dynamic Response Unmasker** | Token replacement engine restoring PII in streaming UI. | Re-substitutes active tracking hashes with cached PII in RAM only. |
| **FR-4.1** | **REST JSON Delta Syncer** | Polling driver pulling enterprise updates from internal REST. | Uses SHA-256 hashing to check files and avoids re-indexing. |
| **FR-4.2** | **Multi-Format Drop Zone** | Interactive drag-and-drop target for PDF, PNG, DOCX. | Triggers localized parsing hooks immediately upon drop. |
| **FR-5.3** | **Agent Workflow Indicator** | Visual HUD showing agent task execution status and progress. | Displays active agent count, progress percentage, and cancel buttons. |
| **FR-5.4** | **Syncro Control Panel** | Context synchronization controls in the sidebar. | Manual sync trigger and connection status visible. |
| **FR-5.5** | **Quick Action Presets** | Preset buttons for common HR query patterns. | Predefined buttons trigger pre-formatted prompt templates. |

### 5.2 Non-Functional Requirements (NFR)
*   **NFR-1 (Performance Latency):** Time-to-First-Token (TTFT) for local processing blocks must register under 800ms.
*   **NFR-2 (Memory Footprint):** Active runtime memory usage of the application process must remain below 350 MB.
*   **NFR-3 (Sandbox Boundary):** The binary must operate fully confined within native macOS Application Sandboxing specifications (`~/Library/Containers/`).

---

## 📊 6. KPI Targets & System Constraints

The project execution is constrained by strict resource, security, and hardware boundaries. Below are the KPIs mapped with their corresponding technical constraints:

| KPI Target Metric | Target Value | Technical Constraints |
| :--- | :--- | :--- |
| **Local Inference Latency (TTFT)** | `< 800ms` | **Hardware Constraint:** Limited to Apple Silicon hardware configuration with minimum 16 GB unified memory. High-performance quantized (4-bit) layouts are required. |
| **PII Data Leak Rate** | `0.0%` | **Security Constraint:** Zero raw PII may traverse the local network adapter. All mapping hashes must be cached in volatile RAM and never written to persistent disk storage. |
| **Active Memory Footprint** | `< 350 MB` | **System Constraint:** The application must run fully confined inside macOS Sandboxing boundaries. Memory usage limits exclude the independent system daemon of Ollama. |
| **Contextual Sync Speed** | `< 3.0s` | **Network Constraint:** Dependent on corporate intranet latency and bandwidth when retrieving JSON manifests from mock REST endpoints. |
| **Administrative Acceleration** | `> 50.0%` | **Usability Constraint:** Dependent on local knowledge index retrieval and RAG context accuracy. |
| **RAC Compliance Matrix Rate** | `>= 99.5%` | **Model Constraint:** Quantized local models must follow strict system prompt rules without drifting. |
| **API Fallback Accuracy** | `>= 95.0%` | **Bandwidth & Auth Constraint:** Falls back to cloud APIs only when local processing fails or image input is detected, requiring signed client proxy certificates. |
| **PIIScrubber Test Coverage** | `100.0%` | **Verification Constraint:** Standard regex and NER unit tests must pass in Xcode test suites without runtime concurrency errors. |
| **Swift 6 Concurrency Integrity** | `0 Warnings` | **Compiler Constraint:** Compiles strictly under Swift 6 strict concurrency checks without warnings. |

---

## 🛑 7. Project Stopping Point (Definition of Done)

The development and deployment lifecycle for this version of HR-Bot is complete, and execution halts, when the following exit criteria are met:

1.  **Strict Compilation Pass:** The project compiles with zero warnings or errors when the Xcode compile setting `Strict Concurrency Checking` is set to `Complete`.
2.  **Verified Sandboxing:** The signed application bundle executes completely within macOS Application Sandboxing boundaries without triggering system permissions violations.
3.  **100% Core Test Coverage:** The regex and entity-matching logic of the [PIIScrubber.swift](file:///Users/neosoft/Documents/HRChatbot/HRBot/HRBot/src/HRBot/HRBot/RACMiddleware/PIIScrubber.swift) layer reaches `100.0%` test coverage in Xcode and [HRBotTests.swift](file:///Users/neosoft/Documents/HRChatbot/HRBot/HRBot/src/HRBot/HRBotTests/HRBotTests.swift) reports 24/24 tests passed.
4.  **Zero Leak Verification:** Integration test suites confirm zero raw PII (SSNs, names, emails, salaries) escapes past the RAC middleware boundary to remote loggers or cloud LLM fallbacks.
5.  **Telemetry HUD Integration:** The Telemetry Status Banner and Syncro controls are fully integrated and verified dynamically updating with connection, speed, and privacy states.
