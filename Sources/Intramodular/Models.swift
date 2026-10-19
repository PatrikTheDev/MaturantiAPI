//
//  Models.swift
//  MaturantiAPI
//
//  Created by Patrik Svoboda on 22.10.2021.
//

@preconcurrency import BetterCodable
import Foundation
import SwiftUI

// MARK: - Grades

public struct GradeResponse: Codable, Sendable {
    public var subjects: [GradedSubject]

    public init(subjects: [GradedSubject]) {
        self.subjects = subjects
    }

    public enum CodingKeys: String, CodingKey {
        case subjects = "Subjects"
    }
}

public struct GradedSubject: Codable, Identifiable, Sendable, Equatable {
    public var marks: [Mark]
    public var attributes: Attributes

    @NilledEmptyString public var average: String?
    @NilledEmptyString public var quarter: String?
    @DefaultFalse public var predictionEnabled: Bool

    public var id: String { attributes.id }
    public var name: String { attributes.name }
    public var shortName: String { attributes.short }

    public init(marks: [Mark], attributes: Attributes, average: String? = nil, quarter: String? = nil, predictionEnabled: Bool = false) {
        self.marks = marks
        self.attributes = attributes
        self._average = NilledEmptyString(average)
        self._quarter = NilledEmptyString(quarter)
        self._predictionEnabled = DefaultFalse(wrappedValue: predictionEnabled)
    }

    public enum CodingKeys: String, CodingKey {
        case marks = "Marks"
        case attributes = "Subject"
        case average = "AverageText"
        case quarter = "TemporaryMark"
        case predictionEnabled = "MarkPredictionEnabled"
    }

    public struct Attributes: Codable, Equatable, Sendable {
        public var name: String
        public var short: String
        public var id: String

        public init(name: String, short: String, id: String) {
            self.name = name
            self.short = short
            self.id = id
        }

        public enum CodingKeys: String, CodingKey {
            case name = "Name"
            case short = "Abbrev"
            case id = "Id"
        }
    }
}

public struct Mark: Codable, Identifiable, Equatable, Sendable {
    @NilledEmptyString public var title: String?
    public var text: String
    public var subtitle: String?
    public var new: Bool = false
    public var weight: Int
    public var markId: String?
    public var date: Date?
    public var classRank: String?
    public var subjectId: String? // Only for predicted

    public var id: String { markId ?? _uuid.uuidString }

    private let _uuid = UUID()

    public var isPrediction: Bool { markId == nil }

    public init(title: String? = nil, text: String, subtitle: String? = nil, new: Bool = false, weight: Int, markId: String? = nil, date: Date? = nil, classRank: String? = nil, subjectId: String? = nil) {
        self._title = NilledEmptyString(title)
        self.text = text
        self.subtitle = subtitle
        self.new = new
        self.weight = weight
        self.markId = markId
        self.date = date
        self.classRank = classRank
        self.subjectId = subjectId
    }

    public enum CodingKeys: String, CodingKey {
        case title = "Caption"
        case text = "MarkText"
        case new = "IsNew"
        case weight = "Weight"
        case markId = "Id"
        case date = "MarkDate"
        case subtitle = "Theme"
        case classRank = "ClassRankText"
        case subjectId = "SubjectId"
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(text, forKey: .text)
        try container.encode(new, forKey: .new)
        try container.encode(weight, forKey: .weight)

        try container.encode(markId, forKey: .markId)
        try container.encodeIfPresent(date, forKey: .date)
        try container.encodeIfPresent(subtitle, forKey: .subtitle)
        try container.encodeIfPresent(classRank, forKey: .classRank)
        try container.encode(subjectId, forKey: .subjectId)
    }
}

// MARK: - Timetable

public struct Timetable: Codable, Hashable, Sendable {
    public var hours: [TimetableHour]
    public var days: [TimetableDay]
    public var subjects: [SimpleMapping]
    public var teachers: [SimpleMapping]
    public var rooms: [SimpleMapping]
    public var groups: [SimpleMapping]

    public init(hours: [TimetableHour], days: [TimetableDay], subjects: [SimpleMapping], teachers: [SimpleMapping], rooms: [SimpleMapping], groups: [SimpleMapping]) {
        self.hours = hours
        self.days = days
        self.subjects = subjects
        self.teachers = teachers
        self.rooms = rooms
        self.groups = groups
    }

    public enum CodingKeys: String, CodingKey {
        case hours = "Hours"
        case days = "Days"
        case subjects = "Subjects"
        case teachers = "Teachers"
        case rooms = "Rooms"
        case groups = "Groups"
    }

    public enum Kind: Identifiable, Equatable, Hashable, Sendable {
        case current(offset: Int = 0), permanent

        public var id: String {
            switch self {
            case .current(let offset): return "current(\(offset))"
            case .permanent: return "permanent"
            }
        }

        public var title: LocalizedStringKey {
            switch self {
            case .current: return "Týdenní"
            case .permanent: return "Stálý"
            }
        }

        public var image: Image {
            switch self {
            case .current: return Image(systemName: "stopwatch.fill")
            case .permanent: return Image(systemName: "calendar.badge.clock")
            }
        }

        public var endpointString: String {
            switch self {
            case .current: return "actual"
            case .permanent: return "permanent"
            }
        }

