import Foundation

/// Short labels for the timing shown on each row.
public enum TodoFormat {
    /// "<1m", "12m", "3h 20m", "2d 4h", "3w 2d"
    public static func duration(_ interval: TimeInterval) -> String {
        var minutes = Int(interval / 60)
        if minutes < 1 { return "<1m" }
        var units: [(Int, String)] = []
        for (size, suffix) in [(7 * 24 * 60, "w"), (24 * 60, "d"), (60, "h"), (1, "m")] {
            units.append((minutes / size, suffix))
            minutes %= size
        }
        // Largest non-zero unit, plus the next one down if it isn't zero.
        guard let first = units.firstIndex(where: { $0.0 > 0 }) else { return "<1m" }
        var parts = ["\(units[first].0)\(units[first].1)"]
        if first + 1 < units.count, units[first + 1].0 > 0 {
            parts.append("\(units[first + 1].0)\(units[first + 1].1)")
        }
        return parts.joined(separator: " ")
    }

    /// "Today", "Tomorrow", "Yesterday", a weekday within the next 6 days,
    /// otherwise "Jan 5" (with the year if it isn't this year).
    public static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current, locale: Locale = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        let start = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        if days == 1 { return "Tomorrow" }
        if days == -1 { return "Yesterday" }
        let f = DateFormatter()
        f.locale = locale
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        if days > 1 && days < 7 {
            f.setLocalizedDateFormatFromTemplate("EEE")
        } else if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            f.setLocalizedDateFormatFromTemplate("MMMd")
        } else {
            f.setLocalizedDateFormatFromTemplate("MMMdyyyy")
        }
        return f.string(from: date)
    }

    /// When a to-do was created: "2:14 PM" today, otherwise its day label.
    public static func created(_ date: Date, now: Date = Date(), calendar: Calendar = .current, locale: Locale = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            let f = DateFormatter()
            f.locale = locale
            f.timeZone = calendar.timeZone
            f.timeStyle = .short
            f.dateStyle = .none
            return f.string(from: date)
        }
        return day(date, now: now, calendar: calendar, locale: locale)
    }

    /// Full timing for the row's tooltip, one fact per line.
    public static func details(for todo: Todo, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        let dayOnly = DateFormatter()
        dayOnly.dateStyle = .full
        dayOnly.timeStyle = .none

        var lines = ["Created \(f.string(from: todo.createdAt))"]
        if let due = todo.dueDate { lines.append("Due \(dayOnly.string(from: due))") }
        if let done = todo.completedAt, todo.isDone {
            lines.append("Completed \(f.string(from: done))")
            if let late = todo.daysLate(calendar: calendar) {
                lines.append(late <= 0 ? "Done on time" : "Done \(late)d late")
            } else if let took = todo.timeToComplete {
                lines.append("Took \(duration(took))")
            }
        }
        return lines.joined(separator: "\n")
    }
}
