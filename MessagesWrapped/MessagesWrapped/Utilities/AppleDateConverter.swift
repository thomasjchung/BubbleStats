import Foundation

enum AppleDateConverter {
    static func convert(_ value: Int64) -> Date {
        var seconds = Double(value)
        // Values > 1 billion are nanoseconds
        if seconds > 1_000_000_000_000 {
            seconds /= 1_000_000_000
        }
        return Date(timeIntervalSinceReferenceDate: seconds)
    }
}