        public var queryString: String? {
            switch self {
            case .current(let offset):
                let calendar = Calendar.current
                let startOfWeek = Date() // calendar.dateComponents([.calendar, .yearForWeekOfYear, .weekOfYear], from: Date()).date!
                let date = calendar.date(byAdding: .weekOfYear, value: offset, to: startOfWeek)!
                let formatter = DateFormatter()
                formatter.dateFormat = "YYYY-MM-dd"
                return "date=\(formatter.string(from: date))"
            case .permanent: return nil
            }
        }

        public var offset: Int? {
            switch self {
            case .current(let offset): return offset
            case .permanent: return nil
            }
        }
    }

    public func hour(after hour: TimetableHour) -> TimetableHour? {
        guard let oldIndex = hours.firstIndex(of: hour), hours.count > oldIndex + 1 else { return nil }
        return hours[oldIndex + 1]
    }

    public var today: TimetableDay? {
        let calendar = Calendar.current
        return days.first(where: { calendar.isDateInToday($0.date) })
    }
}

public struct TimetableHour: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var beginTime: String
    public var endTime: String

    public var beginDate: Date { dateForString(beginTime) }
    public var endDate: Date { dateForString(endTime) }

    public init(id: Int, title: String, beginTime: String, endTime: String) {
        self.id = id
        self.title = title
        self.beginTime = beginTime
        self.endTime = endTime
    }

    private func dateForString(_ string: String) -> Date {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "HH:mm"
        dateFormatter.defaultDate = Date()
        dateFormatter.locale = Locale(identifier: "cs_CZ")
        guard let date = dateFormatter.date(from: string) else {
            log("Invalid time: \(string)")
            return Date()
        }
        return date
    }

    public enum CodingKeys: String, CodingKey {
        case title = "Caption"
        case beginTime = "BeginTime"
        case endTime = "EndTime"
        case id = "Id"
    }
}

public struct TimetableDay: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var dayOfWeek: Int
    public var date: Date
    @NilledEmptyString public var description: String?
    public var type: DayType
    public var atoms: [TimetableAtom]

    public var id: String { "\(dayOfWeek)\(uuid)" }

    private let uuid = UUID().uuidString

    public init(dayOfWeek: Int, date: Date, description: String? = nil, type: DayType, atoms: [TimetableAtom]) {
        self.dayOfWeek = dayOfWeek
        self.date = date
        self._description = NilledEmptyString(description)
        self.type = type
        self.atoms = atoms
    }

    public enum CodingKeys: String, CodingKey {
        case dayOfWeek = "DayOfWeek"
        case date = "Date"
        case description = "DayDescription"
        case type = "DayType"
        case atoms = "Atoms"
    }

    public enum DayType: String, Codable, Sendable {
        case workDay = "WorkDay"
        case weekend = "Weekend"
        case holiday = "Holiday"
        case celebration = "Celebration"
        case directorDay = "DirectorDay"
        /// Indicates a server failure, shouldn't usually occur
        case unknown = "Unknown"

        public var title: String {
            switch self {
            case .workDay: return "Pracovní den"
            case .weekend: return "Víkend"
            case .holiday: return "Prázdniny"
            case .celebration: return "Státní svátek"
            case .directorDay: return "Ředitelské volno"
            case .unknown: return "Neznámý"
            }
        }
    }
}

public struct TimetableAtom: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var hourId: Int
    @DefaultEmptyArray public var groupIds: [String]
    public var subjectId: String? /// nil if the class has been cancelled
    public var teacherId: String? /// nil if the class has been cancelled
    @DefaultEmptyArray public var cycleIds: [String]
    @DefaultEmptyArray public var homeworkIds: [String]
    public var roomId: String? /// nil if the class has been cancelled
    public var change: TimetableChange?
    @NilledEmptyString public var content: String?

    public var id: String { "\(hourId)\(uuid)" }

    private let uuid = UUID().uuidString

    public init(hourId: Int, groupIds: [String] = [], subjectId: String? = nil, teacherId: String? = nil, cycleIds: [String] = [], homeworkIds: [String] = [], roomId: String? = nil, change: TimetableChange? = nil, content: String? = nil) {
        self.hourId = hourId
        self._groupIds = DefaultEmptyArray(wrappedValue: groupIds)
        self.subjectId = subjectId
        self.teacherId = teacherId
        self._cycleIds = DefaultEmptyArray(wrappedValue: cycleIds)
        self._homeworkIds = DefaultEmptyArray(wrappedValue: homeworkIds)
        self.roomId = roomId
        self.change = change
        self._content = NilledEmptyString(content)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(hourId)
        hasher.combine(groupIds)
        hasher.combine(subjectId)
        hasher.combine(teacherId)
        hasher.combine(cycleIds)
        hasher.combine(homeworkIds)
        hasher.combine(roomId)
        hasher.combine(change)
        hasher.combine(content)
    }

    public enum CodingKeys: String, CodingKey {
        case hourId = "HourId"
        case groupIds = "GroupIds"
        case subjectId = "SubjectId"
        case teacherId = "TeacherId"
        case cycleIds = "CycleIds"
        case roomId = "RoomId"
        case homeworkIds = "HomeworkIds"
        case change = "Change"
        case content = "Theme"
    }
}

