import XCTest
@testable import TripLogic

final class LogicTests: XCTestCase {
    func testStepping() {
        XCTAssertEqual(stepQty("8", 1).0, "9")
        XCTAssertNil(stepQty("1", -1).0)
        XCTAssertEqual(stepQty(nil, 1).0, "2")
        XCTAssertEqual(stepQty("2 bottles", -1).0, "1 bottle")
        XCTAssertEqual(stepQty("1 bottle", 1).0, "2 bottles")
        XCTAssertEqual(stepQty("enough for 12 days", 1).0, "enough for 13 days")
        XCTAssertEqual(stepQty("11 days' worth", -1).0, "10 days' worth")
        XCTAssertNil(stepQty("lots", 1).0)
    }

    private let hotTrip = Answers(days: 10, laundry: true, weather: "hot", transport: "fly", swim: true)

    func testClothingCounts() {
        let cats = Suggestions.build(hotTrip, [])
        let clothes = cats.first { $0.name == "Clothing" }!.items
        func q(_ n: String) -> String? { clothes.first { $0.name == n }?.qty }
        XCTAssertEqual(q("Underwear"), "8")      // laundry: a week of clothes plus a spare
        XCTAssertEqual(q("T-shirts"), "7")
        XCTAssertEqual(q("Shorts"), "4")
        XCTAssertEqual(q("Bathing suit"), "2")
        let toiletries = cats.first { $0.name == "Toiletries and health" }!.items
        XCTAssertEqual(toiletries.first { $0.name == "Sunscreen" }?.qty, "2 bottles")
    }

    func testCategoriesFollowAnswers() {
        let names = Suggestions.build(hotTrip, []).map(\.name)
        XCTAssertFalse(names.contains("Guide dog"))
        XCTAssertTrue(names.contains("My items"))
        var a = hotTrip
        a.abroad = true
        a.dog = true
        let abroad = Suggestions.build(a, [StandardItem(name: "Cane")])
        XCTAssertTrue(abroad.first!.items.contains { $0.name == "Passport" })
        XCTAssertTrue(abroad.contains { $0.name == "Guide dog" })
        XCTAssertEqual(abroad.first { $0.name == "My items" }!.items.map(\.name), ["Cane"])
    }

    func testRemakeKeepsChecksAndOwnItems() {
        var cats = Suggestions.build(hotTrip, [])
        let ci = cats.firstIndex { $0.name == "Clothing" }!
        let si = cats[ci].items.firstIndex { $0.name == "Socks" }!
        cats[ci].items[si].done = true
        cats[ci].items.append(Item(name: "Snorkel", custom: true))
        cats.append(Category(name: "Gifts", items: [Item(name: "Maple syrup")], custom: true))
        let trip = Trip(name: "T", created: "", answers: hotTrip, categories: cats)
        var fewer = hotTrip
        fewer.days = 4
        let again = Suggestions.remake(trip, fewer)
        let clothes = again.categories.first { $0.name == "Clothing" }!.items
        XCTAssertTrue(clothes.first { $0.name == "Socks" }!.done)
        XCTAssertEqual(clothes.first { $0.name == "Socks" }!.qty, "5")
        XCTAssertTrue(clothes.contains { $0.name == "Snorkel" })
        XCTAssertEqual(again.categories.first { $0.name == "Gifts" }!.items.map(\.name), ["Maple syrup"])
    }

    func testSharedTripRoundTrip() throws {
        let trip = Trip(name: "Florida", created: "today", answers: hotTrip, categories: Suggestions.build(hotTrip, []))
        let data = Sharing.exportTrip(trip)
        let back = try JSONDecoder().decode(SharedTrip.self, from: data).trip
        XCTAssertEqual(back, trip)
        let imported = Sharing.parseShared(data)!
        XCTAssertNotEqual(imported.id, trip.id)
        XCTAssertEqual(imported.totalCount, trip.totalCount)
    }

    /// A file sent from the Android app, with nulls and every field written out.
    func testReadsAndroidFile() {
        let json = """
        {
            "tripPlanner": 1,
            "trip": {
                "id": "a1",
                "name": "Halifax",
                "created": "December 6, 2026",
                "answers": {"days": 3, "laundry": false, "weather": "cool", "transport": "drive",
                            "abroad": false, "swim": false, "dressy": false, "dog": true},
                "categories": [
                    {"id": "c1", "name": "Clothing", "custom": false, "items": [
                        {"id": "i1", "name": "Socks", "qty": "4", "note": null, "done": true, "custom": false},
                        {"id": "i2", "name": "Rain jacket or umbrella", "qty": null, "note": null, "done": false, "custom": false}
                    ]}
                ]
            }
        }
        """
        let t = Sharing.parseShared(Data(json.utf8))
        XCTAssertNotNil(t)
        XCTAssertEqual(t?.name, "Halifax")
        XCTAssertEqual(t?.answers.dog, true)
        XCTAssertEqual(t?.categories.first?.items.first?.qty, "4")
        XCTAssertEqual(t?.doneCount, 0)   // checks start cleared
        XCTAssertNil(Sharing.parseShared(Data("not a trip".utf8)))
    }

    func testFileNameAndText() {
        let trip = Trip(name: "Côte d'Azur!", created: "", answers: hotTrip, categories: [
            Category(name: "Clothing", items: [Item(name: "Socks", qty: "8", done: true), Item(name: "Hat")]),
        ])
        XCTAssertEqual(Sharing.fileName(trip), "Cte dAzur.tripplanner.json")
        let text = Sharing.asText(trip)
        XCTAssertTrue(text.contains("CLOTHING\n[x] Socks, 8\n[ ] Hat\n"))
    }
}
