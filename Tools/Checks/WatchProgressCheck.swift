import Foundation

@main
struct WatchProgressCheck {
  static func main() throws {
    let decoder = JSONDecoder()
    func video(_ fields: String) throws -> Video {
      let json = #"{"bvid":"BV17x411w7KC","title":"test","pic":"","duration":120,\#(fields)}"#
      return try decoder.decode(Video.self, from: Data(json.utf8))
    }
    let rows = try decoder.decode([LaterMedia].self, from: Data("""
      [{"duration":120,"progress":30},{"progress":-1},{"duration":0,"progress":30},
       {"progress":30},{"duration":120,"progress":0},{"duration":120,"progress":150},{}]
      """.utf8))
    precondition(rows.map(\.watchFraction) == [0.25, 1, nil, nil, nil, 1, nil])

    let cases: [(String, Double?)] = [
      (#""progress":30"#, 0.25), (#""progress":"30""#, 0.25), (#""progress":-1"#, 1),
      (#""playback_position":-1"#, 1), (#""playback_position":100"#, 1),
      (#""playback_position":75,"progress":30"#, 0.75),
      (#""playback_position":"25.5""#, 0.255), (#""playback_position":101"#, nil),
      (#""playback_position":0"#, nil), (#""progress":-2"#, nil), (#""progress":null"#, nil),
      (#""progress":"NaN""#, nil), (#""progress":true"#, nil), (#""progress":{}"#, nil),
    ]
    for (fields, expected) in cases {
      let item = try video(fields)
      precondition(item.watchFraction == expected, fields)
      precondition(item == item, fields)
    }
    print("WatchProgressCheck passed")
  }
}