public struct TimetableChange: Codable, Equatable, Hashable, Sendable {
    public var day: Date
    public var hours: String
    public var type: ChangeType
    @NilledEmptyString public var description: String?
    public var time: String?

    public init(day: Date, hours: String, type: ChangeType, description: String? = nil, time: String? = nil) {
        self.day = day
        self.hours = hours
        self.type = type
        self._description = NilledEmptyString(description)
        self.time = time
    }

    public enum ChangeType: String, Codable, Sendable {
        case cancelled = "Canceled"
        case added = "Added"
        case removed = "Removed"
        case roomChanged = "RoomChanged"
        case substitution = "Substitution"

        public var text: String {
            switch self {
            case .cancelled: return "Zrušeno"
            case .added: return "Přidáno do rozvrhu"
            case .removed: return "Odebráno z rozvrhu"
            case .roomChanged: return "Změna místnosti"
            case .substitution: return "Suplování"
            }
        }
    }

    public enum CodingKeys: String, CodingKey {
        case day = "Day"
        case hours = "Hours"
        case type = "ChangeType"
        case description = "Description"
        case time = "Time"
    }
}

// MARK: - SimpleMapping

public struct SimpleMapping: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String

    @NilledEmptyString public var short
    @NilledEmptyString public var name

    public init(id: String, short: String? = nil, name: String? = nil) {
        self.id = id
        self._short = NilledEmptyString(short)
        self._name = NilledEmptyString(name)
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case short = "Abbrev"
        case name = "Name"
    }

    public var value: String {
        return name ?? short ?? ""
    }

    public var shorterValue: String {
        return short ?? name ?? ""
    }
}

public extension Array where Element == SimpleMapping {
    @inline(__always)
    subscript(_ id: String) -> SimpleMapping? {
        filter { $0.id == id }.first
    }
}

// MARK: - Messages (Komens)

public struct KomensResponse: Codable, Sendable {
    public var messages: [KomensMessage]

    public init(messages: [KomensMessage]) {
        self.messages = messages
    }

    public enum CodingKeys: String, CodingKey {
        case messages = "Messages"
    }
}

public struct KomensMessage: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var type: String
    public var title: String
    public var text: String
    public var date: Date
    @NilledEmptyString public var relevantName: String?
    @NilledEmptyString public var relevantPersonType: String?
    public var sender: KomensSender
    public var attachments: [CommonAttachment]
    @DefaultFalse public var read: Bool
    @NilledEmptyString public var lifeTime: String?
    public var dateFrom: Date?
    public var dateTo: Date?
    @DefaultFalse public var confirmed: Bool
    @DefaultFalse public var canConfirm: Bool
    @NilledEmptyString public var messageType: String?
    @DefaultFalse public var canAnswer: Bool
    @DefaultFalse public var hidden: Bool
    @DefaultFalse public var canHide: Bool

    public init(id: String, type: String, title: String, text: String, date: Date, relevantName: String? = nil, relevantPersonType: String? = nil, sender: KomensSender, attachments: [CommonAttachment] = [], read: Bool = false, lifeTime: String? = nil, dateFrom: Date? = nil, dateTo: Date? = nil, confirmed: Bool = false, canConfirm: Bool = false, messageType: String? = nil, canAnswer: Bool = false, hidden: Bool = false, canHide: Bool = false) {
        self.id = id
        self.type = type
        self.title = title
        self.text = text
        self.date = date
        self._relevantName = NilledEmptyString(relevantName)
        self._relevantPersonType = NilledEmptyString(relevantPersonType)
        self.sender = sender
        self.attachments = attachments
        self._read = DefaultFalse(wrappedValue: read)
        self._lifeTime = NilledEmptyString(lifeTime)
        self.dateFrom = dateFrom
        self.dateTo = dateTo
        self._confirmed = DefaultFalse(wrappedValue: confirmed)
        self._canConfirm = DefaultFalse(wrappedValue: canConfirm)
        self._messageType = NilledEmptyString(messageType)
        self._canAnswer = DefaultFalse(wrappedValue: canAnswer)
        self._hidden = DefaultFalse(wrappedValue: hidden)
        self._canHide = DefaultFalse(wrappedValue: canHide)
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case type = "$type"
        case title = "Title"
        case text = "Text"
        case date = "SentDate"
        case relevantName = "RelevantName"
        case relevantPersonType = "RelevantPersonType"
        case sender = "Sender"
        case attachments = "Attachments"
        case read = "Read"
        case lifeTime = "LifeTime"
        case dateFrom = "DateFrom"
        case dateTo = "DateTo"
        case confirmed = "Confirmed"
        case canConfirm = "CanConfirm"
        case messageType = "Type"
        case canAnswer = "CanAnswer"
        case hidden = "Hidden"
        case canHide = "CanHide"
    }
}

public struct KomensSender: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var type: String
    public var name: String

    public init(id: String, type: String, name: String) {
        self.id = id
        self.type = type
        self.name = name
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case type = "Type"
        case name = "Name"
    }
}

public struct CommonAttachment: Codable, Equatable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var type: String
    public var size: Int

    public init(id: String, name: String, type: String, size: Int) {
        self.id = id
        self.name = name
        self.type = type
        self.size = size
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case type = "Type"
        case name = "Name"
        case size = "Size"
    }

    @MainActor
    public var url: URL {
        get async {
            let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            return URL(string: "/api/3/komens/attachment/\(encodedId)", relativeTo: await UserStore.shared.currentUser?.school.schoolUrl)!
        }
    }
}

