//
//  JDEditView.swift
//  HRBot
//

import SwiftUI

struct JDEditView: View {
    @Binding var jdDocument: JDDocument
    @Environment(\.dismiss) var dismiss

    @State private var draftJD: JDDocument
    @State private var validationError: String?

    init(jdDocument: Binding<JDDocument>) {
        self._jdDocument = jdDocument
        self._draftJD = State(initialValue: jdDocument.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Edit Job Description")
                    .font(.title2.weight(.bold))
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    saveChanges()
                }
                .buttonStyle(.borderedProminent)
                .disabled(validationError != nil)
            }
            .padding()
            .overlay(alignment: .bottom) { Divider() }

            if let error = validationError {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                    Spacer()
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }

            Form {
                Section(header: Text("General Info")) {
                    TextField("Job Title", text: $draftJD.title)
                        .onChange(of: draftJD.title) { _, _ in validate() }
                    TextField("Department", text: $draftJD.department)
                        .onChange(of: draftJD.department) { _, _ in validate() }
                }

                Section(header: Text("Responsibilities")) {
                    ForEach($draftJD.structuredJD.responsibilities) { $item in
                        JDItemEditRow(item: $item)
                    }
                    .onDelete { indices in
                        draftJD.structuredJD.responsibilities.remove(atOffsets: indices)
                        validate()
                    }

                    Button("Add Responsibility") {
                        draftJD.structuredJD.responsibilities.append(JobDescription.JDItem(id: UUID(), text: "", priority: .important, keywords: [], category: "Responsibilities"))
                        validate()
                    }
                }

                Section(header: Text("Required Skills")) {
                    ForEach($draftJD.structuredJD.requiredSkills) { $item in
                        JDItemEditRow(item: $item)
                    }
                    .onDelete { indices in
                        draftJD.structuredJD.requiredSkills.remove(atOffsets: indices)
                        validate()
                    }

                    Button("Add Skill") {
                        draftJD.structuredJD.requiredSkills.append(JobDescription.JDItem(id: UUID(), text: "", priority: .critical, keywords: [], category: "Skills"))
                        validate()
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 500, minHeight: 600)
        .onAppear { validate() }
    }

    private func validate() {
        if draftJD.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            validationError = "Job Title is required."
            return
        }
        if draftJD.department.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            validationError = "Department is required."
            return
        }
        if draftJD.structuredJD.responsibilities.isEmpty {
            validationError = "At least one responsibility is required."
            return
        }
        for resp in draftJD.structuredJD.responsibilities {
            if resp.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                validationError = "Responsibility text cannot be empty."
                return
            }
        }
        for skill in draftJD.structuredJD.requiredSkills {
            if skill.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                validationError = "Skill text cannot be empty."
                return
            }
        }
        validationError = nil
    }

    private func saveChanges() {
        validate()
        if validationError == nil {
            jdDocument = draftJD
            dismiss()
        }
    }
}

struct JDItemEditRow: View {
    @Binding var item: JobDescription.JDItem

    var body: some View {
        HStack {
            TextField("Description", text: $item.text)
                .textFieldStyle(.roundedBorder)

            Picker("Priority", selection: Binding(
                get: { item.priority },
                set: { newPriority in item = JobDescription.JDItem(id: item.id, text: item.text, priority: newPriority, keywords: item.keywords, category: item.category) }
            )) {
                Text("Critical").tag(JobDescription.JDItem.Priority.critical)
                Text("Important").tag(JobDescription.JDItem.Priority.important)
                Text("Nice to Have").tag(JobDescription.JDItem.Priority.niceToHave)
            }
            .labelsHidden()
            .frame(width: 120)
        }
    }
}
