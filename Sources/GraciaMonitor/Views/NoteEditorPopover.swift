import SwiftUI
import GraciaMonitorCore

private final class NoteDraftState: ObservableObject {
    @Published var draft: String

    init(initialNote: String) {
        self.draft = initialNote
    }
}

struct NoteEditorPopover: View {
    let title: String
    let language: ResolvedLanguage
    @StateObject private var state: NoteDraftState
    let onSave: (String) -> Void
    let onCancel: () -> Void

    init(
        title: String,
        initialNote: String,
        language: ResolvedLanguage,
        onSave: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.title = title
        self.language = language
        self._state = StateObject(wrappedValue: NoteDraftState(initialNote: initialNote))
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(language == .ru ? "Заметка" : "Note")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.textPrimary)

            Text(title)
                .font(.system(size: 11))
                .foregroundColor(Theme.textMuted)
                .lineLimit(1)

            TextEditor(text: $state.draft)
                .font(.system(size: 12))
                .foregroundColor(Theme.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(width: 260, height: 84)
                .background(Theme.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Theme.border, lineWidth: 1)
                )

            HStack {
                if !state.draft.isEmpty {
                    Button(language == .ru ? "Очистить" : "Clear") {
                        onSave("")
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.warning)
                }

                Spacer()

                Button(language == .ru ? "Отмена" : "Cancel") {
                    onCancel()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(language == .ru ? "Сохранить" : "Save") {
                    onSave(state.draft)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(Theme.statusRunning)
            }
        }
        .padding(12)
        .background(Theme.surface)
    }
}
