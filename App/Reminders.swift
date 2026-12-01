import SwiftUI
import UserNotifications

// MARK: - Reminders: real local notifications asking the user to take a measurement.
//
// No server, no account, no BP estimation involved -- just iOS's own notification system,
// scheduled locally on the phone. A reminder fires a local notification at a chosen time on
// chosen days of the week; tapping it opens the app to the same real capture screen Home's
// Measure button uses. Nothing here is faked: if notification permission is denied, the
// screen says so plainly instead of pretending reminders are set.

struct Reminder: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var hour: Int          // 0-23
    var minute: Int        // 0-59
    var weekdays: Set<Int> // 1 (Sun) ... 7 (Sat), matching Calendar's weekday
    var enabled: Bool = true

    var timeText: String {
        let c = DateComponents(hour: hour, minute: minute)
        let cal = Calendar.current
        let date = cal.date(from: c) ?? Date()
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    static let weekdaySymbols = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    var daysText: String {
        if weekdays.count == 7 { return "Every day" }
        let weekdaySet: Set<Int> = [2, 3, 4, 5, 6]
        let weekendSet: Set<Int> = [1, 7]
        if weekdays == weekdaySet { return "Weekdays" }
        if weekdays == weekendSet { return "Weekends" }
        if weekdays.isEmpty { return "Never (no days chosen)" }
        return weekdays.sorted().map { Reminder.weekdaySymbols[$0 - 1] }.joined(separator: ", ")
    }
}

/// Holds the reminder list, persists it, and keeps iOS's scheduled notifications in sync with it.
final class RemindersStore: ObservableObject {
    static let shared = RemindersStore()
    private let key = "hc_reminders_v1"

    @Published var reminders: [Reminder] = []
    @Published var authStatus: UNAuthorizationStatus = .notDetermined

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([Reminder].self, from: data) {
            reminders = saved
        }
        refreshAuthStatus()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(reminders) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func refreshAuthStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            DispatchQueue.main.async { self.authStatus = s.authorizationStatus }
        }
    }

    func requestAuthorization(completion: @escaping (Bool) -> Void = { _ in }) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                self.refreshAuthStatus()
                completion(granted)
            }
        }
    }

    func add(_ r: Reminder) {
        reminders.append(r)
        save()
        rescheduleAll()
    }

    func update(_ r: Reminder) {
        guard let i = reminders.firstIndex(where: { $0.id == r.id }) else { return }
        reminders[i] = r
        save()
        rescheduleAll()
    }

    func remove(_ r: Reminder) {
        reminders.removeAll { $0.id == r.id }
        save()
        rescheduleAll()
    }

    /// Cancels every reminder notification this app has scheduled, then re-schedules each
    /// enabled reminder's days from the current list. Simplest-correct approach: always
    /// rebuild from the saved list rather than trying to diff individual day changes.
    func rescheduleAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let ours = pending.filter { $0.identifier.hasPrefix("hc_reminder_") }.map { $0.identifier }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            for r in self.reminders where r.enabled {
                for day in r.weekdays {
                    var comps = DateComponents()
                    comps.hour = r.hour
                    comps.minute = r.minute
                    comps.weekday = day
                    let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                    let content = UNMutableNotificationContent()
                    content.title = "Time for your reading"
                    content.body = "Open HyperChat and take a measurement."
                    content.sound = .default
                    let id = "hc_reminder_\(r.id.uuidString)_\(day)"
                    center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                }
            }
        }
    }
}

