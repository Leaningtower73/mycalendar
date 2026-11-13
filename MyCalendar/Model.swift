import SwiftUI
import UserNotifications
import Combine

// MARK: - Colori

enum EventColor: Int, Codable, CaseIterable, Identifiable {
    case blue, red, green, orange, purple, pink

    var id: Int { rawValue }

    var color: Color {
        switch self {
        case .blue: return .blue
        case .red: return .red
        case .green: return .green
        case .orange: return .orange
        case .purple: return .purple
        case .pink: return .pink
        }
    }
}

// MARK: - Avviso

enum Alert: Int, Codable, CaseIterable, Identifiable {
    case none = -1
    case atTime = 0
    case min5 = 5
    case min15 = 15
    case hour1 = 60
    case day1 = 1440

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none: return "Nessuno"
        case .atTime: return "All'ora dell'evento"
        case .min5: return "5 minuti prima"
        case .min15: return "15 minuti prima"
        case .hour1: return "1 ora prima"
        case .day1: return "1 giorno prima"
        }
    }
}

// MARK: - Evento

struct Event: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String = ""
    var notes: String = ""
    var start: Date
    var end: Date
    var isAllDay: Bool = false
    var color: EventColor = .blue
    var alert: Alert = .min15
}

// MARK: - Store

@MainActor
final class Store: ObservableObject {
    @Published var events: [Event] = [] {
        didSet { save(); scheduleNotifications() }
    }

    private let url: URL
    private let cal = Calendar.current

    init() {
        let dir = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("events.json")
        load()
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // Persistenza

    private func load() {
        guard let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([Event].self, from: data) else { return }
        events = items
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // Notifiche (iOS ne consente al massimo 64 in attesa: teniamo le più vicine)

    private func scheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let upcoming = events
            .compactMap { e -> (Event, Date)? in
                guard e.alert != .none else { return nil }
                let base = e.isAllDay ? cal.date(bySettingHour: 9, minute: 0, second: 0, of: e.start) ?? e.start : e.start
                let fire = base.addingTimeInterval(-Double(e.alert.rawValue) * 60)
                return fire > Date() ? (e, fire) : nil
            }
            .sorted { $0.1 < $1.1 }
            .prefix(60)

        for (e, fire) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = e.title.isEmpty ? "Evento" : e.title
            content.body = e.isAllDay
                ? "Tutto il giorno"
                : e.start.formatted(date: .omitted, time: .shortened)
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: e.id.uuidString, content: content, trigger: trigger))
        }
    }

    // Operazioni

    func upsert(_ event: Event) {
        if let i = events.firstIndex(where: { $0.id == event.id }) {
            events[i] = event
        } else {
            events.append(event)
        }
    }

    func delete(_ event: Event) {
        events.removeAll { $0.id == event.id }
    }

    func exists(_ event: Event) -> Bool {
        events.contains { $0.id == event.id }
    }

    /// Eventi che cadono in un certo giorno (compresi quelli su più giorni).
    func events(on day: Date) -> [Event] {
        let startOfDay = cal.startOfDay(for: day)
        let endOfDay = cal.date(byAdding: .day, value: 1, to: startOfDay)!
        return events
            .filter { $0.start < endOfDay && max($0.end, $0.start) >= startOfDay }
            .sorted {
                if $0.isAllDay != $1.isAllDay { return $0.isAllDay }
                return $0.start < $1.start
            }
    }
}
