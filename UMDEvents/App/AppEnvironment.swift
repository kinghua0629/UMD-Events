import Foundation
import Observation
import SwiftData

/// App-wide services and refresh state.
@Observable @MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored private let pipeline: RefreshPipeline

    private(set) var isRefreshing = false
    private(set) var lastRefresh: Date?
    private(set) var lastFailures: [String: String] = [:]
    /// Pending deep link from a tapped notification.
    var pendingArticleID: String?
    /// Building Siri was asked to show on the campus map.
    var pendingBuildingID: String?

    private init() {
        do {
            container = try ModelContainer(for: Article.self, configurations: ModelConfiguration(groupContainer: .none))
        } catch {
            print("Persistent store failed (\(error)); falling back to in-memory store")
            container = try! ModelContainer(for: Article.self,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        pipeline = RefreshPipeline(modelContainer: container)
    }

    var isStale: Bool {
        guard let lastRefresh else { return true }
        return Date().timeIntervalSince(lastRefresh) > 15 * 60
    }

    func refresh(summarizeLimit: Int) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let settings = AppSettings.shared
        let report = await pipeline.refresh(
            sources: settings.enabledSources,
            knownSourceIDs: settings.knownSourceIDs,
            notifyCategories: settings.notifyCategories,
            notifySavedChanges: settings.notifySavedChanges,
            notifyAlerts: settings.notifySafetyAlerts,
            summarizeLimit: summarizeLimit)
        settings.knownSourceIDs.formUnion(report.succeededSourceIDs)
        lastFailures = report.failures
        lastRefresh = .now
        WidgetPublisher.publish(container: container, sources: settings.enabledSources)
        await syncReminders()
    }

    func toggleSaved(_ article: Article) {
        article.isSaved.toggle()
        // Save now: reminders and the refresh pipeline read from the store.
        try? container.mainContext.save()
        if article.eventStart != nil { Task { await syncReminders() } }
    }

    func syncReminders() async {
        let settings = AppSettings.shared
        await EventReminders.sync(
            container: container, lead: settings.eventReminderLead,
            exams: FinalExam.all(for: settings.classes), examLead: settings.examReminderLead)
    }

    /// On-demand summary for the article currently on screen.
    func summarize(_ article: Article) async {
        guard Summarizer.isAvailable, !article.hasAISummary, !article.isSafetyAlert else { return }
        if !article.enriched {
            await article.enrich()
            guard article.enriched else { return }
        }
        do {
            let summary = try await Summarizer.shared.summarize(title: article.title, text: article.textForSummary)
            article.apply(summary: summary, language: Summarizer.outputLocale.identifier)
        } catch {
            // Leaving the screen cancels the request; that isn't a failed attempt.
            if !Summarizer.isTemporary(error), !Task.isCancelled { article.summaryAttempts += 1 }
        }
        try? container.mainContext.save()
    }

    func deleteArticles(fromSource sourceID: String) {
        try? container.mainContext.delete(model: Article.self, where: #Predicate { $0.sourceID == sourceID })
        try? container.mainContext.save()
        Task { await syncReminders() }
    }
}
