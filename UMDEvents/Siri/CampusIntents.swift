import AppIntents
import SwiftData
import SwiftUI

// Siri and the Shortcuts app run these. Spoken phrases are in CampusShortcuts.swift.

struct CampusEventsIntent: AppIntent {
    static let title: LocalizedStringResource = "Campus Events"
    static let description = IntentDescription("Tells you which campus events are coming up.")

    @Parameter(title: "Day", default: .today) var day: EventDay

    static var parameterSummary: some ParameterSummary { Summary("Campus events: \(\.$day)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let answer = CampusAnswers.events(try storedArticles(), day: day, disabled: AppSettings.shared.disabledSourceIDs)
        return .result(dialog: "\(answer.text)", view: AnswerRows(rows: answer.rows))
    }
}

struct FreeFoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Free Food on Campus"
    static let description = IntentDescription("Finds upcoming campus events with free food.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let answer = CampusAnswers.freeFood(try storedArticles(), disabled: AppSettings.shared.disabledSourceIDs)
        return .result(dialog: "\(answer.text)", view: AnswerRows(rows: answer.rows))
    }
}

struct CampusNewsIntent: AppIntent {
    static let title: LocalizedStringResource = "Campus News"
    static let description = IntentDescription("Reads the latest campus headlines.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let answer = CampusAnswers.news(try storedArticles(), disabled: AppSettings.shared.disabledSourceIDs)
        return .result(dialog: "\(answer.text)", view: AnswerRows(rows: answer.rows))
    }
}

struct NextClassIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Class"
    static let description = IntentDescription("Tells you when and where your next class is.")
    // Says where the user will be, so not from a locked iPhone.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let (answer, building) = CampusAnswers.nextClass(AppSettings.shared.classes)
        return .result(dialog: "\(answer.text)", view: BuildingButton(building: building))
    }
}

struct FinalExamsIntent: AppIntent {
    static let title: LocalizedStringResource = "Final Exams"
    static let description = IntentDescription("Tells you when your final exams are.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let answer = CampusAnswers.finalExams(AppSettings.shared.classes)
        return .result(dialog: "\(answer.text)", view: AnswerRows(rows: answer.rows))
    }
}

struct ShowBuildingIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Building on Campus Map"
    static let description = IntentDescription("Opens the campus map on a building.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Building", requestValueDialog: "Which building?") var building: BuildingEntity

    static var parameterSummary: some ParameterSummary { Summary("Show \(\.$building) on the campus map") }

    init() {}
    init(building: CampusBuilding) { self.building = BuildingEntity(building) }

    @MainActor func perform() async throws -> some IntentResult {
        AppEnvironment.shared.pendingBuildingID = building.id
        return .result()
    }
}

/// Opens a story from a row in Siri's answer.
struct OpenStoryIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Story"
    static let supportedModes: IntentModes = .foreground
    static let isDiscoverable = false

    @Parameter(title: "Story") var id: String

    init() {}
    init(id: String) { self.id = id }

    @MainActor func perform() async throws -> some IntentResult {
        AppEnvironment.shared.pendingArticleID = id
        return .result()
    }
}

/// A fresh context sees what a background refresh just saved.
@MainActor private func storedArticles() throws -> [Article] {
    try ModelContext(AppEnvironment.shared.container).fetch(FetchDescriptor<Article>())
}

// MARK: - Buildings

struct BuildingEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Building"
    static let defaultQuery = BuildingQuery()

    let id: String
    private let name: String
    private let code: String
    private let aliases: [String]

    init(_ building: CampusBuilding) {
        id = building.id
        name = building.name
        code = building.code
        aliases = building.aliases
    }

    var displayRepresentation: DisplayRepresentation {
        // Siri matches the synonyms too, so "Iribe" and "IRB" both work.
        DisplayRepresentation(
            title: "\(name)", subtitle: code.isEmpty ? nil : "\(code)",
            synonyms: (aliases + (code.isEmpty ? [] : [code])).map { "\($0)" })
    }
}

struct BuildingQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [BuildingEntity] {
        CampusBuilding.all.filter { identifiers.contains($0.id) }.map(BuildingEntity.init)
    }

    func entities(matching string: String) async throws -> [BuildingEntity] {
        CampusBuilding.search(string).map(BuildingEntity.init)
    }

    func suggestedEntities() async throws -> [BuildingEntity] { CampusBuilding.all.map(BuildingEntity.init) }
}

// MARK: - What Siri shows

private struct AnswerRows: View {
    let rows: [CampusAnswer.Row]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(rows) { row in
                if row.opensStory {
                    Button(intent: OpenStoryIntent(id: row.id)) { label(row) }
                        .buttonStyle(.plain)
                } else {
                    label(row)
                }
            }
        }
        .padding(rows.isEmpty ? 0 : 16)
    }

    private func label(_ row: CampusAnswer.Row) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(row.title).font(.headline).lineLimit(2)
            if !row.detail.isEmpty {
                Text(row.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

private struct BuildingButton: View {
    let building: CampusBuilding?

    var body: some View {
        if let building {
            Button(intent: ShowBuildingIntent(building: building)) {
                Label(building.name, systemImage: "map").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .padding()
        }
    }
}
