# User Personas (user_personas.md)

---

## 👩‍💼 Persona 1: Sarah — HR Operations & Employee Relations Lead

### Profile
*   **Name:** Sarah
*   **Role:** HR Operations & Employee Relations Lead
*   **Department:** Human Resources
*   **Tech Savviness:** Moderate (uses HRIS, Excel, email, and corporate intranets)
*   **Key Focus:** Employee relations, regulatory compliance, audits, grievances, policy updates.
*   **Access Level/Role Profile:** `Relations` (Employee Relations Specialist) & `Compliance` (Compliance Officer)

### Context & Responsibilities
Sarah handles high-stress human resource scenarios including employee grievance mediation, policy auditing (FMLA, ADA, EEO), and drafting standard operating guidelines. Because her work deals with extremely sensitive employee metrics, payroll datasets, and protected health information (PHI), data privacy is her absolute highest priority.

### Pain Points
*   **Data Leak Concerns:** Reluctant to use public generative AI tools (such as ChatGPT) because pasting real employee grievances or contract details violates corporate data compliance and privacy laws.
*   **Contextual Drift:** Off-the-shelf cloud AI tools lack knowledge of the company's specific internal policies, resulting in answers that do not align with current corporate guidelines.
*   **Emotional Objectivity:** Needs to quickly draft objective, neutral mediation plans and responses to sensitive complaints without letting interpersonal bias influence documentation.

### How HR-Bot Empowers Sarah
*   **100% On-Device Execution:** By utilizing the local Ollama daemon, Sarah's chats never leave her local workstation, guaranteeing zero exfiltration of sensitive files.
*   **On-Device PII Scrubbing:** All names, emails, salaries, and SSNs are replaced with temporary tokens, protecting privacy even if a cloud fallback is triggered.
*   **Deterministic Role Enforcer:** The `Compliance` and `Relations` roles inject specific directives ensuring the local model maintains an objective, legally grounded, and professional tone.
*   **RAG Context Injection:** Feeds local policy documents directly into the chat stream, ensuring Sarah receives accurate, cited answers referencing the active Employee Handbook.

---

## 👨‍💻 Persona 2: David — Technical Talent Recruiter

### Profile
*   **Name:** David
*   **Role:** Lead Technical Recruiter
*   **Department:** Talent Acquisition
*   **Tech Savviness:** High (frequent user of ATS, LinkedIn Recruiter, GitHub, and layout parsers)
*   **Key Focus:** Sourcing, resume screening, job description alignment, skills analysis, matching pipelines.
*   **Access Level/Role Profile:** `Operations` (HR Operations) & `Analytics` (People Analytics)

### Context & Responsibilities
David manages a high volume of resume portfolios for specialized technical positions (e.g. Senior iOS Engineers, Backend Developers). He is responsible for screening candidates, verifying skill matrices against structured Job Descriptions (JDs), and maintaining a pipeline of qualified applicants.

### Pain Points
*   **Resume Overhead:** Reviewing hundreds of multi-page PDF/Word resumes is slow and repetitive.
*   **Skills Assessment Friction:** Cross-referencing complex skill sets (e.g., matching Swift/Combine/SwiftUI with background concurrency capabilities) takes significant cognitive effort.
*   **Unstructured Data:** Job descriptions and resumes are formatted in inconsistent layouts (multiple columns, text blocks, embedded tables), which are difficult for simple keyword-search engines to parse correctly.

### How HR-Bot Empowers David
*   **Interactive Multi-Format Drop Zone:** David can drag and drop PDFs, PNGs, and DOCX resumes directly into the workspace for instant processing.
*   **Multimodal Cloud Gateway:** Automatically routes complex resumes (with visual tables or multi-column layouts) to authenticated cloud models, while keeping plain text screening local.
*   **Resume Filter Shot List:** Displays matched candidates side-by-side with an overall match score, key matches, red flags, and screening recommendations.
*   **JD Understanding & Feature Extraction:** Integrates with local vectors to extract required vs. preferred criteria automatically, highlighting gaps in candidate portfolios.

---

## 👥 Persona Matrix & Feature Mapping

| Metric / Dimension | Sarah (HR Operations & Relations) | David (Talent Acquisition) |
| :--- | :--- | :--- |
| **Active Interface Role** | `Compliance` / `Relations` | `Operations` / `Analytics` |
| **UI Styling Theme** | Compliance Green (`#00AA44`) / Empathy Orange (`#FF6B00`) | Ops Teal (`#00CCAA`) / Insight Purple (`#8844FF`) |
| **Primary UI Feature** | Local Policy Q&A Canvas, PII Privacy Shield | Resume Filter Shot List, JD Drag-and-Drop |
| **Core MCP Tool** | Policy Search, Regulation Citation Lookups | `resume_screen`, `bulk_process`, JD Matcher |
| **Privacy Requirement** | **Maximum** (Volatile Vault mapping for SSN, Salary, Names) | **Standard** (Anonymized metadata, skills extraction) |
| **Primary Benefit** | 50%+ time savings on policy drafting; 100% data privacy | Rapid screening and automated candidate scoring |
