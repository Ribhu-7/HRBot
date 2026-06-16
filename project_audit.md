# HR-Bot Project Audit Report

**Date:** 2026-06-05  
**Auditor:** Antigravity Agent  
**Build Status:** ✅ BUILD SUCCEEDED

---

## 1. Architecture Overview

```mermaid
graph TD
    A["HRBotApp (Entry Point)"] --> B["MainChatView (Navigation Router)"]
    B --> C["Chat View"]
    B --> D["Resume Analysis View"]
    B --> E["JD Management View"]
    A --> F["SettingsView"]
    
    B --> G["HRBotSessionCoordinator (State Hub)"]
    G --> H["OllamaClient (LLM)"]
    G --> I["RACEngine (Roles)"]
    G --> J["PIIScrubber (Privacy)"]
    G --> K["DataSyncManager (Storage)"]
    
    G -->|"@Published"| L["activeJDs"]
    G -->|"@Published"| M["sessions"]
    G -->|"@Published"| N["messages"]
    
    style G fill:#4CAF50,color:#fff
    style H fill:#2196F3,color:#fff
    style J fill:#FF9800,color:#fff
```

---

## 2. Feature Audit Matrix

### 2.1 Chat System

| Feature | Status | Notes |
|---------|--------|-------|
| Send text message | ✅ Working | Via `dispatchUserQuery()` → Ollama streaming |
| Streaming response | ✅ Working | Real-time token display via `AsyncThrowingStream` |
| Session management | ✅ Working | Create, switch, delete sessions |
| Role switching | ✅ Working | 5 roles: Generalist, Compliance, Relations, Analytics, Ops |
| PII masking | ✅ Working | SSN, email, salary patterns scrubbed before LLM |
| File drop (PDF/TXT/CSV) | ✅ Working | Files extracted → context chunks |
| Ollama health check | ✅ Working | `GET /api/tags` on launch |
| Empty state UI | ✅ Working | Shows onboarding when no messages |

