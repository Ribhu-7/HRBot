# Project_Boundaries.md - Project Boundaries for HR Chatbot

## 1. Out of Scope (Explicitly Excluded)
The following items will **not** be delivered as part of this project:

- **Voice/Speech-to-Text** – Not included in v1 (except iOS system dictation which requires no custom integration).
- **Multi-language support** – English only; no i18n infrastructure for other languages.
- **On-premise LLM deployment** – The backend relies on Azure OpenAI; no self-hosted model (e.g., Llama 2) will be supported.
- **HRIS personal data integration** – v1 will not query employee-specific balances (sick days, salary). Answers will be generic policy references only.
- **Real-time chat handover to human agent** – No live chat; users will create a ticket via ServiceNow link if bot fails.
- **Android / Web version** – The application is strictly macOS and iOS native. A web version is a separate project.
- **Custom Slack / Teams integration** – Chatbot will not be embedded into third-party messaging platforms.
- **Support for non-employee users** – Contractors, vendors, or external users cannot authenticate.
- **Historical conversation search** – Users cannot search their previous conversations (privacy decision; logs are for admin audit only).
- **File upload/attachment** – Users cannot upload images or PDFs; text-only queries.

## 2. Technical Constraints

| Constraint | Description |
|------------|-------------|
| **Apple OS versions** | macOS 13.0+ (Ventura), iOS 16.0+ (older versions unsupported due to SwiftUI requirements) |
| **Network dependency** | Offline mode works only for cached FAQ; LLM-based answers require internet. |
| **Maximum context window** | LLM prompt limited to 8192 tokens (including retrieved documents). |
| **Rate limiting** | Each user: 30 requests per minute; backend rejects excess with HTTP 429. |
| **File formats for ingestion** | Only `.docx`, `.pdf`, `.md`, `.txt` from SharePoint. No `.pptx`, `.xlsx`, or scanned images (no OCR). |
| **Authentication** | Azure AD only – no local password, no other IdP. |
| **Push notifications** | Apple Push Notification service (APNs) only; no third-party provider. |

## 3. Assumptions
- **Content availability:** HR department will provide up-to-date documents before ingestion; the project team is not responsible for policy accuracy.
- **Azure OpenAI compliance:** The legal/compliance team has approved use of Azure OpenAI (data stays within EU/US region, no training on prompts).
- **Apple App Store approval:** Both apps comply with guidelines; if rejected, the project timeline extends. No guarantee of same-day approval.
- **Internal network:** Corporate Wi-Fi and VPN allow access to `*.azure.com` and `graph.microsoft.com` endpoints.
- **User skill level:** Employees are familiar with installing apps via MDM or App Store; no basic training on copy/paste or typing required.
- **Backward compatibility:** No support for macOS running on Intel? (Both Intel and Apple Silicon will be supported via universal binary.)

## 4. Dependencies (External Teams/Systems)

| Dependency | Owner | Risk Level | Mitigation |
|------------|-------|------------|-------------|
| Azure AD provisioning for all employees | IT Identity Team | High | Request service account for testing; confirm SCIM sync frequency |
| SharePoint document library permissions | HR IT | Medium | Use a dedicated read-only service principal |
| HR approval of all bot answers (pre-launch) | HR Director | High | Weekly review sessions scheduled 6 weeks before launch |
| Apple Developer Enterprise Program enrollment | IT Procurement | Low | Already active; confirm certificate expiry |
| Security pen test availability | InfoSec Team | Medium | Book 2-week window during week 9-10 |

## 5. Risks & Mitigations

| Risk | Probability | Impact | Mitigation Strategy |
|------|-------------|--------|----------------------|
| LLM hallucinates critical policy (e.g., wrong leave accrual) | Medium | Severe | RAG with mandatory source citation; post-processing validation of dates/numbers |
| SharePoint API throttling during initial ingestion | Low | Medium | Implement exponential backoff; batch 500 docs per hour |
| Offline cache becomes stale (user reads old policy) | Medium | Medium | Show “Last updated: date” on cached responses; force refresh on network reconnect |
| macOS app rejected for not using Sandbox/Notarization | Low | High | Use hardened runtime, entitlements, and submit to Apple notarization service early |
| Employee privacy concerns about logging | Medium | Low | Anonymize conversations by default; provide opt-out per user? (Legal decision – likely no opt-out) |

## 6. Acceptance Criteria Boundaries
- **“Done”** for a feature means: code merged, unit tests >85%, integrated, documented, and verified on both macOS and iOS simulators + one real device each.
- **Performance regression** >20% increase in p95 latency triggers automatic rollback.
- **Security boundary:** Any PII leakage (even accidental) stops the release and triggers a mandatory security review.

## 7. Change Management
Any request to expand scope (e.g., adding Slack integration) requires:
- Formal change request document
- Impact analysis on timeline and budget
- Approval from Steering Committee (CTO, HR Director, IT Manager)
- Adjustment of this Boundaries document and PRD

> This document is binding for the duration of the 12-week project. All team members must acknowledge.