// MARK: - Schools

public struct SchoolListResponse: Decodable, Sendable {
    public var schools: [School]

    public init(schools: [School]) {
        self.schools = schools
    }
}

public struct City: Codable, Identifiable, Hashable, Equatable, Filterable, Sendable {
    public var name: String
    public var schoolCount: Int

    public var id: String { name }
    public var stringForMatching: String { name }

    public init(name: String, schoolCount: Int) {
        self.name = name
        self.schoolCount = schoolCount
    }
}

public struct School: Codable, Identifiable, Equatable, Hashable, Filterable, Sendable {
    public var id: String
    public var name: String
    public var schoolUrl: URL
    public var stringForMatching: String { "\(name) \(schoolUrl)" }

    public init(id: String, name: String, schoolUrl: URL) {
        self.id = id
        self.name = name
        self.schoolUrl = schoolUrl
    }

    public static let `default` = School(
        id: "default",
        name: "Default school",
        schoolUrl: URL("https://bakalari.cz")
    )
}

// MARK: - Homework

public struct HomeworkItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var startDate: Date
    public var endDate: Date
    public var content: String
    public var notice: String
    public var done: Bool
    public var closed: Bool
    public var electronic: Bool
    public var hour: Int
    public var finished: Bool

    public var `class`: SimpleMapping
    public var group: SimpleMapping
    public var subject: SimpleMapping
    public var teacher: SimpleMapping

    public var attachments: [CommonAttachment]

    public init(id: String, startDate: Date, endDate: Date, content: String, notice: String, done: Bool, closed: Bool, electronic: Bool, hour: Int, finished: Bool, class: SimpleMapping, group: SimpleMapping, subject: SimpleMapping, teacher: SimpleMapping, attachments: [CommonAttachment] = []) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.content = content
        self.notice = notice
        self.done = done
        self.closed = closed
        self.electronic = electronic
        self.hour = hour
        self.finished = finished
        self.class = `class`
        self.group = group
        self.subject = subject
        self.teacher = teacher
        self.attachments = attachments
    }

    public enum CodingKeys: String, CodingKey {
        case id = "ID"
        case startDate = "DateStart"
        case endDate = "DateEnd"
        case content = "Content"
        case notice = "Notice"
        case done = "Done"
        case closed = "Closed"
        case electronic = "Electronic"
        case hour = "Hour"
        case finished = "Finished"

        case `class` = "Class"
        case group = "Group"
        case subject = "Subject"
        case teacher = "Teacher"

        case attachments = "Attachments"
    }

    public var links: [URL] {
        let detector = try! NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let matches = detector.matches(in: content, options: [], range: NSRange(location: 0, length: content.utf16.count))

        return matches.compactMap { match in
            guard let range = Range(match.range, in: content) else { return nil }
            return URL(string: String(content[range]))
        }
    }
}

public struct HomeworkResponse: Codable, Sendable {
    public var homeworks: [HomeworkItem]

    public init(homeworks: [HomeworkItem]) {
        self.homeworks = homeworks
    }

    public enum CodingKeys: String, CodingKey {
        case homeworks = "Homeworks"
    }
}

// MARK: - Absence

public struct AbsenceSummary: Codable, Sendable {
    public var threshold: Float
    public var absences: [Absence]
    public var absencesPerSubject: [SubjectAbsence]

    public init(threshold: Float, absences: [Absence], absencesPerSubject: [SubjectAbsence]) {
        self.threshold = threshold
        self.absences = absences
        self.absencesPerSubject = absencesPerSubject
    }

    public enum CodingKeys: String, CodingKey {
        case threshold = "PercentageThreshold"
        case absences = "Absences"
        case absencesPerSubject = "AbsencesPerSubject"
    }
}

public struct Absence: Codable, Identifiable, Sendable {
    public var date: Date
    public var unsolved, ok, missed, late, soon, school, distanceTeaching: Int

    public var id = UUID()

    public init(date: Date, unsolved: Int, ok: Int, missed: Int, late: Int, soon: Int, school: Int, distanceTeaching: Int) {
        self.date = date
        self.unsolved = unsolved
        self.ok = ok
        self.missed = missed
        self.late = late
        self.soon = soon
        self.school = school
        self.distanceTeaching = distanceTeaching
    }

    public enum CodingKeys: String, CodingKey {
        case date = "Date"
        case unsolved = "Unsolved"
        case ok = "Ok"
        case missed = "Missed"
        case late = "Late"
        case soon = "Soon"
        case school = "School"
        case distanceTeaching = "DistanceTeaching"
    }

    @inline(__always) public var all: Int {
        unsolved + ok + missed + late + soon + school + distanceTeaching
    }
}

public struct SubjectAbsence: Codable, Identifiable, Sendable {
    public var title: String
    public var lessonCount: Int
    public var base, late, soon, school, distanceTeaching: Int

    public var id: String { title }

    public init(title: String, lessonCount: Int, base: Int, late: Int, soon: Int, school: Int, distanceTeaching: Int) {
        self.title = title
        self.lessonCount = lessonCount
        self.base = base
        self.late = late
        self.soon = soon
        self.school = school
        self.distanceTeaching = distanceTeaching
    }

