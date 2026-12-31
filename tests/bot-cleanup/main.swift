import Foundation

let all = Set(BotSearchAlphabet.allCases.map(\.rawValue))
let queries = BotSearchAlphabet.queries(for: all)
assert(queries.count == Set(queries).count)
for letter in ["a", "y", "ю", "ґ", "ї", "є", "إ", "ض", "پ", "چ", "ژ", "گ", "ک", "ی"] {
    assert(queries.contains(letter), "Missing \(letter)")
}
assert(BotSearchAlphabet.queries(for: []).isEmpty)
assert(!BotSearchAlphabet.queries(for: ["latin"]).contains("ю"))

let chat: [String: Any] = [
    "id": 111, "title": "Example", "type": ["@type": "chatTypePrivate", "user_id": 22],
    "last_message": ["content": ["text": ["text": "Example preview"]]]
]
let user: [String: Any] = ["id": 22, "type": ["@type": "userTypeBot"],
                          "usernames": ["active_usernames": ["example_bot"]]]
let bot = CleanupBot.parse(chat: chat, user: user, source: "search")
assert(bot?.userID == 22 && bot?.username == "example_bot")
assert(bot?.preview == "Example preview")
var human = user
human["type"] = ["@type": "userTypeRegular"]
assert(CleanupBot.parse(chat: chat, user: human, source: "") == nil)
var wrongUser = user
wrongUser["id"] = 23
assert(CleanupBot.parse(chat: chat, user: wrongUser, source: "") == nil)
var blocked = chat
blocked["block_list"] = ["@type": "blockListMain"]
assert(CleanupBot.parse(chat: blocked, user: user, source: "") == nil)
var group = chat
group["type"] = ["@type": "chatTypeSupergroup"]
assert(CleanupBot.parse(chat: group, user: user, source: "") == nil)
let block = BotCleanupRequests.block(userID: 22)
assert((block["sender_id"] as? [String: Any])?["user_id"] as? Int == 22)
assert((block["block_list"] as? [String: Any])?["@type"] as? String == "blockListMain")
let deletion = BotCleanupRequests.deleteHistory(chatID: 111)
assert(deletion["revoke"] as? Bool == false)
assert(deletion["remove_from_chat_list"] as? Bool == true)
print("Bot cleanup checks passed")
