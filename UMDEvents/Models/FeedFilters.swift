import Foundation

struct FeedFilters {
    enum ReadState: Hashable { case all, unread, read }
    enum Period: Hashable { case any, week, month, upcoming, today, tomorrow, weekend }

    var source = ""
    var category = ""
    var readState: ReadState = .all
    var period: Period = .any

    var savedOnly = false
    var freeFoodOnly = false
    var fitsSchedule = false

    var isActive: Bool {
        savedOnly || freeFoodOnly || fitsSchedule || !source.isEmpty || !category.isEmpty || readState != .all || period != .any
    }

    func matches(_ article: Article, searchText: String, now: Date = .now, schedule: Schedule? = nil,
                 disabledSourceIDs: Set<String> = []) -> Bool {
        // Bookmarks outlive the source they came from.
        if !savedOnly && disabledSourceIDs.contains(article.sourceID) { return false }
        if article.isCancelled && (!savedOnly || fitsSchedule) { return false }
        if savedOnly && !article.isSaved { return false }
        if freeFoodOnly && !article.hasFreeFood { return false }
        if fitsSchedule && !article.scheduleStatus(in: schedule).fits { return false }
        if period != .week, period != .month, !savedOnly, let start = article.eventStart,
           EventPlanning.end(start: start, end: article.eventEnd) <= now { return false }
        guard source.isEmpty || article.sourceName == source,
              category.isEmpty || article.categoryRaw == category else { return false }
        if readState == .read && !article.isRead { return false }
        if readState == .unread && article.isRead { return false }
        switch period {
        case .any: break
        case .week, .month:
            let days = period == .week ? 7 : 30
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: now) ?? now
            let date = article.eventStart ?? article.published
            guard date >= cutoff && date <= now else { return false }
        case .today, .tomorrow, .weekend:
            guard let start = article.eventStart else { return false }
            var campus = Calendar(identifier: .gregorian)
            campus.timeZone = ICalParser.defaultTimeZone
            if period == .weekend {
                let daysToSaturday = (7 - campus.component(.weekday, from: now)) % 7
                let offset = campus.component(.weekday, from: now) == 1 ? -1 : daysToSaturday
                guard let saturday = campus.date(byAdding: .day, value: offset, to: campus.startOfDay(for: now)),
                      let monday = campus.date(byAdding: .day, value: 2, to: saturday),
                      (saturday..<monday).contains(start) else { return false }
            } else {
                guard let day = campus.date(byAdding: .day, value: period == .today ? 0 : 1, to: now),
                      campus.isDate(start, inSameDayAs: day) else { return false }
            }
        case .upcoming:
            guard let start = article.eventStart, start >= now else { return false }
        }
        let terms = searchText.split(whereSeparator: { $0.isWhitespace })
        if terms.isEmpty { return true }
        let text = [article.title, article.listTitle, article.rawSummary, article.aiSummary ?? "",
                    article.content ?? "", article.translatedSummary ?? "", article.sourceName,
                    article.location ?? ""].joined(separator: " ")
        return terms.allSatisfy { text.localizedStandardContains(String($0)) }
    }
}
