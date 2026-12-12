import Foundation

enum Suggestions {
    static let weather: [(key: String, label: String)] = [
        ("hot", "Hot, beach or summer weather"),
        ("warm", "Warm, pleasant days and cooler evenings"),
        ("cool", "Cool, spring or fall weather"),
        ("cold", "Cold, winter weather"),
        ("mixed", "A bit of everything, or not sure"),
    ]
    static let transport: [(key: String, label: String)] = [
        ("fly", "Flying"),
        ("train", "Train or bus"),
        ("drive", "Driving"),
    ]

    static let order = [
        "Documents and bookings", "Clothing", "Toiletries and health", "Electronics",
        "Guide dog", "Before you leave", "My items",
    ]

    static func weatherLabel(_ key: String) -> String { weather.first { $0.key == key }?.label ?? key }
    static func transportLabel(_ key: String) -> String { transport.first { $0.key == key }?.label ?? key }

    /// "hot weather", from "Hot, beach or summer weather".
    static func weatherShort(_ key: String) -> String {
        (weatherLabel(key).components(separatedBy: ",").first ?? "").lowercased() + " weather"
    }

    private static func item(_ name: String, _ qty: CustomStringConvertible? = nil, note: String? = nil) -> Item {
        Item(name: name, qty: qty.map { $0.description }, note: note)
    }

    private static func up(_ x: Double) -> Int { Int(x.rounded(.up)) }

    static func clothingDays(_ days: Int, _ laundry: Bool) -> Int { laundry && days > 7 ? min(days, 7) : days }