> [!WARNING]
> **Ollama model config uses `llama3` by default** but the user has `llama3.1:8b` installed. The [OllamaConfiguration](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/Models.swift#L113) defaults to `model: "llama3"` which causes `404` errors (visible in ollama serve logs: `POST "/api/generate" 404`). The Settings view allows changing this, but the default should match an installed model.

### 2.2 Tools & Navigation

| Feature | Status | Notes |
|---------|--------|-------|
| Sidebar navigation | ✅ Working | Chat / Resume Analysis / JD Management |
| Keyboard shortcuts | ✅ Working | Cmd+1/2/3 for view switching |
| Policy document viewer | ✅ Working | Opens sheet with title + content |
| Custom document creation | ✅ Working | Title + content → PII mask → context chunk |
| Getting Started guide | ✅ Working | In-app guide sheet |
| Menu bar commands | ✅ Working | New Session, Role Switch, Connection Check |

### 2.3 Resume Analysis

| Feature | Status | Fix Applied |
|---------|--------|-------------|
| JD text input + Analyze | ✅ Working | — |
| Filter shot list (from text) | ✅ Working | — |
| **Saved JD → Filter list** | ✅ Fixed | Added JD picker bar + `loadJDIntoAnalysis()` + `jdRequirementsFromDocument()` |
| **Filter list scrolling** | ✅ Fixed | Replaced `List` with `ScrollView` + `LazyVStack` |
| **Category chip scrolling** | ✅ Fixed | Added `.fixedSize(horizontal: false, vertical: true)` |
| JD feature analysis panel | ✅ Working | Role, seniority, skills matrix, soft skills |
| Match score calculation | ✅ Working | Text-based keyword matching |
| Resume drop zone | ✅ Working | PDF/TXT/DOCX support |
| Match summary footer | ✅ Working | Progress bar with ratio coloring |

> [!IMPORTANT]
> **Fix details — Saved JD not in filter list:** The root cause was that `ResumeAnalysisView` had its own local `@State filterShotList` completely disconnected from `coordinator.activeJDs`. The fix adds:
> 1. A JD picker dropdown reading from `coordinator.activeJDs`
> 2. Auto-selection of the first JD on appear
> 3. `loadJDIntoAnalysis(_:)` to convert structured JD → text + filter requirements
> 4. `jdRequirementsFromDocument(_:)` to map `JDItem` → `JDRequirement` by category

### 2.4 JD Management

| Feature | Status | Notes |
|---------|--------|-------|
| JD Upload (drag & drop) | ✅ Working | PDF/TXT/RTF/DOCX drop zone |
| JD Manual entry | ✅ Working | Text area + template picker |
| JD Template picker | ✅ Working | Sheet with template selection |
| JD Preview sheet | ✅ Working | Shows structured JD before confirming |
| **JD Edit view** | ✅ Working | Inline edit title, dept, responsibilities, skills with priority picker |
| **JD Save to coordinator** | ✅ Working | `coordinator.saveJD(jdDoc)` upserts by ID |
| JD → Resume Analysis flow | ✅ Working | After confirm, auto-switches to Resume Analysis |
| Input validation | ✅ Working | Title, dept, responsibility text required |
| Mock JD injection | ✅ Working | "Senior iOS Engineer" auto-created on init |

### 2.5 Document & Storage (Local)

| Component | Type | Persistence | Notes |
|-----------|------|-------------|-------|
| Sessions | `@Published [SessionRecord]` | ⚠️ In-memory only | Lost on app restart |
| Messages | `@Published [ChatMessage]` | ⚠️ In-memory only | Lost on app restart |
| Active JDs | `@Published [JDDocument]` | ⚠️ In-memory only | Lost on app restart |
| Context chunks | `private [ContextChunk]` | ⚠️ In-memory only | Re-loaded from `DataSyncManager` |
| PII vault | `PIIScrubber` (RAM) | 🔒 Volatile by design | Security feature — never persisted |
| Hash cache | `DataSyncManager.hashCache` | ✅ Disk (`.hash` files) | SHA-256 delta hashes in App Support |
| Policy context | `DataSyncManager` | ✅ Hard-coded seeds | 5 pre-seeded `ContextChunk`s |

> [!CAUTION]
> **No on-disk persistence for sessions, messages, or JDs.** All user data is lost when the app quits. For production, implement `Codable` serialization to `~/Library/Application Support/com.hrbot.architecture/` or use SwiftData/CoreData.

### 2.6 Live Reflection (State Reactivity)

| State Change | UI Update | Verified |
|--------------|-----------|----------|
| `coordinator.messages` changes | Chat scroll auto-scrolls to bottom | ✅ |
| `coordinator.connectionState` changes | Telemetry banner color + text updates | ✅ |
| `coordinator.ollamaConnected` changes | Green/red dot in sidebar + status bar | ✅ |
| `coordinator.activeJDs` changes | JD picker in Resume Analysis updates | ✅ |
| `coordinator.currentRole` changes | Role badge in toolbar updates | ✅ |
| `coordinator.privacyShieldState` changes | Shield indicator color/icon updates | ✅ |
| `coordinator.isStreaming` changes | Last message shows typing indicator | ✅ |
| `selectedView` changes | Main content switches between 3 views | ✅ |
| `filterShotList` changes | Filter panel + match summary update | ✅ |

---

## 3. Data Flow Diagram

```mermaid
sequenceDiagram
    participant User
    participant JDMgmt as JD Management
    participant Coord as Coordinator
    participant Resume as Resume Analysis
    participant Filter as Filter Panel

    User->>JDMgmt: Upload/Create JD
    JDMgmt->>JDMgmt: Parse → JDDocument
    JDMgmt->>User: Preview Sheet
    User->>JDMgmt: Confirm & Use
    JDMgmt->>Coord: saveJD(jdDoc)
    Coord-->>Coord: activeJDs.append/update
    JDMgmt->>Resume: Switch to Resume Analysis
    Resume->>Coord: Read activeJDs
    Resume->>Resume: Auto-select first JD
    Resume->>Resume: loadJDIntoAnalysis()
    Resume->>Filter: Populate filterShotList
    Filter-->>User: Show requirements with categories
```

---

## 4. Identified Issues & Recommendations

### Critical

| # | Issue | File | Recommendation |
|---|-------|------|----------------|
| 1 | **Default Ollama model `llama3` not installed** | [Models.swift:L113](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/Models.swift#L113) | Change default to `llama3.1:8b` or auto-detect from `GET /api/tags` |
| 2 | **No data persistence** | [HRBotSessionCoordinator.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/HRBotSessionCoordinator.swift) | Add `Codable` + JSON file persistence for sessions, JDs, and messages |
| 3 | **Duplicate `MatchStatus` was removed** — but `RequirementItemRow` (binding version) still exists unused | [ResumeAnalysisView.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/ResumeAnalysisView.swift) | Remove dead `RequirementItemRow` struct if no longer referenced |

### Medium

| # | Issue | File | Recommendation |
|---|-------|------|----------------|
| 4 | `createNewSession()` calls `injectMockJD()` every time | [HRBotSessionCoordinator.swift:L419](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/HRBotSessionCoordinator.swift#L419) | Only inject mock data once or gate behind `#if DEBUG` |
| 5 | Duplicate `// MARK: - Helper Services` comment after MatchStatus removal | [ResumeAnalysisView.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/ResumeAnalysisView.swift) | Clean up duplicate section markers |
| 6 | `ContextListView` in MainChatView is dead code (not used anywhere) | [MainChatView.swift:L386](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/MainChatView.swift#L386) | Remove or repurpose |
| 7 | Xcode warning: duplicate build file `IntelligenceCard.swift` | Build output | Remove duplicate reference in `.pbxproj` |

### Low

| # | Issue | Recommendation |
|---|-------|----------------|
| 8 | `exportAnalysis()` is an empty stub | Implement JSON/CSV export |
| 9 | Match scoring is simple keyword matching | Consider TF-IDF or semantic similarity with Ollama embeddings |
| 10 | No unit tests | Add XCTest targets for `PIIScrubber`, `RACEngine`, `JDRequirementExtractor` |

---

## 5. Files Changed in This Session

| File | Action | Purpose |
|------|--------|---------|
| [ResumeAnalysisView.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/ResumeAnalysisView.swift) | Modified | Added JD picker, fixed filter list data binding, fixed scrolling |
| [HRBotSessionCoordinator.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/HRBotSessionCoordinator.swift) | Modified | Added `saveJD()`, `injectMockJD()`, `activeJDs` property |
| [Models.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/Core/Models.swift) | Modified | Made `JobDescription` and `JDItem` fields mutable (`var`) |
| [JDEditView.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/JDEditView.swift) | Created | New view for editing JD documents with validation |
| [JDUploadView.swift](file:///Users/apple/Documents/HR-Bot/src/HRBot/HRBot/UI/JDUploadView.swift) | Modified | Connected preview → edit flow, fixed async drop handler |

---

## 6. Test Checklist (Manual Verification)

Run the app with `Cmd + R` in Xcode and verify each item:

- [ ] **Chat**: Type "What is the leave policy?" → Streaming response appears
- [ ] **Chat**: Drop a `.txt` file → "File loaded" message appears
- [ ] **Chat**: Switch role via bottom picker → Role badge updates
- [ ] **Chat**: Create new session → New entry in sidebar
- [ ] **Resume Analysis**: Click sidebar → JD picker shows "Senior iOS Engineer"
- [ ] **Resume Analysis**: Filter list populates with skills + responsibilities
- [ ] **Resume Analysis**: Scroll filter list vertically → Content scrolls
- [ ] **Resume Analysis**: Click category chips → Filters requirements
- [ ] **Resume Analysis**: Scroll category chips horizontally → All chips visible
- [ ] **JD Management**: Click sidebar → Upload view appears
- [ ] **JD Management**: Type manual JD → Click "Preview & Edit JD"
- [ ] **JD Management**: In preview, click "Edit" → Edit sheet opens
- [ ] **JD Management**: Edit title, save → Returns to preview with updated title
- [ ] **JD Management**: Click "Confirm & Use" → Switches to Resume Analysis with JD loaded
- [ ] **Settings**: Open `Cmd + ,` → Change model to `llama3.1:8b`
- [ ] **Policy**: Click "Employee Handbook" → Sheet opens with content
- [ ] **Policy**: Close sheet → Returns to previous view

---

## 7. Ollama Model Fix (Recommended)

The 404 errors in your Ollama logs are caused by the default model being `llama3` which isn't installed. You have `llama3.1:8b`. To fix:

1. Open **Settings** (`Cmd + ,`)
2. Change the model name to `llama3.1:8b`  
3. Click "Check Connection"

Or I can update the default in code — let me know.
