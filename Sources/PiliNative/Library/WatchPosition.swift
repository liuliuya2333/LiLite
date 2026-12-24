import Foundation

/// Decodes an optional position without rejecting the row when the field is malformed.
struct WatchPosition: Decodable, Hashable {
  private let value: Double?

  init(from decoder: Decoder) throws {
    let c = try decoder.singleValueContainer()
    if c.decodeNil() { value = nil; return }
    let number = (try? c.decode(Double.self)) ?? (try? c.decode(String.self)).flatMap(Double.init)
    value = number.flatMap { $0.isFinite ? $0 : nil }
  }

  init(_ seconds: Int?) {
    value = seconds.map(Double.init)
  }

  func fraction(of duration: Int?) -> Double? {
    Self.fraction(seconds: value, duration: duration.map(Double.init))
  }

  static func fraction(seconds: Double?, duration: Double?) -> Double? {
    if seconds == -1 { return 1 }
    guard let seconds, seconds.isFinite, seconds >= 0, let duration, duration.isFinite, duration > 0
    else { return nil }
    return min(1, seconds / duration)
  }

  var percentFraction: Double? {
    if value == -1 { return 1 }
    guard let value, value >= 0, value <= 100 else { return nil }
    return value / 100
  }
}
