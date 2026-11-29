// The Apple example of spec/patterns/form.md, the pattern's code: below this comment, the document's swift block as it
// stands, which PatternExampleTests holds equal to this file. Change the two together.

import SwiftUI
import WestronUI

/// A framed field with what stands around it: its visible label above it, and under it its error, or its hint.
struct FormField<Field: View>: View {
    var label: LocalizedStringKey? = nil  // nil where the form's title names its one field
    var hint: LocalizedStringKey? = nil  // what a person needs to fill it, kept while they type
    // The product's sentence refusing what it holds; stands in the hint's place. A String, not a key: the product's
    // check makes it at run time, in the person's language, and the form shows it as it comes.
    var error: String? = nil
    @ViewBuilder let field: Field  // the TextField, named with the label's words

    var body: some View {
        VStack(alignment: .leading, spacing: .space75) {
            if let label {
                Text(label)
                    .textRole(.footnote.medium)
                    .foregroundStyle(.text.secondary)
                    .accessibilityHidden(true)  // the field carries the same words as its name
            }
            field
            if let error {
                HStack(alignment: .firstTextBaseline, spacing: .space50) {
                    Icon(.xmarkCircleFill).foregroundStyle(.status.danger.icon)
                    Text(error).foregroundStyle(.status.danger.text)
                }
                .textRole(.footnote.regular)
            } else if let hint {
                Text(hint)
                    .textRole(.footnote.regular)
                    .foregroundStyle(.text.secondary)
            }
        }
    }
}

/// The end of a form that is submitted: Cancel, then its one primary action; one under the other, each the form's
/// width, at the accessibility text sizes.
struct FormActions: View {
    let primary: LocalizedStringKey  // a verb for what the form does: "Add", "Create"
    var isLoading = false  // while the product saves
    let submit: () -> Void
    let cancel: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // One layout or the other around the same buttons, so that they keep their identity as the text size changes.
        let stacked = textSize.isAccessibilitySize
        let layout =
            stacked
            ? AnyLayout(VStackLayout(spacing: .space.withinGroup))
            : AnyLayout(HStackLayout(spacing: .space.withinGroup))
        layout {
            Button(action: cancel) { label("Cancel", wide: stacked) }
                .buttonStyle(.secondary, size: .m)
                #if !os(watchOS)
                    .keyboardShortcut(.cancelAction)  // Esc
                #endif
            Button(action: submit) { label(primary, wide: stacked) }
                .buttonStyle(.primary, size: .m)
                .loading(isLoading)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// A button's words; stacked, they take the form's width, and the button with them.
    private func label(_ words: LocalizedStringKey, wide: Bool) -> some View {
        Text(words).frame(maxWidth: wide ? .infinity : nil)
    }
}

/// The form's title, the first thing it reads.
struct FormTitle: View {
    let text: LocalizedStringKey  // what the form makes: "New task"

    var body: some View {
        Text(text)
            .textRole(.heading.medium)
            .foregroundStyle(.text.primary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The pilot's quick entry: one field that names a new task, and Add.
struct TaskEntryForm: View {
    @Binding var title: String
    @Binding var problem: String?  // shown under the field: what `add` last refused the title with
    var focusesOnAppear = true  // it opens to be typed in
    let add: () -> String?  // keeps the task and closes the sheet; or returns why not: "A title cannot be empty."
    let cancel: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: .space.withinGroup) {
            FormTitle(text: "New task")
            FormField(error: problem) {
                TextField("Title", text: $title, prompt: Text("Buy milk").foregroundStyle(.text.placeholder))
                    .textFieldStyle(.framed)
                    .accessibilityLabel("Title")
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(submit)
            }
            FormActions(primary: "Add", submit: submit, cancel: cancel)
                .padding(.top, .space.withinGroup)
        }
        .onChange(of: title) { problem = nil }  // a keystroke takes the sentence away
        .onAppear { if focusesOnAppear { focused = true } }
    }

    private func submit() {
        // What `add` returns, not what the binding reads back, which a product's model may not show until its next
        // update.
        let refusal = add()
        problem = refusal
        if let refusal {
            AccessibilityNotification.Announcement(refusal).post()
            focused = true
        }
    }
}

/// A technical product's form of several fields: a label on each, a hint, an optional field, and a save that waits.
struct ServiceDraft {
    enum Field: CaseIterable { case name, repository, branch }  // in the form's order
    var name = ""
    var repository = ""
    var branch = ""  // optional: the repository's default branch when empty

