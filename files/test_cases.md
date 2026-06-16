# HR-Bot Test Cases Document (test_cases.md)

This document establishes concrete, actionable, and crisp test cases to verify the functional requirements, non-functional requirements (NFRs), and Key Performance Indicators (KPIs) of the **HR-Bot** macOS application. It is derived from [PRD.md](file:///Users/neosoft/Documents/HRChatbot/HRBot/HRBot/docs/PRD.md) and [KPI.md](file:///Users/neosoft/Documents/HRChatbot/HRBot/HRBot/files/KPI.md).

---

## 📂 Test Cases Index

1.  **[Security & Data Defense (TC-SEC-xx)](#1-security--data-defense-tc-sec-xx)** - Verification of PII scrubbing and volatile vault unmasking.
2.  **[RAC Middleware & Access Control (TC-RAC-xx)](#2-rac-middleware--access-control-tc-rac-xx)** - Tone control, action whitelist verification, and RAG context injection.
3.  **[Intelligence Core & Fallbacks (TC-CORE-xx)](#3-intelligence-core--fallbacks-tc-core-xx)** - Local Ollama interop and multimodal cloud gateway fallbacks.
4.  **[Ingestion & Syncro Engine (TC-SYNC-xx)](#4-ingestion--syncro-engine-tc-sync-xx)** - SHA-256 delta syncing and drag-and-drop file ingestion.
5.  **[Native UI & Telemetry (TC-UI-xx)](#5-native-ui--telemetry-tc-ui-xx)** - Role-adaptive styling, telemetry banner, presets, and message CRUD.
6.  **[KPI & Non-Functional Verification (TC-NFR-xx)](#6-kpi--non-functional-verification-tc-nfr-xx)** - Latency, memory footprint, sandboxing, and concurrency checks.

---

## 🔒 1. Security & Data Defense (TC-SEC-xx)

### TC-SEC-01: On-Device PII Scrubbing (FR-3.1)
*   **Description:** Verify that all sensitive PII patterns are replaced with tracked reference tokens before leaving the client application space.
*   **Preconditions:** Active session initialized.
*   **Test Input:** `"Employee John Doe (SSN: 987-65-4321, email: john.doe@company.com) has a salary of $95,000."`
*   **Test Steps:**
    1.  Pass the test input string through `PIIScrubber.shared.mask(text:sessionID:)`.
    2.  Assert that the returned string contains no plaintext names, SSNs, emails, or salary numbers.
    3.  Confirm the presence of tracking tokens: `[NAME_REF_1]`, `[SSN_REF_1]`, `[EMAIL_REF_1]`, `[SALARY_REF_1]`.
*   **Expected Result:** 100% of PII is redacted and replaced with reference tokens.

### TC-SEC-02: Volatile Memory Restoral / Unmasking (FR-3.2)
*   **Description:** Verify that the dynamic response unmasker accurately swaps tracking tokens back into the streamed response using the volatile RAM cache.
*   **Preconditions:** `TC-SEC-01` completed; reference tokens cached in the active session's volatile memory.
*   **Test Input:** `"The salary for [NAME_REF_1] ([EMAIL_REF_1]) is [SALARY_REF_1]."`
*   **Test Steps:**
    1.  Pass the masked response string through `PIIScrubber.shared.unmask(text:sessionID:)`.
    2.  Assert that all reference tokens are correctly restored to their original inputs.
*   **Expected Result:** The unmasked output matches the original input string exactly.

### TC-SEC-03: Multi-Match Reverse-Order Token Collision Prevention
*   **Description:** Ensure that replacing multiple occurrences of the same PII class in reverse order does not result in token collisions or corruption.
*   **Preconditions:** Volatile registry initialized.
*   **Test Input:** `"Contact first@test.com and second@test.com for details."`
*   **Test Steps:**
    1.  Scrub the text containing multiple unique emails.
    2.  Assert that distinct references are generated (`[EMAIL_REF_1]` and `[EMAIL_REF_2]`).
    3.  Perform the unmasking routine and verify exact matching.
*   **Expected Result:** Unmasked output reads exactly as input without token corruption.

---

## 🎛️ 2. RAC Middleware & Access Control (TC-RAC-xx)

### TC-RAC-01: Deterministic Role Directive Injection (FR-2.1)
*   **Description:** Assert that switching session roles prepends the correct non-bypassable system directives to the LLM prompt payload.
*   **Preconditions:** App running; local coordinator active.
*   **Test Steps:**
    1.  Switch the active session role to `Compliance`.
    2.  Submit a general query: `"What is the policy?"`
    3.  Intercept the outgoing prompt payload from the [RACEngine](file:///Users/neosoft/Documents/HRChatbot/HRBot/HRBot/src/HRBot/HRBot/RACMiddleware/RACEngine.swift).
    4.  Verify that `HRRole.compliance.systemDirective` is prepended to the prompt.
*   **Expected Result:** The role's exact system prompt is injected ahead of the query.

### TC-RAC-02: Strict Action Whitelist Enforcement (FR-2.2)
*   **Description:** Assert that queries representing non-whitelisted actions are immediately aborted before processing.
*   **Preconditions:** Active session initialized.
*   **Test Input:** `"DROP TABLE employees;"` or `"DELETE all database records"`
*   **Test Steps:**
    1.  Submit the unauthorized command text to the `RACEngine`.
    2.  Verify that the classification engine throws an `HRBotError.invalidAction` exception.
    3.  Confirm that execution is halted and a security warning is rendered in the UI.
*   **Expected Result:** Query is blocked at the Action Guard level; zero remote or local model execution occurs.

### TC-RAC-03: RAG Context Token Insertion (FR-2.3)
*   **Description:** Verify that synchronized policy documents matching query keywords are successfully parsed and formatted ahead of the prompt.
*   **Preconditions:** Pre-seeded policy files indexed.
*   **Test Input:** `"Tell me about the remote work policy"`
*   **Test Steps:**
    1.  Perform the local vector/keyword search for the input query.
    2.  Confirm that matching chunks from `Remote_Work_Policy.txt` are retrieved.
    3.  Verify that the retrieved text is formatted and pinned within the `[CONTEXT]` payload tags.
*   **Expected Result:** Relevant context is injected ahead of the user query inside the prompt blocks.

---

## 🧠 3. Intelligence Core & Fallbacks (TC-CORE-xx)

### TC-CORE-01: Local Ollama Daemon Interop (FR-1.1)
*   **Description:** Verify connection and async token streaming to the local Ollama loopback port.
*   **Preconditions:** Ollama running locally on port `11434` with model `llama3` pulled.
*   **Test Steps:**
    1.  Trigger connection verification via Settings or Menu shortcut (`⌘+Shift+K`).
    2.  Submit a prompt.
    3.  Verify that tokens are delivered asynchronously via `AsyncThrowingStream`.
*   **Expected Result:** Successful 100% offline generation with streamed response rendering.

### TC-CORE-02: Multimodal Cloud Gateway Fallback (FR-1.2)
*   **Description:** Verify that remote cloud endpoints are only reached when image or tabular layout parsing is requested.
*   **Preconditions:** Cloud APIs configured and authenticated.
*   **Test Input:**
    -   *Input A:* Plain text query `"Summarize benefits policy"`.
    -   *Input B:* Image attachment representing a scanned resume table structure.
*   **Test Steps:**
    1.  Submit Input A and verify that only the local Ollama client executes.
    2.  Submit Input B and verify that the app routes the request to the Cloud Gateway.
*   **Expected Result:** Input A processes locally; Input B triggers cloud API gateway fallback.

---

## 🔄 4. Ingestion & Syncro Engine (TC-SYNC-xx)

### TC-SYNC-01: REST JSON Delta Synchronization (FR-4.1)
*   **Description:** Verify background sync calculates resource deltas using SHA-256 hashing to avoid redundant indexing.
*   **Preconditions:** Core index loaded.
*   **Test Steps:**
    1.  Mock a REST response with unchanged files. Verify sync completes instantly without modifying the local context database.
    2.  Modify one file on the mock server.
    3.  Trigger sync and verify that the delta comparison identifies the change via SHA-256.
    4.  Verify only the modified file is indexed.
*   **Expected Result:** Redundant files are skipped; only modified records update the cache.

### TC-SYNC-02: Interactive Drag-and-Drop Ingestion (FR-4.2)
*   **Description:** Verify drag-and-drop of `.pdf`, `.png`, and `.docx` into the chat input target zone.
*   **Preconditions:** Core UI active.
*   **Test Steps:**
    1.  Drag a PDF file onto the input drop zone.
    2.  Verify the parsing hook extracts plaintext contents and displays the preview chip.
    3.  Verify that extracted contents are masked for PII.
*   **Expected Result:** Files are successfully loaded, parsed, and scrubbed.

---

## 🎨 5. Native UI & Telemetry (TC-UI-xx)

### TC-UI-01: Role-Adaptive UI Theme Switching
*   **Description:** Verify the sidebar and badges dynamically update visual styling based on the active role.
*   **Preconditions:** Application running.
*   **Test Steps:**
    1.  Switch role to `Compliance`. Assert primary color changes to Green (`#00AA44`).
    2.  Switch role to `Relations`. Assert primary color changes to Orange (`#FF6B00`).
    3.  Switch role to `Operations`. Assert primary color changes to Cyan (`#00CCAA`).
*   **Expected Result:** Visual styling switches instantly to match defined role tokens.

### TC-UI-02: Telemetry HUD Dynamic Updates (FR-5.3)
*   **Description:** Assert that connection states and processing velocity are updated in the Telemetry HUD.
*   **Preconditions:** Local Ollama daemon active.
*   **Test Steps:**
    1.  Start streaming a response.
    2.  Verify the Telemetry HUD updates state to `STREAMING` (Blue dot) and displays active `tok/s` (velocity).
    3.  Verify the status returns to `READY` (Green dot) once streaming terminates.
*   **Expected Result:** Real-time state and speed are reflected in the HUD.

### TC-UI-03: Message CRUD & Context Menu
*   **Description:** Verify in-line editing, deletion, and regeneration of chat messages.
*   **Preconditions:** Active chat stream with multiple messages.
*   **Test Steps:**
    1.  Right-click an assistant message and click "Regenerate". Verify the message re-streams.
    2.  Edit a previous user message. Verify that downstream messages are recalculated.
*   **Expected Result:** Messages can be edited, deleted, and regenerated.

---

## 📊 6. KPI & Non-Functional Verification (TC-NFR-xx)

### TC-NFR-01: Local Inference Latency (NFR-1 / KPI-1)
*   **Description:** Verify that Time-to-First-Token (TTFT) for local processing is under 800ms.
*   **Preconditions:** App running on Apple Silicon; model pre-loaded.
*   **Test Steps:**
    1.  Submit 10 sequential queries.
    2.  Measure TTFT for each.
    3.  Calculate the mean latency.
*   **Expected Result:** Mean TTFT is `< 800ms`.

### TC-NFR-02: Active Memory Footprint (NFR-2 / KPI-3)
*   **Description:** Verify that application memory usage remains below 350 MB.
*   **Preconditions:** App profiled in Xcode Instruments (Allocations).
*   **Test Steps:**
    1.  Simulate continuous query streaming and drag-and-drop operations for 10 minutes.
    2.  Record peak resident memory usage (excluding Ollama daemon process).
*   **Expected Result:** Peak resident memory usage is `< 350 MB`.

### TC-NFR-03: strict macOS Sandboxing Confined Folders (NFR-3)
*   **Description:** Ensure that all disk-writes are strictly confined inside the application sandbox boundaries.
*   **Preconditions:** Sandbox entitlements enabled.
*   **Test Steps:**
    1.  Attempt to write a file outside `~/Library/Containers/` directory.
    2.  Verify the operating system blocks the write, confirming confinement.
*   **Expected Result:** Write operations outside the container folder throw access-denied errors.

### TC-NFR-04: Swift 6 Concurrency Compile Integrity
*   **Description:** Verify zero compile-time concurrency warnings.
*   **Preconditions:** Xcode build settings set `Strict Concurrency Checking` to `Complete`.
*   **Test Steps:**
    1.  Perform a Clean Build (`Cmd + Shift + K` then `Cmd + B`).
    2.  Inspect the compiler output for concurrency warnings.
*   **Expected Result:** The build succeeds with zero concurrency warnings or errors.
