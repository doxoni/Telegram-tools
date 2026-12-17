import Foundation

func check(_ value: @autoclosure () -> Bool, _ message: String) {
    if !value() { fatalError(message) }
}
func parse(_ object: [String: Any]) throws -> OfflineArchive {
    try ArchiveReader.parse(JSONSerialization.data(withJSONObject: object))
}
let own: [String: Any] = [
    "format": "telegram-tools", "schema_version": 1, "complete": true, "chat_title": "Test",
    "messages": [
        ["id": "2", "date_unix": 1767312000, "text": "new", "is_outgoing": true],
        ["id": "1", "date_unix": 1767225600, "text": "old"],
        ["id": "3", "text": "missing date"]
    ]
]
let archive = try parse(own)
check(archive.messageCount == 2, "Valid message count")
check(archive.skipped == 1, "Report skipped records")
check(archive.chats[0].messages[0].text == "old", "Chronological order")
check(archive.chats[0].messages[1].outgoing, "Outgoing direction")
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 0)!
check(archive.messages(on: Date(timeIntervalSince1970: 1767225600), calendar: calendar)[0].messages.count == 1, "Day grouping")

let desktop = try parse(["chats": ["list": [
    ["name": "First", "messages": [["id": 1, "date_unixtime": "1767225600", "from": "Alex",
        "text": ["hello ", ["type": "bold", "text": "world"]]]]],
    ["name": "Second", "messages": [["id": 1, "date": "2026-01-01T10:00:00+00:00", "photo": "photos/a.jpg", "text": "photo"]]]
]]])
check(desktop.chats.count == 2, "Multiple Desktop chats")
check(desktop.chats[0].messages[0].text == "hello world", "Rich text flattening")
check(desktop.chats[1].messages[0].attachment == "Фото", "Media description")
check(desktop.messages(on: Date(timeIntervalSince1970: 1767225600), calendar: calendar).count == 2, "Calendar across chats")

do {
    _ = try parse(["format": "telegram-tools", "schema_version": 1, "complete": false])
    fatalError("Incomplete export accepted")
} catch ArchiveReadError.incomplete {}
do {
    _ = try parse(["unrelated": []])
    fatalError("Unrelated JSON accepted")
} catch ArchiveReadError.invalid {}
do {
    _ = try ArchiveReader.parse(Data(repeating: 32, count: ArchiveReader.byteLimit + 1))
    fatalError("Oversize input accepted")
} catch ArchiveReadError.tooLarge {}
print("Archive parser and calendar checks passed")