    public var percentage: Float {
        Float(base) / Float(lessonCount)
    }

    public var all: Int {
        base + late + soon + school + distanceTeaching
    }

    public enum CodingKeys: String, CodingKey {
        case title = "SubjectName"
        case lessonCount = "LessonsCount"
        case base = "Base"
        case late = "Late"
        case soon = "Soon"
        case school = "School"
        case distanceTeaching = "DistanceTeaching"
    }
}

// MARK: - Certificate

public struct CertificateTermSummary: Codable, Sendable {
    public var terms: [CertificateTerm]

    public init(terms: [CertificateTerm]) {
        self.terms = terms
    }

    public enum CodingKeys: String, CodingKey {
        case terms = "CertificateTerms"
    }
}

public struct CertificateTerm: Codable, Identifiable, Sendable {
    public var finalMarks: [TermMark]
    public var subjects: [SimpleMapping]
    public var average: Double?
    public var absence: Int?
    public var notExcusedAbsence: Int?
    public var year: String
    public var semester: String
    public var certificateDate: Date
    @NilledEmptyString public var achievementText: String?

    public let id = UUID()

    public init(finalMarks: [TermMark], subjects: [SimpleMapping], average: Double? = nil, absence: Int? = nil, notExcusedAbsence: Int? = nil, year: String, semester: String, certificateDate: Date, achievementText: String? = nil) {
        self.finalMarks = finalMarks
        self.subjects = subjects
        self.average = average
        self.absence = absence
        self.notExcusedAbsence = notExcusedAbsence
        self.year = year
        self.semester = semester
        self.certificateDate = certificateDate
        self._achievementText = NilledEmptyString(achievementText)
    }

    public enum CodingKeys: String, CodingKey {
        case finalMarks = "FinalMarks"
        case subjects = "Subjects"
        case average = "MarksAverage"
        case absence = "AbsentHours"
        case notExcusedAbsence = "NotExcusedHours"
        case year = "SchoolYear"
        case semester = "Semester"
        case certificateDate = "CertificateDate"
        case achievementText = "AchievementText"
    }
}

public struct TermMark: Codable, Identifiable, Sendable {
    public var id: String
    public var subjectId: String
    public var text: String

    public init(id: String, subjectId: String, text: String) {
        self.id = id
        self.subjectId = subjectId
        self.text = text
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case subjectId = "SubjectId"
        case text = "MarkText"
    }
}

// MARK: - Events

public enum EventType: String, Codable, CaseIterable, CustomStringConvertible, Identifiable, Sendable {
    case all, my, `public`

    @inline(__always)
    public var endpoint: String {
        switch self {
        case .my: return "/my"
        case .public: return "/public"
        default: return ""
        }
    }

    public var title: LocalizedStringKey {
        switch self {
        case .all: return "Vše"
        case .my: return "Moje"
        case .public: return "Veřejné"
        }
    }

    public var description: String {
        switch self {
        case .all: return "Vše"
        case .my: return "Moje"
        case .public: return "Veřejné"
        }
    }

    public var id: String { rawValue }
}

public struct EventsSummary: Codable, Sendable {
    public var events: [Event]

    public init(events: [Event]) {
        self.events = events
    }

    public enum CodingKeys: String, CodingKey {
        case events = "Events"
    }
}

public struct Event: Codable, Identifiable, Sendable {
    public var id: String
    public var title: String
    @NilledEmptyString public var description: String?
    public var type: SimpleMapping?
    public var times: [EventTime]
    public var classes: [SimpleMapping]
    public var teachers: [SimpleMapping]
    public var rooms: [SimpleMapping]
    public var students: [SimpleMapping]

    public init(id: String, title: String, description: String? = nil, type: SimpleMapping? = nil, times: [EventTime], classes: [SimpleMapping] = [], teachers: [SimpleMapping] = [], rooms: [SimpleMapping] = [], students: [SimpleMapping] = []) {
        self.id = id
        self.title = title
        self._description = NilledEmptyString(description)
        self.type = type
        self.times = times
        self.classes = classes
        self.teachers = teachers
        self.rooms = rooms
        self.students = students
    }

    public enum CodingKeys: String, CodingKey {
        case id = "Id"
        case title = "Title"
        case description = "Description"
        case type = "EventType"
        case times = "Times"
        case classes = "Classes"
        case teachers = "Teachers"
        case rooms = "Rooms"
        case students = "Students"
    }
}

public struct EventTime: Codable, Sendable {
    public var wholeDay: Bool
    public var startTime: Date?
    public var endTime: Date?

    public init(wholeDay: Bool, startTime: Date? = nil, endTime: Date? = nil) {
        self.wholeDay = wholeDay
        self.startTime = startTime
        self.endTime = endTime
    }

    public enum CodingKeys: String, CodingKey {
        case wholeDay = "WholeDay"
        case startTime = "StartTime"
        case endTime = "EndTime"
    }
}

// MARK: - User

public struct UserResponse: Codable, Sendable {
    public var userId: String
    public var campaignCategoryCode: String?
    public var `class`: SimpleMapping
    public var fullName: String
    public var fullUserName: String?
    public var schoolName: String
    public var schoolType: String?
    public var userType: UserType
    public var studyYear: Int?

    public var enabledModules: [ModuleRights]