    static func build(_ a: Answers, _ myItems: [StandardItem]) -> [Category] {
        let days = a.days
        let flying = a.transport == "fly"
        let c = clothingDays(days, a.laundry)
        let hot = a.weather == "hot"
        let sunny = ["hot", "warm", "mixed"].contains(a.weather) || a.swim

        var docs: [Item] = []
        if a.abroad {
            docs.append(item("Passport", note: "Check it is valid for at least 6 months after you come home"))
            docs.append(item("Visa or travel authorization, if the country needs one"))
        }
        docs.append(item("Photo ID or driver's licence"))
        switch a.transport {
        case "fly":
            docs.append(item("Plane tickets or booking number"))
            docs.append(item("Check in online and get boarding passes", note: "Usually opens 24 hours before the flight"))
            docs.append(item("Taxi or ride to the airport booked"))
            docs.append(item("Ride from the airport at the other end"))
            docs.append(item("Airline assistance requested, if you want it",
                             note: "Ask for meet and assist when booking or at least 48 hours before"))
        case "train":
            docs.append(item("Train or bus tickets"))
            docs.append(item("Taxi or ride to the station booked"))
            docs.append(item("Ride from the station at the other end"))
        default:
            docs.append(item("Car insurance and registration papers"))
            docs.append(item("Roadside assistance phone number"))
            docs.append(item("Car checked: gas, oil, tires"))
        }
        docs.append(item("Hotel or place to stay booked, confirmation saved"))
        docs.append(item("Health insurance card"))
        if a.abroad {
            docs.append(item("Travel medical insurance"))
            docs.append(item("Some cash in the local currency"))
        }
        docs.append(item("Credit and debit cards"))
        docs.append(item("Some cash"))
        docs.append(item("Emergency contacts and copies of documents, saved on your phone"))

        var clothes = [
            item("Underwear", c + 1),
            item("Socks", c + 1),
            item(hot ? "T-shirts" : "Shirts or tops", c),
        ]
        switch a.weather {
        case "hot":
            clothes.append(item("Shorts", max(1, up(Double(c) / 2))))
            clothes.append(item("Pants", 1))
        case "warm", "mixed":
            clothes.append(item("Shorts", max(1, up(Double(c) / 3))))
            clothes.append(item("Pants", max(1, up(Double(c) / 3))))
        default:
            clothes.append(item("Pants", max(2, up(Double(c) / 3))))
        }
        if !hot {
            clothes.append(item("Sweater or hoodie", a.weather == "warm" || a.weather == "mixed" || c <= 3 ? 1 : 2))
        }
        clothes.append(item("Pajamas", c <= 4 ? 1 : 2))
        if ["warm", "cool", "mixed"].contains(a.weather) {
            clothes.append(item("Light jacket"))
            clothes.append(item("Rain jacket or umbrella"))
        }
        if a.weather == "cold" {
            clothes.append(item("Warm winter coat"))
            clothes.append(item("Hat, gloves and scarf"))
            clothes.append(item("Winter boots"))
            clothes.append(item("Long underwear", max(1, up(Double(c) / 3))))
        }
        clothes.append(item("Comfortable walking shoes"))
        if a.swim {
            clothes.append(item("Bathing suit", days <= 3 ? 1 : 2, note: "Two lets one dry while you wear the other"))
        }
        if a.swim || hot { clothes.append(item("Sandals or flip flops")) }
        if sunny {
            clothes.append(item("Sun hat or cap"))
            clothes.append(item("Sunglasses"))
        }
        if a.dressy {
            clothes.append(item("Dressy outfit", days <= 4 ? 1 : 2))
            clothes.append(item("Dress shoes"))
        }
        clothes.append(item("Bag for dirty laundry"))

        var toiletries = [
            item("Toothbrush and toothpaste"),
            item("Deodorant"),
            item("Shampoo and soap, if the hotel does not have them"),
            item("Comb or hairbrush"),
            item("Razor or shaver"),
            item("Prescription medications", "enough for \(days + 3) days",
                 note: "A few extra days in case of delays. Keep them in your carry-on"),
            item("Pain reliever"),
            item("Bandages and a small first aid kit"),
            item("Hand sanitizer"),
        ]
        if sunny {
            let bottles = days <= 5 ? 1 : (days <= 10 ? 2 : 3)
            var note = "SPF 30 or higher. Use about one ounce, a shot glass full, for each full application"
            if flying { note += ". Liquids in a carry-on must be 100 millilitres, 3.4 ounces, or less" }
            toiletries.append(item("Sunscreen", plural(bottles, "bottle"), note: note))
            toiletries.append(item("Lip balm with SPF"))
        }
        if hot {
            toiletries.append(item("After-sun lotion or aloe"))
            toiletries.append(item("Insect repellent"))
        }
        if a.weather == "cold" { toiletries.append(item("Moisturizer and lip balm for dry winter air")) }
        if flying { toiletries.append(item("Clear bag for carry-on liquids")) }

        var electronics = [
            item("Phone and charger"),
            item("Headphones or earbuds"),
            item("Power bank, charged"),
            item("Books, podcasts or music downloaded for the trip"),
        ]
        if a.abroad {
            electronics.append(item("Plug adapter for the country"))
            electronics.append(item("Phone plan set up for roaming, or a local SIM"))
        }
        if flying { electronics.append(item("Chargers and power bank in your carry-on, not your checked bag")) }

        var dog: [Item] = []
        if a.dog {
            dog.append(item("Dog food", "\(days + 2) days' worth"))
            dog.append(item("Food and water bowls"))
            dog.append(item("Harness and leash"))
            dog.append(item("Waste bags", days * 3))
            dog.append(item("Dog's medications"))
            dog.append(item("Vaccination and health records",
                            note: a.abroad ? "Some countries need an import permit too" : nil))
            dog.append(item("Dog bed or blanket"))
            dog.append(item("Toy or chew"))
            if flying {
                dog.append(item("Airline told you are travelling with a guide dog",
                                note: "Many airlines need a form 48 hours before"))
            }
        }

        var before = [
            item("Tell someone your plans and where you are staying"),
            item("Hold the mail or ask a neighbour to collect it"),
            item("Arrange care for pets and plants"),
            item("Take out the garbage and recycling"),
            item("Turn down the heat or air conditioning"),
            item("Unplug small appliances"),
            item("Lock the doors and windows"),
        ]
        if days >= 4 { before.insert(item("Eat or toss food in the fridge that will spoil"), at: 4) }
        if a.abroad { before.insert(item("Tell your bank and credit card company you are travelling"), at: 0) }

        let mine = myItems.map { Item(name: $0.name, qty: $0.qty, note: $0.note) }

        let byName: [String: [Item]] = [
            "Documents and bookings": docs, "Clothing": clothes,
            "Toiletries and health": toiletries, "Electronics": electronics,
            "Guide dog": dog, "Before you leave": before, "My items": mine,
        ]
        return order.filter { !(byName[$0] ?? []).isEmpty || $0 == "My items" }
            .map { Category(name: $0, items: byName[$0] ?? []) }
    }

