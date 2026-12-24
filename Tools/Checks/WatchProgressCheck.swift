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
    precondition(rows.map(\.watchFraction) == [0.25, 1, nil, nil, 0, 1, nil])

    let cases: [(String, Double?)] = [
      (#""progress":30"#, 0.25), (#""progress":"30""#, 0.25), (#""progress":-1"#, 1),
      (#""playback_position":-1"#, 1), (#""playback_position":100"#, 1),
      (#""playback_position":75,"progress":30"#, 0.75),
      (#""playback_position":"25.5""#, 0.255), (#""playback_position":101"#, nil),
      (#""playback_position":0"#, 0), (#""progress":-2"#, nil), (#""progress":null"#, nil),
      (#""progress_percent":0"#, 0), (#""progress_percent":"35.5""#, 0.355),
      (#""progress_percent":100"#, 1), (#""progress_percent":101"#, nil),
      (#""progress_percent":0,"progress":30"#, 0),
      (#""playback_position":25,"progress_percent":50"#, 0.25),
      (#""progress_percent":{},"progress":30"#, 0.25),
      (#""progress":"NaN""#, nil), (#""progress":true"#, nil), (#""progress":{}"#, nil),
    ]
    for (fields, expected) in cases {
      let item = try video(fields)
      precondition(item.watchFraction == expected, fields)
      precondition(item == item, fields)
    }
    let cursor = try decoder.decode(CreatorCursorReply.self, from: Data("""
      {"media_list":[{"progress_percent":0},{"progress_percent":42.5},
                     {"progress_percent":"100"},{"progress_percent":false},{}]}
      """.utf8))
    precondition(cursor.media_list?.map(\.watchFraction) == [0, 0.425, 1, nil, nil])

    let history = try decoder.decode(MineHistoryPage.self, from: Data("""
      {"list":[{"history":{"business":"archive","oid":1},"progress":-1},
               {"history":{"business":"archive","oid":2},"progress":-2,"duration":120}]}
      """.utf8))
    precondition(history.list?.compactMap(\.entry).map(\.progress) == [1, nil])

    var season = try decoder.decode(SeasonInfo.self, from: Data("""
      {"title":"test","episodes":[{"id":1,"duration":120000},{"id":2,"duration":60000}],
       "user_status":{"progress":{"last_ep_id":1,"last_time":30}}}
      """.utf8))
    precondition(season.groups.first?.episodes.map(\.watchFraction) == [0.25, nil])
    season.usesHistoryOwner = true
    precondition(season.groups.first?.episodes.map(\.watchFraction) == [nil, nil])
    season.historyProgress = .init(last_ep_id: 2, last_time: 30)
    precondition(season.groups.first?.episodes.map(\.watchFraction) == [nil, 0.5])

    let course = try decoder.decode(CourseCatalog.self, from: Data("""
      {"season_id":1,"title":"test","episodes":[{"id":1,"watchedHistory":30},
       {"id":2,"watched":true},{"id":3,"watchedHistory":10}],
       "user_status":{"progress":{"last_ep_id":3,"last_time":60}}}
      """.utf8))
    let study = course.studyByLesson
    precondition([1, 2, 3].map { study[$0]?.fraction(of: 120) } == [0.25, 1, 0.5])
    print("WatchProgressCheck passed")
  }
}