    public init(userId: String, campaignCategoryCode: String? = nil, class: SimpleMapping, fullName: String, fullUserName: String? = nil, schoolName: String, schoolType: String? = nil, userType: UserType, studyYear: Int? = nil, enabledModules: [ModuleRights] = []) {
        self.userId = userId
        self.campaignCategoryCode = campaignCategoryCode
        self.class = `class`
        self.fullName = fullName
        self.fullUserName = fullUserName
        self.schoolName = schoolName
        self.schoolType = schoolType
        self.userType = userType
        self.studyYear = studyYear
        self.enabledModules = enabledModules
    }

    public enum CodingKeys: String, CodingKey {
        case userId = "UserID"
        case campaignCategoryCode = "CampaignCategoryCode"
        case `class` = "Class"
        case fullName = "FullName"
        case schoolName = "SchoolOrganizationName"
        case schoolType = "SchoolType"
        case userType = "UserType"
        case studyYear = "StudyYear"

        case enabledModules = "EnabledModules"
    }

    public struct ModuleRights: Codable, Sendable {
        public var name: String
        public var rights: [String]

        public init(name: String, rights: [String]) {
            self.name = name
            self.rights = rights
        }

        public enum CodingKeys: String, CodingKey {
            case name = "Module"
            case rights = "Rights"
        }
    }

    public enum UserType: String, Codable, Sendable {
        case parent = "parents"
        case student

        public var title: String {
            switch self {
            case .parent: "Rodiče"
            case .student: "Student"
            }
        }
    }
}

// MARK: - Substitutions

public struct SubstitutionsResponse: Codable, Sendable {
    public var from: Date
    public var to: Date
    public var changes: [Substitution]

    public init(from: Date, to: Date, changes: [Substitution]) {
        self.from = from
        self.to = to
        self.changes = changes
    }

    public enum CodingKeys: String, CodingKey {
        case from = "From"
        case to = "To"
        case changes = "Changes"
    }
}

public struct Substitution: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var changeSubject: String?
    public var day: Date
    public var hours: String
    public var changeType: String
    @NilledEmptyString public var description: String?
    @NilledEmptyString public var time: String?
    @NilledEmptyString public var typeAbbrev: String?
    @NilledEmptyString public var typeName: String?

    public var id: String { "\(day)\(hours)\(changeType)" }

    public init(changeSubject: String? = nil, day: Date, hours: String, changeType: String, description: String? = nil, time: String? = nil, typeAbbrev: String? = nil, typeName: String? = nil) {
        self.changeSubject = changeSubject
        self.day = day
        self.hours = hours
        self.changeType = changeType
        self._description = NilledEmptyString(description)
        self._time = NilledEmptyString(time)
        self._typeAbbrev = NilledEmptyString(typeAbbrev)
        self._typeName = NilledEmptyString(typeName)
    }

    public enum CodingKeys: String, CodingKey {
        case changeSubject = "ChangeSubject"
        case day = "Day"
        case hours = "Hours"
        case changeType = "ChangeType"
        case description = "Description"
        case time = "Time"
        case typeAbbrev = "TypeAbbrev"
        case typeName = "TypeName"
    }
}

// MARK: - Subjects

public struct SubjectsResponse: Codable, Sendable {
    public var subjects: [SubjectDetail]

    public init(subjects: [SubjectDetail]) {
        self.subjects = subjects
    }

    public enum CodingKeys: String, CodingKey {
        case subjects = "Subjects"
    }
}

public struct SubjectDetail: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var subjectId: String
    public var subjectName: String
    public var subjectAbbrev: String
    public var teacherId: String
    public var teacherName: String
    public var teacherAbbrev: String
    @NilledEmptyString public var teacherEmail: String?
    @NilledEmptyString public var teacherWeb: String?
    @NilledEmptyString public var teacherSchoolPhone: String?
    @NilledEmptyString public var teacherHomePhone: String?
    @NilledEmptyString public var teacherMobilePhone: String?

    public var id: String { subjectId }

    public init(subjectId: String, subjectName: String, subjectAbbrev: String, teacherId: String, teacherName: String, teacherAbbrev: String, teacherEmail: String? = nil, teacherWeb: String? = nil, teacherSchoolPhone: String? = nil, teacherHomePhone: String? = nil, teacherMobilePhone: String? = nil) {
        self.subjectId = subjectId
        self.subjectName = subjectName
        self.subjectAbbrev = subjectAbbrev
        self.teacherId = teacherId
        self.teacherName = teacherName
        self.teacherAbbrev = teacherAbbrev
        self._teacherEmail = NilledEmptyString(teacherEmail)
        self._teacherWeb = NilledEmptyString(teacherWeb)
        self._teacherSchoolPhone = NilledEmptyString(teacherSchoolPhone)
        self._teacherHomePhone = NilledEmptyString(teacherHomePhone)
        self._teacherMobilePhone = NilledEmptyString(teacherMobilePhone)
    }

    public enum CodingKeys: String, CodingKey {
        case subjectId = "SubjectID"
        case subjectName = "SubjectName"
        case subjectAbbrev = "SubjectAbbrev"
        case teacherId = "TeacherID"
        case teacherName = "TeacherName"
        case teacherAbbrev = "TeacherAbbrev"
        case teacherEmail = "TeacherEmail"
        case teacherWeb = "TeacherWeb"
        case teacherSchoolPhone = "TeacherSchoolPhone"
        case teacherHomePhone = "TeacherHomePhone"
        case teacherMobilePhone = "TeacherMobilePhone"
    }
}

