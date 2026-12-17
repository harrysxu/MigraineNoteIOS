import XCTest
import UserNotifications
@testable import migraine_note

final class WeekLayoutTests: XCTestCase {
    func testSundayAndMondayUseTheSameColumnAsHeader() {
        XCTAssertEqual(WeekLayout.order(first: 2), [2, 3, 4, 5, 6, 7, 1])
        for first in 1...7 {
            let order = WeekLayout.order(first: first)
            for weekday in 1...7 {
                XCTAssertEqual(order[WeekLayout.offset(weekday: weekday, first: first)], weekday)
            }
        }
        XCTAssertEqual(WeekLayout.offset(weekday: 2, first: 1), 1)
        XCTAssertEqual(WeekLayout.offset(weekday: 2, first: 2), 0)
    }

    func testCivilDayIncludesLastInstantAndDoesNotRoundUpForDisplay() throws {
        for (zone, year, month, day, hours) in [("America/Los_Angeles", 2026, 3, 8, 23),
                                              ("America/Los_Angeles", 2026, 11, 1, 25),
                                              ("America/Sao_Paulo", 2018, 11, 4, 23),
                                              ("Asia/Tokyo", 2024, 2, 29, 24)] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let noon = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
            let start = calendar.startOfDay(for: noon)
            let end = noon.endOfDay(calendar: calendar)
            let next = Date(timeIntervalSinceReferenceDate: end.timeIntervalSinceReferenceDate.nextUp)
            XCTAssertEqual(next.timeIntervalSince(start), Double(hours * 3600))
            XCTAssertEqual(calendar.component(.day, from: end.displaySecond), day)
            XCTAssertEqual(calendar.component(.second, from: end.displaySecond), 59)
            XCTAssertEqual(ReportSummary.inclusiveDays(from: start, to: end, calendar: calendar), 1)
        }
    }

    func testReminderIdentityAndTimesAcrossLanguages() throws {
        let time = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var reminder = MedicationReminder(medicationName: "虚构药 A", dosage: 0.125, unit: "mg",
                                          times: [time], weekdays: [2, 1])
        for language in AppLanguage.allCases {
            let requests = MedicationReminderManager.requests(for: reminder, language: language, locale: language.locale)
            XCTAssertEqual(requests.map(\.identifier), [1, 2].map { "\(reminder.id.uuidString)_0_\($0)" })
            for (index, request) in requests.enumerated() {
                let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
                XCTAssertTrue(trigger.repeats)
                XCTAssertEqual(trigger.dateComponents.weekday, index + 1)
                XCTAssertEqual(trigger.dateComponents.hour, Calendar.current.component(.hour, from: time))
                XCTAssertEqual(trigger.dateComponents.minute, Calendar.current.component(.minute, from: time))
                XCTAssertEqual(request.content.title, language.text("reminder.title"))
                XCTAssertEqual(request.content.body, "虚构药 A 0.125mg")
            }
        }
        reminder.weekdays = []
        let daily = MedicationReminderManager.requests(for: reminder)
        XCTAssertEqual(daily.map(\.identifier), ["\(reminder.id.uuidString)_0"])
        reminder.isEnabled = false
        XCTAssertTrue(MedicationReminderManager.requests(for: reminder).isEmpty)
    }
}
