import Foundation

// The data, kept in the same JSON shape as the Android app so trips can go between the two.

func newID() -> String { UUID().uuidString.lowercased() }

struct Answers: Codable, Equatable, Hashable {
    var days: Int = 7
    var laundry: Bool = false
    var weather: String = "warm"
    var transport: String = "fly"
    var abroad: Bool = false
    var swim: Bool = false
    var dressy: Bool = false
    var dog: Bool = false

    init(days: Int = 7, laundry: Bool = false, weather: String = "warm", transport: String = "fly",
         abroad: Bool = false, swim: Bool = false, dressy: Bool = false, dog: Bool = false) {
        self.days = days; self.laundry = laundry; self.weather = weather; self.transport = transport
        self.abroad = abroad; self.swim = swim; self.dressy = dressy; self.dog = dog
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent(Int.self, forKey: .days) ?? 7
        laundry = try c.decodeIfPresent(Bool.self, forKey: .laundry) ?? false
        weather = try c.decodeIfPresent(String.self, forKey: .weather) ?? "warm"
        transport = try c.decodeIfPresent(String.self, forKey: .transport) ?? "fly"
        abroad = try c.decodeIfPresent(Bool.self, forKey: .abroad) ?? false
        swim = try c.decodeIfPresent(Bool.self, forKey: .swim) ?? false
        dressy = try c.decodeIfPresent(Bool.self, forKey: .dressy) ?? false
        dog = try c.decodeIfPresent(Bool.self, forKey: .dog) ?? false
    }
}

struct Item: Codable, Equatable, Identifiable, Hashable {
    var id: String = newID()
    var name: String
    var qty: String? = nil
    var note: String? = nil
    var done: Bool = false
    var custom: Bool = false

    init(id: String = newID(), name: String, qty: String? = nil, note: String? = nil,
         done: Bool = false, custom: Bool = false) {
        self.id = id; self.name = name; self.qty = qty; self.note = note; self.done = done; self.custom = custom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? newID()
        name = try c.decode(String.self, forKey: .name)
        qty = try c.decodeIfPresent(String.self, forKey: .qty)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        custom = try c.decodeIfPresent(Bool.self, forKey: .custom) ?? false
    }
}

struct Category: Codable, Equatable, Identifiable, Hashable {
    var id: String = newID()
    var name: String
    var items: [Item] = []
    var custom: Bool = false

    init(id: String = newID(), name: String, items: [Item] = [], custom: Bool = false) {
        self.id = id; self.name = name; self.items = items; self.custom = custom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? newID()
        name = try c.decode(String.self, forKey: .name)
        items = try c.decodeIfPresent([Item].self, forKey: .items) ?? []
        custom = try c.decodeIfPresent(Bool.self, forKey: .custom) ?? false
    }

    var doneCount: Int { items.filter(\.done).count }
}

struct Trip: Codable, Equatable, Identifiable, Hashable {
    var id: String = newID()
    var name: String
    var created: String
    var answers: Answers
    var categories: [Category]

    init(id: String = newID(), name: String, created: String, answers: Answers, categories: [Category]) {
        self.id = id; self.name = name; self.created = created; self.answers = answers; self.categories = categories
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? newID()
        name = try c.decode(String.self, forKey: .name)
        created = try c.decodeIfPresent(String.self, forKey: .created) ?? ""
        answers = try c.decodeIfPresent(Answers.self, forKey: .answers) ?? Answers()
        categories = try c.decodeIfPresent([Category].self, forKey: .categories) ?? []
    }

    var allItems: [Item] { categories.flatMap(\.items) }
    var doneCount: Int { allItems.filter(\.done).count }
    var totalCount: Int { allItems.count }
}

struct StandardItem: Codable, Equatable, Identifiable, Hashable {
    var id: String = newID()
    var name: String
    var qty: String? = nil
    var note: String? = nil

    init(id: String = newID(), name: String, qty: String? = nil, note: String? = nil) {
        self.id = id; self.name = name; self.qty = qty; self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? newID()
        name = try c.decode(String.self, forKey: .name)
        qty = try c.decodeIfPresent(String.self, forKey: .qty)
        note = try c.decodeIfPresent(String.self, forKey: .note)
    }
}

struct AppData: Codable, Equatable {
    var trips: [Trip] = []
    var myItems: [StandardItem] = []

    init(trips: [Trip] = [], myItems: [StandardItem] = []) {
        self.trips = trips; self.myItems = myItems
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        trips = try c.decodeIfPresent([Trip].self, forKey: .trips) ?? []
        myItems = try c.decodeIfPresent([StandardItem].self, forKey: .myItems) ?? []
    }
}

/// A trip sent from one phone to another.
struct SharedTrip: Codable {
    var tripPlanner: Int = 1
    var trip: Trip
}

func plural(_ n: Int, _ word: String, _ words: String? = nil) -> String {
    "\(n) \(n == 1 ? word : (words ?? word + "s"))"
}

func progressText(_ done: Int, _ total: Int) -> String {
    if total == 0 { return "empty" }
    if done == total { return "all \(total) checked" }
    return "\(done) of \(total) checked"
}

func isBlank(_ s: String?) -> Bool { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

func trimmedOrNil(_ s: String) -> String? {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
}

private let numberPattern = try! NSRegularExpression(pattern: #"(\d+)(\s+)?(bottle|day|pair)?(s(?![a-z]))?"#)

/// The quantity one higher or lower, or nil when it can't go there, with what to say.
/// A plain number changes; in words like "2 bottles" the first number changes and the word
/// follows it (1 bottle, 2 bottles). No quantity counts as 1, and the lowest is 1.
func stepQty(_ qty: String?, _ step: Int) -> (String?, String) {
    let text = isBlank(qty) ? "1" : qty!
    let ns = text as NSString
    guard let m = numberPattern.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else {
        return (nil, "This amount has no number to change")
    }
    func group(_ i: Int) -> String? {
        let r = m.range(at: i)
        return r.location == NSNotFound ? nil : ns.substring(with: r)
    }
    let new = (Int(group(1)!) ?? 0) + step
    if new < 1 { return (nil, "1 is the lowest. Delete the item if you don't need it") }
    let space = group(2) ?? ""
    let replacement: String
    if let word = group(3) {
        replacement = "\(new)\(space)\(word)\(new == 1 ? "" : "s")"
    } else {
        replacement = "\(new)\(space)"
    }
    let result = ns.replacingCharacters(in: m.range, with: replacement)
    return (result, result)
}

/// The number shown between the minus and plus buttons.
func qtyNumber(_ qty: String) -> String {
    if let r = qty.range(of: #"\d+"#, options: .regularExpression) { return String(qty[r]) }
    return qty
}
