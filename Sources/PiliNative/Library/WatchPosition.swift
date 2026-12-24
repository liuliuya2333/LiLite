import Foundation

/// A list item can carry elapsed seconds (progress) or a percentage (playback_position).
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
    if value == -1 { return 1 }
    guard let value, value > 0, let duration, duration > 0 else { return nil }
    return min(1, value / Double(duration))
  }

  var percentFraction: Double? {
    if value == -1 { return 1 }
    guard let value, value > 0, value <= 100 else { return nil }
    return value / 100
  }
}
