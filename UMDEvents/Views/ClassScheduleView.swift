import SwiftUI

struct ClassScheduleView: View {
    @Environment(AppSettings.self) private var settings
    private let terms = AcademicTerm.current()
    @State private var term = AcademicTerm.current().first { $0.id.hasSuffix("01") || $0.id.hasSuffix("08") }?.id ?? ""
    @State private var text = ""
    @State private var results: [ClassSection] = []
    @State private var message: String?
    @State private var isSearching = false

    var body: some View {
        Form {
            if !settings.classes.isEmpty {
                Section("My Classes") {
                    ForEach(settings.classes) { section in
                        SectionRow(section: section, term: terms.first { $0.id == section.term })
                    }
                    .onDelete { settings.classes.remove(atOffsets: $0) }
                }
            }

            Section {
                Picker("Term", selection: $term) {
                    ForEach(terms) { Text($0.title).tag($0.id) }
                }
                HStack {
                    TextField("Course, like CMSC132", text: $text)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit(search)
                    if isSearching {
                        ProgressView()
                    } else {
                        Button("Find Sections", systemImage: "magnifyingglass", action: search)
                            .labelStyle(.iconOnly)
                            .disabled(text.isEmpty)
                    }
                }
                if let message { Text(message).foregroundStyle(.secondary) }
            } header: {
                Text("Add a Class")
            } footer: {
                Text("Sections come from umd.io, an unofficial copy of the Schedule of Classes. Only the course and term are sent, and your schedule stays on this iPhone. If a class time changes, add the section again. Final exams aren’t included.")
            }

            if !results.isEmpty {
                Section("Sections") {
                    ForEach(results) { section in
                        Button { toggle(section) } label: {
                            HStack {
                                SectionRow(section: section, term: nil)
                                Spacer()
                                if isAdded(section) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityLabel("Added")
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(section.meetings.isEmpty)
                    }
                }
            }
        }
        .navigationTitle("Class Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: term) { _, _ in
            results = []
            message = nil
        }
    }

    private func isAdded(_ section: ClassSection) -> Bool { settings.classes.contains { $0.id == section.id } }

    private func toggle(_ section: ClassSection) {
        if isAdded(section) {
            settings.classes.removeAll { $0.id == section.id }
        } else {
            settings.addClass(section)
        }
    }

    private func search() {
        guard !isSearching else { return }
        results = []
        guard let query = CourseCatalog.query(text) else {
            message = String(localized: "Enter a course code like CMSC132 or CMSC132-0101.")
            return
        }
        message = nil
        isSearching = true
        let term = term
        Task {
            defer { isSearching = false }
            do {
                let found = try await CourseCatalog.sections(query, term: term)
                guard term == self.term else { return }
                results = found
                if found.isEmpty { message = String(localized: "No sections found for \(query.course) this term.") }
            } catch {
                message = String(localized: "Couldn’t load sections. Try again later.")
            }
        }
    }
}

private struct SectionRow: View {
    let section: ClassSection
    /// Shown for saved classes, which can be from different terms.
    let term: AcademicTerm?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: "\(section.course)-\(section.number)").font(.headline)
            if let term { Text(term.title).font(.caption).foregroundStyle(.secondary) }
            if !section.instructors.isEmpty {
                Text(section.instructors.formatted()).font(.subheadline).foregroundStyle(.secondary)
            }
            if section.meetings.isEmpty {
                Text("No set meeting time").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(section.meetings, id: \.self) { meeting in
                Text(verbatim: "\(meeting.days) \(meeting.time) · \(meeting.place)").font(.subheadline)
            }
        }
    }
}

extension ClassSection.Meeting {
    var days: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        return weekdays.map { symbols[$0 - 1] }.formatted(.list(type: .and, width: .narrow))
    }

    var time: String {
        var style = Date.IntervalFormatStyle.interval.hour().minute()
        style.timeZone = .gmt
        let midnight = Date(timeIntervalSince1970: 0)
        return (midnight.addingTimeInterval(Double(start) * 60)..<midnight.addingTimeInterval(Double(end) * 60))
            .formatted(style)
    }
}