// MARK: - Themes

public struct ThemesResponse: Codable, Sendable {
    public var subject: SimpleMapping
    public var themes: [Theme]

    public init(subject: SimpleMapping, themes: [Theme]) {
        self.subject = subject
        self.themes = themes
    }

    public enum CodingKeys: String, CodingKey {
        case subject = "Subject"
        case themes = "Themes"
    }
}

public struct Theme: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var date: Date
    public var theme: String
    @NilledEmptyString public var note: String?
    public var hourCaption: String
    public var lessonLabel: String

    public var id: String { "\(date)\(hourCaption)" }

    public init(date: Date, theme: String, note: String? = nil, hourCaption: String, lessonLabel: String) {
        self.date = date
        self.theme = theme
        self._note = NilledEmptyString(note)
        self.hourCaption = hourCaption
        self.lessonLabel = lessonLabel
    }

    public enum CodingKeys: String, CodingKey {
        case date = "Date"
        case theme = "Theme"
        case note = "Note"
        case hourCaption = "HourCaption"
        case lessonLabel = "LessonLabel"
    }
}

// MARK: - Pedagogical Measures

public struct MeasuresResponse: Codable, Sendable {
    public var measures: [PedagogicalMeasure]

    public init(measures: [PedagogicalMeasure]) {
        self.measures = measures
    }

    public enum CodingKeys: String, CodingKey {
        case measures = "PedagogicalMeasures"
    }
}

public struct PedagogicalMeasure: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var schoolYear: String
    public var semester: String
    public var typeLabel: String
    public var date: Date
    public var typeId: String
    public var text: String

    public var id: String { "\(typeId)\(date)" }

    public init(schoolYear: String, semester: String, typeLabel: String, date: Date, typeId: String, text: String) {
        self.schoolYear = schoolYear
        self.semester = semester
        self.typeLabel = typeLabel
        self.date = date
        self.typeId = typeId
        self.text = text
    }

    public enum CodingKeys: String, CodingKey {
        case schoolYear = "SchoolYear"
        case semester = "Semester"
        case typeLabel = "TypeLabel"
        case date = "Date"
        case typeId = "TypeId"
        case text = "Text"
    }
}

// MARK: - Payments

public struct PaymentsResponse: Codable, Sendable {
    public var monthlyData: [PaymentMonth]

    public init(monthlyData: [PaymentMonth]) {
        self.monthlyData = monthlyData
    }

    public enum CodingKeys: String, CodingKey {
        case monthlyData = "MonthlyData"
    }
}

public struct PaymentMonth: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var date: Date
    public var monthlyBalance: Double
    public var items: [PaymentItem]

    public var id: Date { date }

    public init(date: Date, monthlyBalance: Double, items: [PaymentItem]) {
        self.date = date
        self.monthlyBalance = monthlyBalance
        self.items = items
    }

    public enum CodingKeys: String, CodingKey {
        case date = "Date"
        case monthlyBalance = "MonthlyBalance"
        case items = "Items"
    }
}

public struct PaymentItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var paymentDescription: String
    public var date: Date
    public var amount: Double

    public var id: String { "\(paymentDescription)\(date)" }

    public init(paymentDescription: String, date: Date, amount: Double) {
        self.paymentDescription = paymentDescription
        self.date = date
        self.amount = amount
    }

    public enum CodingKeys: String, CodingKey {
        case paymentDescription = "Description"
        case date = "Date"
        case amount = "Amount"
    }
}

public struct PaymentSummary: Codable, Sendable {
    public var studentNameWithClass: String
    public var balance: Double
    public var spent: Double

    public init(studentNameWithClass: String, balance: Double, spent: Double) {
        self.studentNameWithClass = studentNameWithClass
        self.balance = balance
        self.spent = spent
    }

    public enum CodingKeys: String, CodingKey {
        case studentNameWithClass = "StudentNameWithClass"
        case balance = "Balance"
        case spent = "Spent"
    }
}

public struct PaymentInfo: Codable, Sendable {
    public var instructions: String
    public var bankAccount: String
    public var variableSymbol: Int
    public var specificSymbol: Int
    public var amount: Double
    public var message: String

    public init(instructions: String, bankAccount: String, variableSymbol: Int, specificSymbol: Int, amount: Double, message: String) {
        self.instructions = instructions
        self.bankAccount = bankAccount
        self.variableSymbol = variableSymbol
        self.specificSymbol = specificSymbol
        self.amount = amount
        self.message = message
    }

    public enum CodingKeys: String, CodingKey {
        case instructions = "Instructions"
        case bankAccount = "BankAccount"
        case variableSymbol = "VariableSymbol"
        case specificSymbol = "SpecificSymbol"
        case amount = "Amount"
        case message = "Message"
    }
}

// MARK: - Komens Message Types (for composing)

public struct MessageTypesResponse: Codable, Sendable {
    public var messageTypes: [KomensMessageType]
    public var recipients: [KomensRecipient]

    public init(messageTypes: [KomensMessageType], recipients: [KomensRecipient]) {
        self.messageTypes = messageTypes
        self.recipients = recipients
    }