    subscript(field: Field) -> String {  // what the person typed in the field
        switch field {
        case .name: name
        case .repository: repository
        case .branch: branch
        }
    }
}

struct ServiceForm: View {
    @Binding var draft: ServiceDraft
    @Binding var errors: [ServiceDraft.Field: String]  // shown under the fields: what `check` last refused, by field
    var focusesOnAppear = true
    // The product's sentences refusing fields, none where it takes them: for a field as it is left, and on a submit.
    let check: () -> [ServiceDraft.Field: String]
    let save: () async -> Void  // keeps the draft `check` took and closes the sheet
    let cancel: () -> Void
    @State private var isSaving = false
    @FocusState private var focused: ServiceDraft.Field?

    var body: some View {
        VStack(alignment: .leading, spacing: .space.withinGroup) {
            FormTitle(text: "New service")
            FormField(label: "Name", error: errors[.name]) {
                TextField("Name", text: $draft.name, prompt: Text("billing").foregroundStyle(.text.placeholder))
                    .textFieldStyle(.framed)
                    .accessibilityLabel("Name")
                    .focused($focused, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focused = .repository }
            }
            FormField(label: "Repository", hint: "Deployments build from this address.", error: errors[.repository]) {
                TextField(
                    "Repository", text: $draft.repository,
                    prompt: Text("https://git.example.com/billing").foregroundStyle(.text.placeholder)
                )
                .textFieldStyle(.framed)
                .accessibilityLabel("Repository")
                #if os(iOS)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
                .focused($focused, equals: .repository)
                .submitLabel(.next)
                .onSubmit { focused = .branch }
            }
            FormField(
                label: "Branch (optional)", hint: "Without one, the repository’s default branch.",
                error: errors[.branch]
            ) {
                TextField("Branch", text: $draft.branch, prompt: Text("main").foregroundStyle(.text.placeholder))
                    .textFieldStyle(.framed)
                    .accessibilityLabel("Branch (optional)")
                    .autocorrectionDisabled()
                    .focused($focused, equals: .branch)
                    .submitLabel(.done)
                    .onSubmit(submit)
            }
            FormActions(primary: "Create", isLoading: isSaving, submit: submit, cancel: cancel)
                .padding(.top, .space.withinGroup)
        }
        .onChange(of: draft.name) { errors[.name] = nil }
        .onChange(of: draft.repository) { errors[.repository] = nil }
        .onChange(of: draft.branch) { errors[.branch] = nil }
        .onChange(of: focused) { left, now in checkOnLeaving(left, for: now) }
        .onAppear { if focusesOnAppear { focused = .name } }
    }

    /// A field the person leaves for another field with something typed in it is checked as they leave it, and its
    /// sentence shown and announced; the caret goes where they sent it. A field left empty waits for the submit, and so
    /// does one left for no field: the form going away, Cancel, or a button that takes the focus, whose submit checks.
    private func checkOnLeaving(_ field: ServiceDraft.Field?, for next: ServiceDraft.Field?) {
        guard let field, next != nil, !draft[field].isEmpty, let refusal = check()[field] else { return }
        guard errors[field] != refusal else { return }  // already shown and said
        errors[field] = refusal
        AccessibilityNotification.Announcement(refusal).post()
    }

    private func submit() {
        guard !isSaving else { return }  // Return while it saves
        // What `check` returns, not what the binding reads back, which a product's model may not show until its next
        // update.
        let refusals = check()
        errors = refusals
        // The first field in error takes the caret, and its sentence is announced; a refused draft does not load.
        if let field = ServiceDraft.Field.allCases.first(where: { refusals[$0] != nil }), let error = refusals[field] {
            AccessibilityNotification.Announcement(error).post()
            focused = field
            return
        }
        isSaving = true
        Task {
            await save()
            isSaving = false
        }
    }
}

/// The pilot's task card: the task's own title and notes, typed where they stand and kept as they are typed.
struct TaskCardFields: View {
    @Binding var title: String
    @Binding var notes: String
    var isNew = false  // a task just added: its empty title takes the caret
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: .space100) {
            TextField("Title", text: $title, prompt: Text("New task").foregroundStyle(.text.placeholder))
                .textFieldStyle(.inline)
                .accessibilityLabel("Title")
                .textRole(.heading.small)
                .foregroundStyle(.text.primary)
                .focused($titleFocused)
            TextField(
                "Notes", text: $notes, prompt: Text("Notes").foregroundStyle(.text.placeholder), axis: .vertical
            )
            .textFieldStyle(.inline)
            .accessibilityLabel("Notes")
            .textRole(.subheadline.regular)
            .foregroundStyle(.text.secondary)
        }
        .onAppear { if isNew { titleFocused = true } }
    }
}
