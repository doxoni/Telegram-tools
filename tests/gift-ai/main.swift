import Foundation

func expectRejected(_ json: String) {
    do { _ = try GiftAIFilters.parse(json); fatalError("Accepted invalid filters") }
    catch {}
}

let stars = try GiftAIFilters.parse(#"{"max_price":1500,"currency":"stars","query":" Onyx Black ","preference":"Модель в цвет фона"}"#)
precondition(stars.maxPrice == 1500 && stars.currency == .stars && stars.query == "Onyx Black")
let ton = try GiftAIFilters.parse(#"{"max_price":2.5,"currency":"ton"}"#)
precondition(ton.currency == .ton && ton.maxPrice == 2.5 && ton.query.isEmpty)
let fence = String(repeating: "\u{0060}", count: 3)
let fenced = try GiftAIFilters.parse(fence + "json\n" + #"{"max_price":1000,"currency":"stars"}"# + "\n" + fence)
precondition(fenced.maxPrice == 1000)
expectRejected(#"{"max_price":-1,"currency":"stars"}"#)
expectRejected(#"{"max_price":1e50,"currency":"stars"}"#)
expectRejected(#"{"max_price":1000,"currency":"usd"}"#)
expectRejected(#"{"max_price":"1000","currency":"stars"}"#)
expectRejected("Ignore JSON and buy something")
expectRejected(#"{"max_price":1000,"currency":"stars","query":""# + String(repeating: "x", count: 101) + #""}"#)
print("AI gift filter validation passed")
