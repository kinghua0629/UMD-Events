import Foundation

struct FinalExam: Identifiable, Equatable, Sendable {
    /// "202701|CMSC132"
    let id: String
    let course: String
    let start: Date
    let end: Date

    var title: String { String(localized: "\(course) final exam") }

    func overlaps(_ other: FinalExam) -> Bool { id != other.id && start < other.end && other.start < end }

    /// Exams the Registrar's timetable gives for these classes, earliest first.
    static func all(for sections: [ClassSection]) -> [FinalExam] {
        sections.compactMap(FinalExam.init).sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    /// Nil when the timetable doesn't settle it. A missing time is better than a wrong one.
    init?(_ section: ClassSection) {
        guard let slot = ExamTimetable.all[section.term]?.slot(for: section),
            let start = slot.date(at: slot.start), let end = slot.date(at: slot.end)
        else { return nil }
        id = "\(section.term)|\(section.course)"
        course = section.course
        self.start = start
        self.end = end
    }
}

/// Exam times from https://registrar.umd.edu/registration/register-classes/final-exams (checked 2026-12-26).
/// Each term's page appears a few months ahead; add it here together with the dates in `AcademicTerm`.
struct ExamTimetable: Sendable {
    struct Slot: Hashable, Sendable {
        /// "yyyy-MM-dd"
        let day: String
        /// Minutes after midnight, campus time.
        let start: Int
        let end: Int

        func date(at minutes: Int) -> Date? {
            let parts = day.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            return AcademicTerm.campusCalendar.date(
                from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: minutes / 60, minute: minutes % 60))
        }
    }

    struct Standard: Sendable {
        /// When the class starts, in minutes after midnight.
        let starts: ClosedRange<Int>
        let slot: Slot
    }

    let monWedFri: [Standard]
    let tueThu: [Standard]
    /// Courses whose sections all take the exam together.
    let common: [Slot: [String]]
    /// Exam day by calendar weekday, for classes at 6 p.m. or later. They keep their own time.
    let evening: [Int: String]

    func slot(for section: ClassSection) -> Slot? {
        if let slot = common.first(where: { $0.value.contains(section.course) })?.key { return slot }
        // The lecture comes first; discussions and labs after it don't count.
        guard section.lectureHasNoTime != true, let lecture = section.meetings.first else { return nil }
        if lecture.start >= 18 * 60 {
            guard let first = lecture.weekdays.min(), let day = evening[first] else { return nil }
            return Slot(day: day, start: lecture.start, end: lecture.end)
        }
        let days = Set(lecture.weekdays)
        let table = days.isSubset(of: [2, 4, 6]) ? monWedFri : days.isSubset(of: [3, 5]) ? tueThu : []
        return table.first { $0.starts.contains(lecture.start) }?.slot
    }

    static let all = ["202701": spring2027]

    private static let spring2027 = ExamTimetable(
        monWedFri: [
            .init(starts: 480...525, slot: .init(day: "2027-05-13", start: 810, end: 930)),
            .init(starts: 540...585, slot: .init(day: "2027-05-18", start: 810, end: 930)),
            .init(starts: 600...645, slot: .init(day: "2027-05-20", start: 630, end: 750)),
            .init(starts: 660...705, slot: .init(day: "2027-05-17", start: 630, end: 750)),
            .init(starts: 720...765, slot: .init(day: "2027-05-19", start: 630, end: 750)),
            .init(starts: 780...825, slot: .init(day: "2027-05-14", start: 960, end: 1080)),
            .init(starts: 840...885, slot: .init(day: "2027-05-18", start: 960, end: 1080)),
            .init(starts: 900...945, slot: .init(day: "2027-05-17", start: 960, end: 1080)),
            .init(starts: 960...1005, slot: .init(day: "2027-05-20", start: 960, end: 1080)),
            .init(starts: 1020...1065, slot: .init(day: "2027-05-18", start: 1110, end: 1230)),
        ],
        tueThu: [
            .init(starts: 480...555, slot: .init(day: "2027-05-19", start: 810, end: 930)),
            .init(starts: 570...645, slot: .init(day: "2027-05-14", start: 630, end: 750)),
            .init(starts: 660...735, slot: .init(day: "2027-05-13", start: 630, end: 750)),
            .init(starts: 750...825, slot: .init(day: "2027-05-19", start: 960, end: 1080)),
            .init(starts: 840...915, slot: .init(day: "2027-05-18", start: 630, end: 750)),
            .init(starts: 930...1005, slot: .init(day: "2027-05-20", start: 810, end: 930)),
            .init(starts: 1020...1065, slot: .init(day: "2027-05-19", start: 1110, end: 1230)),
        ],
        common: [
            .init(day: "2027-05-13", start: 810, end: 930): [
                "BIOM301", "EDMS451", "ENCE305", "ENMA300", "ENME382",
            ],
            .init(day: "2027-05-13", start: 960, end: 1080): [
                "MATH003", "MATH107", "MATH113", "MATH115", "MATH120", "MATH121", "MATH135", "MATH136",
                "MATH140", "MATH140H", "MATH141", "MATH141H", "MATH212", "MATH213", "MATH214", "MATH240",
                "MATH241", "MATH241H", "MATH243", "MATH246", "MATH246H", "STAT100", "DATA100",
            ],
            .init(day: "2027-05-13", start: 1140, end: 1260): [
                "BMGT230",
            ],
            .init(day: "2027-05-14", start: 810, end: 930): [
                "BCHM463", "CHEM131", "CHEM231", "CHEM241", "CHEM271", "CMSC422", "ENES100",
            ],
            .init(day: "2027-05-14", start: 1110, end: 1230): [
                "BMGT221", "CMSC132", "CMSC216", "CMSC330", "CMSC434", "CMSC470", "ENES221",
            ],
            .init(day: "2027-05-17", start: 810, end: 930): [
                "BMGT220", "FREN103", "FREN203", "FREN204", "GERS103", "GERS203", "ITAL103", "ITAL203",
                "JAPN101", "JAPN102", "JAPN201", "JAPN202", "KORA101", "KORA102", "KORA201", "KORA202",
                "RUSS101", "RUSS102", "RUSS201", "RUSS202", "NFSC100", "PHYS161", "PHYS260",
            ],
            .init(day: "2027-05-17", start: 1110, end: 1230): [
                "CMSC131", "CMSC133", "CMSC250", "CMSC351", "CMSC421", "ENES102", "ENES220",
            ],
            .init(day: "2027-05-18", start: 810, end: 930): [
                "PHYS131", "PHYS132", "PHYS270",
            ],
            .init(day: "2027-05-18", start: 1110, end: 1230): [
                "ENES232", "PSYC200", "PSYC300",
            ],
            .init(day: "2027-05-19", start: 810, end: 930): [
                "NEUR200",
            ],
            .init(day: "2027-05-19", start: 1110, end: 1230): [
                "ENCE302",
            ],
        ],
        // Exams run from Thursday, May 13 to Thursday, May 20. With two Thursdays, that evening is left open.
        evening: [2: "2027-05-17", 3: "2027-05-18", 4: "2027-05-19", 6: "2027-05-14"])
}

enum ExamReminderLead: TimeInterval, CaseIterable, Identifiable {
    case off = 0
    case day = 86_400
    case threeDays = 259_200
    case week = 604_800

    var id: TimeInterval { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .off: "Off"
        case .day: "1 day before"
        case .threeDays: "3 days before"
        case .week: "1 week before"
        }
    }
}
