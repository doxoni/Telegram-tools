import Foundation

let response: [String: Any] = ["gifts": [
    ["gift": ["id": "9007199254740993"], "resale_count": 5, "title": "Mask"],
    ["gift": ["id": NSNumber(value: 42)], "resale_count": 2, "title": "Ring"],
    ["gift": ["id": "42"], "resale_count": 2, "title": "Duplicate"],
    ["gift": ["id": "3"], "resale_count": 0, "title": "Unavailable"],
    ["gift": ["id": ""], "resale_count": 1, "title": "Invalid"]
]]
let collections = GiftCollection.parse(response)
assert(collections.map(\.id) == ["9007199254740993", "42"])
assert(collections.map(\.title) == ["Mask", "Ring"])
let ids = collections.map(\.id)
assert(GiftCollection.searchIDs(ids, selected: []).count == 2)
assert(GiftCollection.searchIDs(ids, selected: ["9007199254740993", "42"]) == ids)
assert(GiftCollection.searchIDs(ids, selected: ["42"]) == ["42"])
assert(GiftCollection.searchIDs(ids, selected: ["missing"]).isEmpty)
assert(GiftCollection.parse([:]).isEmpty)
print("Gift collection selection checks passed")
