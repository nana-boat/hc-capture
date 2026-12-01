import SwiftUI

// MARK: - People: who is using the phone right now.
//
// The hybrid calibration plan needs each person's own demographic info (for the population
// starting curve) and their own readings (for the per-person adjustment, once a cuff reading
// is added later). This file is the plumbing for that: a person's basic info, which person is
// "active", and a lightweight mapping from a saved recording's folder name to the person who
// made it. No blood pressure math lives here -- this only tracks whose data is whose.

enum Sex: String, CaseIterable, Identifiable, Codable {
    case female, male, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .female: return "Female"
        case .male: return "Male"
        case .other: return "Other / prefer not to say"
        }
    }
}

struct Person: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var age: Int?
    var sex: Sex?
    var createdAt: Date = Date()
}

/// The list of people using this phone, and which one is active. Persisted locally only --
/// there is no account and no server, same as the rest of this app.
final class PeopleStore: ObservableObject {
    static let shared = PeopleStore()
    private let peopleKey = "hc_people_v1"
    private let activeKey = "hc_active_person_v1"

    @Published var people: [Person] = []
    @Published var activeID: UUID?

    private init() {
        if let data = UserDefaults.standard.data(forKey: peopleKey),
           let saved = try? JSONDecoder().decode([Person].self, from: data) {
            people = saved
        }
        if let raw = UserDefaults.standard.string(forKey: activeKey), let id = UUID(uuidString: raw) {
            activeID = id
        } else {
            activeID = people.first?.id
        }
    }

    var active: Person? { people.first { $0.id == activeID } }

    private func save() {
        if let data = try? JSONEncoder().encode(people) {
            UserDefaults.standard.set(data, forKey: peopleKey)
        }
    }

    func add(_ p: Person) {
        people.append(p)
        save()
        if activeID == nil { setActive(p.id) }
    }

    func update(_ p: Person) {
        guard let i = people.firstIndex(where: { $0.id == p.id }) else { return }
        people[i] = p
        save()
    }

    func remove(_ p: Person) {
        people.removeAll { $0.id == p.id }
        save()
        if activeID == p.id { activeID = people.first?.id }
        UserDefaults.standard.set(activeID?.uuidString, forKey: activeKey)
    }

    func setActive(_ id: UUID) {
        activeID = id
        UserDefaults.standard.set(id.uuidString, forKey: activeKey)
    }
}

/// Folder name -> person id, for recordings made through the consumer Measure flow. A recording
/// made through hc_capture's own dev/test screens is never tagged, so it simply does not show up
/// in the consumer Home/History/Insights/Reports -- that is intentional, not a bug: those screens
/// are for the active person's own data, and the dev tool is a separate, unchanged lab instrument.
final class RecordingOwnership {
    static let shared = RecordingOwnership()
    private let key = "hc_recording_owner_v1"

    private var map: [String: String] {
        get { (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    func assign(folder: String, person: UUID) {
        var m = map
        m[folder] = person.uuidString
        map = m
    }

    func personID(for folder: String) -> UUID? {
        map[folder].flatMap { UUID(uuidString: $0) }
    }
}

// MARK: - Add / edit a person

struct AddPersonView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var store = PeopleStore.shared
    @Environment(\.dismiss) private var dismiss

    let existing: Person?
    let isFirstPerson: Bool
    @State private var name: String
    @State private var ageText: String
    @State private var sex: Sex?

    init(existing: Person? = nil, isFirstPerson: Bool = false) {
        self.existing = existing
        self.isFirstPerson = isFirstPerson
        _name = State(initialValue: existing?.name ?? "")
        _ageText = State(initialValue: existing?.age.map { String($0) } ?? "")
        _sex = State(initialValue: existing?.sex)
    }

    var body: some View {
        let t = themeStore.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if isFirstPerson {
                        Text("Who's using this phone?").font(t.heading(24)).foregroundColor(t.text)
                        Text("Add yourself first. You can add more people later from More ▸ People.")
                            .font(.subheadline).foregroundColor(t.textDim)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("NAME").font(t.mono(10)).foregroundColor(t.textFaint).tracking(1.5)
                        TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("AGE").font(t.mono(10)).foregroundColor(t.textFaint).tracking(1.5)
                        TextField("Age (optional)", text: $ageText).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("SEX").font(t.mono(10)).foregroundColor(t.textFaint).tracking(1.5)
                        Picker("Sex", selection: $sex) {
                            Text("Prefer not to say").tag(Sex?.none)
                            ForEach(Sex.allCases) { s in Text(s.title).tag(Sex?.some(s)) }
                        }
                        .pickerStyle(.menu).tint(t.accent)
                    }

                    Text("Age and sex are only used later, if you turn on blood pressure calibration, to give it a sensible starting point. They are not used for anything else, and nothing leaves this phone.")
                        .font(.caption).foregroundColor(t.textFaint)

                    Button {
                        var p = existing ?? Person(name: "")
                        p.name = name.trimmingCharacters(in: .whitespaces)
                        p.age = Int(ageText)
                        p.sex = sex
                        if existing == nil { store.add(p) } else { store.update(p) }
                        dismiss()
                    } label: {
                        Text(existing == nil ? "Add person" : "Save").font(.headline).foregroundColor(t.onAccent)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(name.trimmingCharacters(in: .whitespaces).isEmpty ? t.accent.opacity(0.4) : t.accent)
                            .clipShape(Capsule())
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(20)
            }
            .background(t.bg.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Add person" : "Edit person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isFirstPerson {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
        .tint(t.accent)
        .interactiveDismissDisabled(isFirstPerson)
    }
}

// MARK: - People list (switch / add / edit / remove)

struct PeopleListView: View {
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var store = PeopleStore.shared
    @State private var showAdd = false
    @State private var editing: Person?

    var body: some View {
        let t = themeStore.theme
        ScrollView {
            VStack(spacing: 10) {
                ForEach(store.people) { p in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(p.name).font(.callout.weight(.semibold)).foregroundColor(t.text)
                            let bits = [p.age.map { "\($0) yrs" }, p.sex?.title].compactMap { $0 }
                            if !bits.isEmpty {
                                Text(bits.joined(separator: " · ")).font(.caption).foregroundColor(t.textFaint)
                            }
                        }
                        Spacer()
                        if p.id == store.activeID {
                            StatusChip(text: "Active", color: t.good)
                        } else {
                            Button("Use this") { store.setActive(p.id) }
                                .font(.caption.weight(.semibold)).foregroundColor(t.accent)
                        }
                        Button { editing = p } label: {
                            Image(systemName: "pencil").foregroundColor(t.textFaint)
                        }
                        .padding(.leading, 6)
                    }
                    .shellCard(t, padding: 14)
                }

                Button { showAdd = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "person.badge.plus")
                        Text("Add person")
                    }
                    .font(.headline).foregroundColor(t.onAccent)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(t.accent).clipShape(Capsule())
                }
            }
            .padding(20)
        }
        .background(t.bg.ignoresSafeArea())
        .navigationTitle("People")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) { AddPersonView() }
        .sheet(item: $editing) { p in AddPersonView(existing: p) }
    }
}