struct RemindersTabView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var store = RemindersStore.shared
    @State private var showEditor = false
    @State private var editing: Reminder?

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Image(systemName: "bell.badge.fill").font(.system(size: 28)).foregroundColor(t.onAccent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Stay on track!").font(.headline).foregroundColor(t.onAccent)
                            Text("Set reminders for regular measurements.").font(.caption).foregroundColor(t.onAccent.opacity(0.85))
                        }
                        Spacer()
                    }
                    .padding(16).background(t.accent).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if store.authStatus == .denied {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notifications are off for HyperChat").font(.callout.weight(.semibold)).foregroundColor(t.text)
                            Text("Reminders are saved, but nothing will fire until you turn notifications on in Settings ▸ HyperChat ▸ Notifications.")
                                .font(.caption).foregroundColor(t.textFaint)
                        }
                        .padding(14).background(t.bg2).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else if store.authStatus == .notDetermined {
                        Button {
                            store.requestAuthorization()
                        } label: {
                            Text("Allow notifications").font(t.mono(12, weight: .semibold))
                                .foregroundColor(t.text)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(t.bg2).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(t.accentDim))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }

                    if store.reminders.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "bell").font(.system(size: 26)).foregroundColor(t.textFaint)
                            Text("No reminders yet").font(t.display(14, italic: true)).foregroundColor(t.textDim)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 50)
                    }

                    ForEach(store.reminders) { r in
                        Button { editing = r; showEditor = true } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(r.timeText).font(t.mono(16, weight: .semibold)).foregroundColor(t.text)
                                    Text(r.daysText).font(.caption).foregroundColor(t.textFaint)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { r.enabled },
                                    set: { v in var r2 = r; r2.enabled = v; store.update(r2) }
                                )).labelsHidden().tint(t.accent)
                            }
                            .padding(14).background(t.bg2).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        editing = nil
                        showEditor = true
                    } label: {
                        Text("ADD REMINDER").font(t.mono(12, weight: .semibold)).tracking(1.5)
                            .foregroundColor(t.text)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(t.bg2).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(t.accentDim))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(20)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle("Reminders")
        }
        .onAppear { store.refreshAuthStatus() }
        .sheet(isPresented: $showEditor) {
            ReminderEditorView(reminder: editing)
        }
    }
}

struct ReminderEditorView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var store = RemindersStore.shared
    @Environment(\.dismiss) private var dismiss

    let existing: Reminder?
    @State private var time: Date
    @State private var days: Set<Int>

    init(reminder: Reminder?) {
        existing = reminder
        let cal = Calendar.current
        if let r = reminder {
            _time = State(initialValue: cal.date(from: DateComponents(hour: r.hour, minute: r.minute)) ?? Date())
            _days = State(initialValue: r.weekdays)
        } else {
            _time = State(initialValue: Date())
            _days = State(initialValue: Set(1...7))
        }
    }

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            VStack(spacing: 20) {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()

                Text("DAYS").font(t.mono(10)).foregroundColor(t.textFaint).tracking(1.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    ForEach(1...7, id: \.self) { d in
                        Button {
                            if days.contains(d) { days.remove(d) } else { days.insert(d) }
                        } label: {
                            Text(Reminder.weekdaySymbols[d - 1]).font(t.mono(11, weight: .semibold))
                                .foregroundColor(days.contains(d) ? t.onAccent : t.text)
                                .frame(width: 40, height: 40)
                                .background(days.contains(d) ? t.accent : t.bg2)
                                .clipShape(Circle())
                        }
                    }
                }

                if let e = existing {
                    Button(role: .destructive) {
                        store.remove(e)
                        dismiss()
                    } label: {
                        Text("Delete reminder").font(.callout).foregroundColor(.red)
                    }
                    .padding(.top, 8)
                }

                Spacer()
            }
            .padding(20)
            .background(t.bg.ignoresSafeArea())
            .navigationTitle(existing == nil ? "New reminder" : "Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                        var r = existing ?? Reminder(hour: 0, minute: 0, weekdays: days)
                        r.hour = c.hour ?? 0
                        r.minute = c.minute ?? 0
                        r.weekdays = days
                        if existing == nil { store.add(r) } else { store.update(r) }
                        dismiss()
                    }
                    .disabled(days.isEmpty)
                }
            }
        }
        .tint(t.accent)
    }
}
