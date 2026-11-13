import SwiftUI

struct MonthView: View {
    @EnvironmentObject var store: Store
    @State private var month = Date()
    @State private var selected = Date()
    @State private var editing: Event?

    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                weekdayRow
                grid
                    .gesture(
                        DragGesture(minimumDistance: 30).onEnded { v in
                            guard abs(v.translation.width) > abs(v.translation.height) else { return }
                            changeMonth(v.translation.width < 0 ? 1 : -1)
                        }
                    )
                Divider().padding(.top, 6)
                dayList
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Text("Calendario").font(.headline) }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Oggi") {
                        withAnimation { month = Date(); selected = Date() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = newEvent() } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { e in
                EditorView(event: e,
                           isNew: !store.exists(e),
                           onSave: { store.upsert($0); editing = nil },
                           onDelete: { store.delete(e); editing = nil },
                           onCancel: { editing = nil })
            }
        }
    }

    // MARK: Intestazione e griglia

    private var header: some View {
        HStack {
            Text(month.formatted(.dateTime.month(.wide).year()).capitalized)
                .font(.title2.bold())
            Spacer()
            Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
            Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
                .padding(.leading, 12)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var weekdayRow: some View {
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let shift = cal.firstWeekday - 1
        let ordered = Array(symbols[shift...] + symbols[..<shift])
        return HStack(spacing: 0) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, s in
                Text(s.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8)
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(Array(days().enumerated()), id: \.offset) { _, day in
                if let day {
                    DayCell(date: day,
                            isSelected: cal.isDate(day, inSameDayAs: selected),
                            isToday: cal.isDateInToday(day),
                            colors: dotColors(for: day))
                        .onTapGesture { selected = day }
                } else {
                    Color.clear.frame(height: 48)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    // MARK: Elenco del giorno

    private var dayList: some View {
        let items = store.events(on: selected)
        return VStack(alignment: .leading, spacing: 0) {
            Text(selected.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                .font(.headline)
                .padding([.horizontal, .top])
                .padding(.bottom, 6)
            if items.isEmpty {
                Spacer()
                Text("Nessun evento")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List {
                    ForEach(items) { e in
                        EventRow(event: e, day: selected)
                            .contentShape(Rectangle())
                            .onTapGesture { editing = e }
                            .swipeActions {
                                Button("Elimina", role: .destructive) { store.delete(e) }
                            }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    // MARK: Utilità

    private func changeMonth(_ delta: Int) {
        if let m = cal.date(byAdding: .month, value: delta, to: month) {
            withAnimation { month = m }
        }
    }

    private func days() -> [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: month),
              let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let first = interval.start
        let weekday = cal.component(.weekday, from: first)
        let offset = (weekday - cal.firstWeekday + 7) % 7
        var result: [Date?] = Array(repeating: nil, count: offset)
        for d in range {
            result.append(cal.date(byAdding: .day, value: d - 1, to: first))
        }
        return result
    }

    private func dotColors(for day: Date) -> [Color] {
        var seen: [EventColor] = []
        for e in store.events(on: day) where !seen.contains(e.color) { seen.append(e.color) }
        return seen.prefix(3).map(\.color)
    }

    private func newEvent() -> Event {
        let now = Date()
        let nextHour = cal.date(bySetting: .minute, value: 0, of: now.addingTimeInterval(3600)) ?? now
        let start = cal.date(bySettingHour: cal.component(.hour, from: nextHour),
                             minute: 0, second: 0, of: selected) ?? selected
        return Event(start: start, end: start.addingTimeInterval(3600))
    }
}

// MARK: - Cella del giorno

struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let colors: [Color]

    var body: some View {
        VStack(spacing: 3) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.body.weight(isToday ? .bold : .regular))
                .foregroundStyle(isSelected ? Color.white : (isToday ? Color.red : Color.primary))
                .frame(width: 34, height: 34)
                .background(
                    Circle().fill(isSelected ? (isToday ? Color.red : Color.accentColor) : Color.clear)
                )
            HStack(spacing: 3) {
                ForEach(Array(colors.enumerated()), id: \.offset) { _, c in
                    Circle().fill(c).frame(width: 5, height: 5)
                }
            }
            .frame(height: 5)
        }
        .frame(height: 48)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

// MARK: - Riga evento

struct EventRow: View {
    let event: Event
    let day: Date

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color.color)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title.isEmpty ? "(Senza titolo)" : event.title)
                    .font(.body.weight(.medium))
                Text(timeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !event.notes.isEmpty {
                    Text(event.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }

    private var timeText: String {
        if event.isAllDay { return "Tutto il giorno" }
        let cal = Calendar.current
        let s = event.start.formatted(date: .omitted, time: .shortened)
        let e = event.end.formatted(date: .omitted, time: .shortened)
        if cal.isDate(event.start, inSameDayAs: event.end) { return "\(s) – \(e)" }
        if cal.isDate(day, inSameDayAs: event.start) { return "Dalle \(s)" }
        if cal.isDate(day, inSameDayAs: event.end) { return "Fino alle \(e)" }
        return "Tutto il giorno"
    }
}

#Preview {
    MonthView()
        .environmentObject(Store())
}