    static func summary(_ a: Answers) -> String {
        var parts = [
            plural(a.days, "day"),
            weatherShort(a.weather),
            transportLabel(a.transport).lowercased(),
        ]
        if a.abroad { parts.append("leaving the country") }
        if a.swim { parts.append("swimming") }
        if a.dressy { parts.append("a dressy occasion") }
        if a.dog { parts.append("with a guide dog") }
        var text = parts.joined(separator: ", ") + "."
        let c = clothingDays(a.days, a.laundry)
        if c < a.days { text += " Clothing is planned for \(c) days, since you can do laundry." }
        text += " Underwear and socks are one per day plus a spare."
        return text
    }

    private struct Key: Hashable { let cat: String; let item: String }

    /// Remake a trip's list for new answers, keeping checks and the user's own items.
    static func remake(_ trip: Trip, _ a: Answers) -> Trip {
        var doneNames = Set<Key>()
        for c in trip.categories { for i in c.items where i.done { doneNames.insert(Key(cat: c.name, item: i.name)) } }
        var fresh = build(a, []).map { c -> Category in
            var c = c
            c.items = c.items.map { var i = $0; i.done = doneNames.contains(Key(cat: c.name, item: i.name)); return i }
            return c
        }
        for old in trip.categories {
            let keepAll = old.custom || old.name == "My items"
            let own = old.items.filter { $0.custom || keepAll }
            let i = fresh.firstIndex { $0.name == old.name }
            if keepAll {
                if let i { fresh[i].items = own } else { var o = old; o.items = own; fresh.append(o) }
            } else if !own.isEmpty {
                if let i { fresh[i].items += own } else { fresh.append(Category(name: old.name, items: own, custom: true)) }
            }
        }
        var t = trip
        t.answers = a
        t.categories = fresh
        return t
    }
}

/// Turning trips into files and text to send, and reading them back.
enum Sharing {
    static func encoder(pretty: Bool = true) -> JSONEncoder {
        let e = JSONEncoder()
        if pretty { e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] }
        return e
    }

    static func exportTrip(_ trip: Trip) -> Data {
        (try? encoder().encode(SharedTrip(trip: trip))) ?? Data()
    }

    /// Reads a shared trip; returns it with fresh ids and checks cleared, or nil if it isn't one.
    static func parseShared(_ data: Data) -> Trip? {
        guard var t = try? JSONDecoder().decode(SharedTrip.self, from: data).trip else { return nil }
        t.id = newID()
        t.categories = t.categories.map { c in
            var c = c
            c.id = newID()
            c.items = c.items.map { var i = $0; i.id = newID(); i.done = false; return i }
            return c
        }
        return t
    }

    static func fileName(_ trip: Trip) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _-"))
        let safe = String(trip.name.unicodeScalars.filter { $0.isASCII && allowed.contains($0) })
            .trimmingCharacters(in: .whitespaces)
        return (safe.isEmpty ? "trip" : safe) + ".tripplanner.json"
    }

    static func asText(_ trip: Trip) -> String {
        var s = "\(trip.name): packing list\n"
        s += Suggestions.summary(trip.answers) + "\n"
        for c in trip.categories where !c.items.isEmpty {
            s += "\n" + c.name.uppercased() + "\n"
            for i in c.items {
                s += i.done ? "[x] " : "[ ] "
                s += i.name
                if !isBlank(i.qty) { s += ", \(i.qty!)" }
                s += "\n"
            }
        }
        return s
    }
}