    public enum CodingKeys: String, CodingKey {
        case messageTypes = "MessageTypes"
        case recipients = "Recipients"
    }
}

public struct KomensMessageType: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var abbreviation: String
    public var name: String
    public var showEmailNotification: Bool
    public var hasTitle: Bool
    public var recipientsTypes: [RecipientType]
    public var superType: String
    public var showConfirmation: Bool

    public var id: String { abbreviation }

    public init(abbreviation: String, name: String, showEmailNotification: Bool, hasTitle: Bool, recipientsTypes: [RecipientType], superType: String, showConfirmation: Bool) {
        self.abbreviation = abbreviation
        self.name = name
        self.showEmailNotification = showEmailNotification
        self.hasTitle = hasTitle
        self.recipientsTypes = recipientsTypes
        self.superType = superType
        self.showConfirmation = showConfirmation
    }

    public enum CodingKeys: String, CodingKey {
        case abbreviation = "Abbreviation"
        case name = "Name"
        case showEmailNotification = "ShowEmailNotification"
        case hasTitle = "HasTitle"
        case recipientsTypes = "RecipientsTypes"
        case superType = "SuperType"
        case showConfirmation = "ShowConfirmation"
    }
}

public struct RecipientType: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var code: String
    public var name: String
    public var showCopyForClassTeacher: Bool
    public var showCopyForDirector: Bool
    public var showCopyForParent: Bool
    public var typeOfSelection: String
    public var recipients: [KomensRecipient]

    public var id: String { code }

    public init(code: String, name: String, showCopyForClassTeacher: Bool, showCopyForDirector: Bool, showCopyForParent: Bool, typeOfSelection: String, recipients: [KomensRecipient]) {
        self.code = code
        self.name = name
        self.showCopyForClassTeacher = showCopyForClassTeacher
        self.showCopyForDirector = showCopyForDirector
        self.showCopyForParent = showCopyForParent
        self.typeOfSelection = typeOfSelection
        self.recipients = recipients
    }

    public enum CodingKeys: String, CodingKey {
        case code = "Code"
        case name = "Name"
        case showCopyForClassTeacher = "ShowCopyForClassTeacher"
        case showCopyForDirector = "ShowCopyForDirector"
        case showCopyForParent = "ShowCopyForParent"
        case typeOfSelection = "TypeOfSelection"
        case recipients = "Recipients"
    }
}

public struct KomensRecipient: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var code: String
    @DefaultFalse public var isDefault: Bool
    @NilledEmptyString public var abbreviation: String?
    public var displayName: String
    public var name: String

    public var id: String { code }

    public init(code: String, isDefault: Bool = false, abbreviation: String? = nil, displayName: String, name: String) {
        self.code = code
        self._isDefault = DefaultFalse(wrappedValue: isDefault)
        self._abbreviation = NilledEmptyString(abbreviation)
        self.displayName = displayName
        self.name = name
    }

    public enum CodingKeys: String, CodingKey {
        case code = "Code"
        case isDefault = "IsDefault"
        case abbreviation = "Abbreviation"
        case displayName = "DisplayName"
        case name = "Name"
    }
}

public struct KomensSendRequest: Encodable, Sendable {
    public var messageType: String
    public var title: String
    public var text: String
    public var recipientType: String
    public var recipients: [String]
    public var lifetime: String?
    public var dateFrom: Date?
    public var dateTo: Date?
    public var previousMessageId: String?
    public var copyForClassTeacher: Bool = false
    public var copyForParent: Bool = false
    public var emailNotification: Bool = false
    public var sendAsDirector: Bool = false
    public var requireConfirmation: Bool = false
    public var attachments: [String] = []

    public init(
        messageType: String,
        title: String,
        text: String,
        recipientType: String,
        recipients: [String],
        lifetime: String? = nil,
        dateFrom: Date? = nil,
        dateTo: Date? = nil,
        previousMessageId: String? = nil,
        copyForClassTeacher: Bool = false,
        copyForParent: Bool = false,
        emailNotification: Bool = false,
        sendAsDirector: Bool = false,
        requireConfirmation: Bool = false,
        attachments: [String] = []
    ) {
        self.messageType = messageType
        self.title = title
        self.text = text
        self.recipientType = recipientType
        self.recipients = recipients
        self.lifetime = lifetime
        self.dateFrom = dateFrom
        self.dateTo = dateTo
        self.previousMessageId = previousMessageId
        self.copyForClassTeacher = copyForClassTeacher
        self.copyForParent = copyForParent
        self.emailNotification = emailNotification
        self.sendAsDirector = sendAsDirector
        self.requireConfirmation = requireConfirmation
        self.attachments = attachments
    }

    public enum CodingKeys: String, CodingKey {
        case messageType = "MessageType"
        case title = "Title"
        case text = "Text"
        case recipientType = "RecipientType"
        case recipients = "Recipients"
        case lifetime = "Lifetime"
        case dateFrom = "DateFrom"
        case dateTo = "DateTo"
        case previousMessageId = "PreviousMessageId"
        case copyForClassTeacher = "CopyForClassTeacher"
        case copyForParent = "CopyForParent"
        case emailNotification = "EmailNotification"
        case sendAsDirector = "SendAsDirector"
        case requireConfirmation = "RequireConfirmation"
        case attachments = "Attachments"
    }
}
