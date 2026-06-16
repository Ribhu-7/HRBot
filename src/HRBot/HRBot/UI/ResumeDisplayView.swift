//
//  ResumeDisplayView.swift  (Optimised)
//  HRBot
//

import SwiftUI
import PDFKit

// Standalone card version used inside ResumeAnalysisCard.
struct ResumeDisplayView: View {
    let resume: ResumeDocument
    let attachments: [MessageAttachment]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Candidate header ──────────────────────────────────────────
            VStack(alignment: .leading, spacing: 2) {
                Text(resume.candidateName)
                    .font(.system(size: 14, weight: .bold))

                Text(resume.currentTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 4) {
                    Image(systemName: "envelope")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(resume.contactInfo)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Divider() }

            // ── Resume sections ───────────────────────────────────────────
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(resume.sections) { section in
                        ResumeSectionView(section: section)
                    }

                    if !attachments.isEmpty {
                        Divider()
                        AttachmentGallery(attachments: attachments)
                    }
                }
                .padding(14)
            }
        }
        .frame(minWidth: 280)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

// MARK: - Resume Section

struct ResumeSectionView: View {
    let section: ResumeSection

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Section title bar
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor)
                    .frame(width: 3, height: 14)

                Text(section.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            Text(section.content)
                .font(.system(size: 11.5, design: .rounded))
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Attachment Gallery

struct AttachmentGallery: View {
    let attachments: [MessageAttachment]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Attached Documents", systemImage: "paperclip")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                spacing: 8
            ) {
                ForEach(attachments) { attachment in
                    ResumeAttachmentThumbnail(attachment: attachment)
                }
            }
        }
    }
}

// MARK: - Attachment Thumbnail

struct ResumeAttachmentThumbnail: View {
    let attachment: MessageAttachment
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isHovered
                          ? Color.accentColor.opacity(0.10)
                          : Color.secondary.opacity(0.08))
                    .frame(height: 72)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(
                                isHovered ? Color.accentColor.opacity(0.4) : Color.clear,
                                lineWidth: 1
                            )
                    )

                Image(systemName: fileIcon(for: attachment.mimeType))
                    .font(.system(size: 24))
                    .foregroundStyle(isHovered ? Color.accentColor : Color.secondary)
            }
            .animation(.easeInOut(duration: 0.15), value: isHovered)

            Text(attachment.fileName)
                .font(.caption2)
                .lineLimit(1)
                .foregroundStyle(.secondary)
        }
        .onHover { isHovered = $0 }
    }

    private func fileIcon(for mimeType: String) -> String {
        if mimeType.contains("pdf") { return "doc.text.fill" }
        if mimeType.contains("image") { return "photo.fill" }
        if mimeType.contains("word") || mimeType.contains("docx") { return "doc.richtext.fill" }
        if mimeType.contains("text") { return "doc.plaintext.fill" }
        return "doc.fill"
    }
}
