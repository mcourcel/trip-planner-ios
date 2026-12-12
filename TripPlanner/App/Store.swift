import Foundation
import Observation

/// All the trips, kept in memory for the screens and saved to a file after every change.
@MainActor
@Observable
final class Store {
    private(set) var data: AppData
    @ObservationIgnored private let file: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        file = dir.appendingPathComponent("trips.json")
        data = Store.load(file)
    }

    private static func load(_ file: URL) -> AppData {
        guard let bytes = try? Data(contentsOf: file) else { return AppData() }
        if let d = try? JSONDecoder().decode(AppData.self, from: bytes) { return d }
        // keep the unreadable file rather than overwrite it
        let stamp = Int(Date().timeIntervalSince1970)
        let copy = file.deletingLastPathComponent().appendingPathComponent("trips-unreadable-\(stamp).json")
        try? FileManager.default.copyItem(at: file, to: copy)
        return AppData()
    }

    private func save() {
        if let bytes = try? Sharing.encoder().encode(data) {
            try? bytes.write(to: file, options: .atomic)
        }
    }

    private func change(_ f: (inout AppData) -> Void) {
        f(&data)
        save()
    }

    func trip(_ id: String) -> Trip? { data.trips.first { $0.id == id } }

    // MARK: trips

    @discardableResult
    func newTrip(name: String, answers: Answers) -> Trip {
        let created = Date().formatted(.dateTime.month(.wide).day().year())
        let trip = Trip(name: name, created: created, answers: answers,
                        categories: Suggestions.build(answers, data.myItems))
        change { $0.trips.append(trip) }
        return trip
    }

    func updateTrip(_ id: String, _ f: (inout Trip) -> Void) {
        change { d in
            if let i = d.trips.firstIndex(where: { $0.id == id }) { f(&d.trips[i]) }
        }
    }

    func deleteTrip(_ id: String) { change { $0.trips.removeAll { $0.id == id } } }

    func remake(_ id: String, _ answers: Answers) { updateTrip(id) { $0 = Suggestions.remake($0, answers) } }

    func uncheckAll(_ id: String) {
        updateTrip(id) { t in
            for c in t.categories.indices { for i in t.categories[c].items.indices { t.categories[c].items[i].done = false } }
        }
    }

    // MARK: categories

    func updateCategory(_ tripId: String, _ catId: String, _ f: (inout Category) -> Void) {
        updateTrip(tripId) { t in
            if let i = t.categories.firstIndex(where: { $0.id == catId }) { f(&t.categories[i]) }
        }
    }

    @discardableResult
    func addCategory(_ tripId: String, _ name: String) -> Category {
        let cat = Category(name: name, custom: true)
        updateTrip(tripId) { $0.categories.append(cat) }
        return cat
    }

    func deleteCategory(_ tripId: String, _ catId: String) {
        updateTrip(tripId) { $0.categories.removeAll { $0.id == catId } }
    }

    // MARK: items

    func updateItem(_ tripId: String, _ catId: String, _ itemId: String, _ f: (inout Item) -> Void) {
        updateCategory(tripId, catId) { c in
            if let i = c.items.firstIndex(where: { $0.id == itemId }) { f(&c.items[i]) }
        }
    }

    func addItem(_ tripId: String, _ catId: String, name: String, qty: String?) {
        updateCategory(tripId, catId) { $0.items.append(Item(name: name, qty: qty, custom: true)) }
    }

    func deleteItem(_ tripId: String, _ catId: String, _ itemId: String) {
        updateCategory(tripId, catId) { $0.items.removeAll { $0.id == itemId } }
    }

    /// Moves an item up (-1) or down (1); false when it is already at that end.
    @discardableResult
    func moveItem(_ tripId: String, _ catId: String, _ itemId: String, _ step: Int) -> Bool {
        var moved = false
        updateCategory(tripId, catId) { c in
            guard let i = c.items.firstIndex(where: { $0.id == itemId }) else { return }
            let j = i + step
            guard c.items.indices.contains(j) else { return }
            c.items.swapAt(i, j)
            moved = true
        }
        return moved
    }

    func moveItems(_ tripId: String, _ catId: String, from: IndexSet, to: Int) {
        updateCategory(tripId, catId) { $0.items.move(fromOffsets: from, toOffset: to) }
    }

    // MARK: standard items

    @discardableResult
    func addStandard(name: String, qty: String?, note: String? = nil) -> Bool {
        if data.myItems.contains(where: { $0.name.lowercased() == name.lowercased() }) { return false }
        change { $0.myItems.append(StandardItem(name: name, qty: qty, note: note)) }
        return true
    }

    func updateStandard(_ id: String, name: String, qty: String?) {
        change { d in
            if let i = d.myItems.firstIndex(where: { $0.id == id }) { d.myItems[i].name = name; d.myItems[i].qty = qty }
        }
    }

    func setStandardQty(_ id: String, _ qty: String?) {
        change { d in
            if let i = d.myItems.firstIndex(where: { $0.id == id }) { d.myItems[i].qty = qty }
        }
    }

    func deleteStandard(_ id: String) { change { $0.myItems.removeAll { $0.id == id } } }

    /// Adds the standard items a trip's My items does not have yet; returns how many.
    func addStandardsTo(_ tripId: String) -> Int {
        guard let trip = trip(tripId) else { return 0 }
        let mine = trip.categories.first { $0.name == "My items" }
        let have = Set((mine?.items ?? []).map { $0.name.lowercased() })
        let new = data.myItems.filter { !have.contains($0.name.lowercased()) }
            .map { Item(name: $0.name, qty: $0.qty, note: $0.note) }
        if new.isEmpty { return 0 }
        updateTrip(tripId) { t in
            if let i = t.categories.firstIndex(where: { $0.name == "My items" }) {
                t.categories[i].items += new
            } else {
                t.categories.append(Category(name: "My items", items: new))
            }
        }
        return new.count
    }

    // MARK: sharing

    func importTrip(_ trip: Trip) { change { $0.trips.append(trip) } }

    /// Writes the trip to a file in the temporary folder, ready to send.
    func shareFile(_ trip: Trip) -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("shared", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(Sharing.fileName(trip))
        try? Sharing.exportTrip(trip).write(to: url, options: .atomic)
        return url
    }
}
