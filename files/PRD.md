## 📄 PRD.md (Product Requirements Document)

### 1. Executive Summary

HR-Bot is a secure, sandboxed macOS desktop application engineered to optimize human resource operations. By integrating localized Large Language Models (LLMs) via Ollama with secure upstream multimodal cloud APIs, the application streamlines complex administrative overhead. The system relies on a proprietary **RAC (Role, Action, Context) Middle Layer** to enforce strict corporate policy boundaries, standardized tone normalization, and automated PII scrubbing.

### 2. Problem Statement

Enterprise HR departments face extreme operational friction handling high-volume policy drafting, grievance parsing, and talent assessment. Off-the-shelf cloud AI tools introduce critical vulnerabilities:

* **Data Governance Violations:** Transmitting unredacted employee metrics, payroll data, or protected health information (PHI) violates data compliance regulations.
* **Contextual Drift:** Raw, unguided LLMs fail to match the highly specialized corporate personas, compliance rules, and emotional objectivity required in sensitive HR environments.

### 3. Business Objective

To deploy an isolated, native macOS workflow tool that securely accelerates corporate HR task completion by 50% while guaranteeing zero raw PII exposure to public cloud infrastructure.

### 4. User Personas

* **Sarah (HR Operations Lead):** Manages employee relations, regulatory audits, and grievance documentation. Demands total local privacy compliance and absolute factual grounding.
* **David (Technical Talent Recruiter):** Screens voluminous resume portfolios and multi-page corporate layout documentation. Needs rapid cross-referencing and multimodal parsing capabilities.

---

### 🎛️ 5. Embedded List of Features & Functional Requirements

The application capabilities are parameterized into structured, measurable delivery targets:

| Req ID | Feature Group | Feature Name | Description | Acceptance Criteria |
| --- | --- | --- | --- | --- |
| **FR-1.1** | Intelligence Core | **Local Ollama Daemon Interop** | Asynchronous loopback connection framework executing quantized models locally over port `11434`. | Must initialize connection and pull/execute `llama3:8b-instruct-q4_K_M` completely offline. |
| **FR-1.2** | Intelligence Core | **Multimodal Cloud Gateway** | Secure, authenticated routing interface to cloud LLM platforms (Anthropic/OpenAI) for complex layout processing. | Automatically falls back to cloud models *only* when image or tabular structure analysis is requested. |
| **FR-2.1** | RAC Middle Layer | **Deterministic Role Enforcer** | Intermediation layer that maps the active session to specialized systemic roles (Generalist, Compliance, Relations). | Injects non-bypassable system directives to control the model's communication tone. |
| **FR-2.2** | RAC Middle Layer | **Strict Action Guard** | Real-time classification engine that checks inputs against white-listed operational bounds. | Instantly halts execution if a query falls outside authorized domains (e.g., direct DB write commands). |
| **FR-2.3** | RAC Middle Layer | **RAG Context Injector** | Local knowledge-retrieval loop that merges synchronized corporate rules into the prompt window. | Formats and pins local context tokens ahead of the user query inside the payload block. |
| **FR-3.1** | Data Defense | **On-Device PII Scrubber** | Automated regex and NER processor that intercepts texts and replaces PII with tracked reference codes. | 100% of raw names, SSNs, emails, and salaries must be replaced before leaving the app space. |
| **FR-3.2** | Data Defense | **Dynamic Response Unmasker** | Post-processing token engine that restores original values back into the streaming UI response. | Re-substitutes active tracking hashes with cached PII values inside volatile RAM limits only. |
| **FR-4.1** | Ingestion Engine | **REST JSON Delta Syncer** | Background polling driver that fetches enterprise updates from custom internal REST endpoints. | Uses `SHA-256` hashing to calculate file deltas and avoids re-indexing unchanged entries. |
| **FR-4.2** | Ingestion Engine | **Multi-Format Drop Zone** | Interactive visual target box supporting direct native drag-and-drop processing for `.pdf`, `.png`, and `.docx`. | Triggers localized file-system temporary parsing hooks immediately upon tracking drop completion. |
| **FR-5.3** | User Interface | **Agent Workflow Indicator** | Visual HUD component showing agent task execution status and progress. | Displays active agent count, task progress percentage, and cancel controls during agent execution. |
| **FR-5.4** | User Interface | **Syncro Control Panel** | Actionable context synchronization controls in sidebar. | Manual sync trigger, last sync timestamp, and connection status visible; one-click refresh. |
| **FR-5.5** | User Interface | **Quick Action Presets** | One-click buttons for common HR query patterns. | Buttons for Benefits Query, Grievance Guide, Compliance Check trigger pre-formatted prompts. |

---

### 6. Non-Functional Requirements

* **NFR-1 (Performance Latency):** Time-to-First-Token (TTFT) for local processing blocks must register under 800ms.
* **NFR-2 (Memory Footprint):** Active runtime memory usage of the application process must remain below 350 MB.
* **NFR-3 (Sandbox Boundary):** The binary must operate fully confined within native macOS Application Sandboxing specifications.

### 7. Assumptions

* Target enterprise machines utilize Apple Silicon hardware configurations with a minimum of 16 GB unified memory.
* The system has persistent access to corporate intranet domains to fetch internal REST data feeds.

### 8. Risks & Mitigations

| Risk ID | Description | Practical Mitigation Strategy |
| --- | --- | --- |
| **R-01** | High performance overhead from running local inference on base M-series setups. | Provide highly optimized, quantized 4-bit model layouts as the rigid system baseline. |
| **R-02** | Leaks of structured corporate secrets via external cloud API fallback paths. | Enforce rigid protocol-level structural blocks; strip all structural data blocks unless client proxy certificates are signed. |

### 9. Success Metrics

* **Administrative Acceleration:** Average duration of standard policy formulation sequences drops by greater than 50.0%.
* **Security Enforcement:** Zero instances of un-scrubbed employee PII leaking past the local network adapter footprint.

### 10. Release Criteria

* 100% automated test coverage across the regex components of the `PIIScrubber` actor layer.
* Zero compilation exceptions flagged under strict Swift 6 concurrency verification loops.