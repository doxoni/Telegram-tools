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


let explicit = try GiftAIFilters.parse(#"{"max_price":1000,"currency":"stars","background_tone":"dark","model_tone":"light"}"#)
precondition(explicit.backgroundTone == .dark && explicit.modelTone == .light)
let inferred = try GiftAIFilters.parse(#"{"max_price":1000,"currency":"stars"}"#,
    requestText: "Подарок светлый фон темный до 1000 звезд")
precondition(inferred.backgroundTone == .dark && inferred.modelTone == .light)
precondition(GiftTone.inferred(from: "светлый подарок на тёмном фоне", subject: "background") == .dark)
expectRejected(#"{"max_price":1000,"currency":"stars","background_tone":"maybe"}"#)
precondition(GiftTone.dark.matches(GiftTone.brightness(rgb: 0x151719)))
precondition(!GiftTone.dark.matches(GiftTone.brightness(rgb: 0xFFFFFF)))
precondition(GiftTone.light.matches(GiftTone.brightness(rgb: 0xFFF5EB)))
precondition(!GiftTone.light.matches(nil))
precondition(GiftTone.any.matches(nil))

var plan = GiftSearchPlan(ids: (1...13).map(String.init) + ["1", "0"], limit: 5)
precondition(plan.batches.map(\.count) == [5, 5, 3])
precondition(plan.batches.flatMap { $0 } == (1...13).map(String.init))
precondition(plan.currentIDs == ["1", "2", "3", "4", "5"])
plan.advance(nextOffset: "page2")
precondition(plan.index == 0 && plan.offset == "page2")
plan.advance(nextOffset: "")
precondition(plan.index == 1 && plan.offset.isEmpty && plan.currentIDs == ["6", "7", "8", "9", "10"])
plan.advance(nextOffset: "same")
plan.advance(nextOffset: "same")
precondition(plan.index == 2 && plan.offset.isEmpty)
plan.advance(nextOffset: "")
precondition(!plan.hasMore && plan.currentIDs.isEmpty)
precondition(GiftSearchPlan(ids: ["1", "2"], limit: 0).batches.count == 2)
print("Gift tone and batch pagination tests passed")
