import SwiftUI

struct EditorView: View {
    @State var event: Event
    let isNew: Bool
    let onSave: (Event) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Titolo", text: $event.title)
                }

                Section {
                    Toggle("Tutto il giorno", isOn: $event.isAllDay)
                    DatePicker("Inizio",
                               selection: $event.start,
                               displayedComponents: event.isAllDay ? .date : [.date, .hourAndMinute])
                    DatePicker("Fine",
                               selection: $event.end,
                               in: event.start...,
                               displayedComponents: event.isAllDay ? .date : [.date, .hourAndMinute])
                }

                Section {
                    Picker("Avviso", selection: $event.alert) {
                        ForEach(Alert.allCases) { Text($0.label).tag($0) }
                    }
                    HStack {
                        Text("Colore")
                        Spacer()
                        ForEach(EventColor.allCases) { c in
                            Circle()
                                .fill(c.color)
                                .frame(width: 26, height: 26)
                                .overlay(
                                    Circle().stroke(Color.primary, lineWidth: event.color == c ? 2.5 : 0)
                                        .padding(-3)
                                )
                                .padding(.horizontal, 3)
                                .onTapGesture { event.color = c }
                        }
                    }
                }

                Section("Note") {
                    TextField("Aggiungi note", text: $event.notes, axis: .vertical)
                        .lineLimit(3...8)
                }

                if !isNew {
                    Section {
                        Button("Elimina evento", role: .destructive, action: onDelete)
                    }
                }
            }
            .navigationTitle(isNew ? "Nuovo evento" : "Modifica evento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { onSave(event) }
                        .disabled(event.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            // Mantiene la fine sempre dopo l'inizio.
            .onChange(of: event.start) { _, newStart in
                if event.end < newStart {
                    event.end = newStart.addingTimeInterval(3600)
                }
            }
        }
    }
}

#Preview {
    EditorView(
        event: Event(start: Date(), end: Date().addingTimeInterval(3600)),
        isNew: true,
        onSave: { _ in },
        onDelete: {},
        onCancel: {}
    )
}
