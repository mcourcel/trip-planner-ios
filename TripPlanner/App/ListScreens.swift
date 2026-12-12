import SwiftUI

// MARK: one category

struct CategoryView: View {
    let tripId: String
    let catId: String
    @Environment(Store.self) private var store
    @Environment(Announcer.self) private var announcer
    @Environment(Router.self) private var router
    @State private var editing: Item?
    @State private var renaming = false
    @State private var deleting = false
    @State private var text = ""

    var body: some View {
        if let trip = store.trip(tripId), let cat = trip.categories.first(where: { $0.id == catId }) {
            content(trip, cat)
        } else {
            ContentUnavailableView("This list was deleted", systemImage: "list.bullet")
        }
    }

    private func content(_ trip: Trip, _ cat: Category) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(progressText(cat.doneCount, cat.items.count))
                        .font(.headline).foregroundStyle(Palette.muted)
                    ProgressBar(done: cat.doneCount, total: cat.items.count)
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.clear)
            }
            Section {
                ForEach(cat.items) { item in
                    ItemRow(
                        item: item,
                        onToggle: { toggleItem(store, announcer, tripId, catId, item) },
                        onStep: { stepItem(store, announcer, tripId, catId, item, $0) },
                        onEdit: { editing = item },
                        onDelete: { delete(item) }
                    )
                }
                .onMove { store.moveItems(tripId, catId, from: $0, to: $1) }
            }
            AddItemSection { name, qty in
                store.addItem(tripId, catId, name: name, qty: qty)
                announcer.say("\(name) added")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(cat.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Rename category", systemImage: "pencil") { text = cat.name; renaming = true }
                    Button("Delete category", systemImage: "trash", role: .destructive) { deleting = true }
                } label: {
                    Label("Category options", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $editing) { item in
            ItemEditor(
                item: item,
                onSave: { n, q, note in
                    store.updateItem(tripId, catId, item.id) { $0.name = n; $0.qty = q; $0.note = note; $0.custom = true }
                },
                onDelete: { delete(item) },
                onMove: { step in
                    let moved = store.moveItem(tripId, catId, item.id, step)
                    announcer.say(moved ? (step < 0 ? "Moved up" : "Moved down")
                                  : (step < 0 ? "Already at the top" : "Already at the bottom"))
                },
                onMakeStandard: { makeStandard(store, announcer, item) }
            )
        }
        .alert("Rename category", isPresented: $renaming) {
            TextField("Category name", text: $text)
            Button("Save") {
                guard let n = trimmedOrNil(text) else { return }
                store.updateCategory(tripId, catId) { $0.name = n; $0.custom = true }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete \(cat.name)?", isPresented: $deleting) {
            Button("Delete", role: .destructive) {
                router.back()
                store.deleteCategory(tripId, catId)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The category and its \(plural(cat.items.count, "item")) will be deleted.")
        }
    }

    private func delete(_ item: Item) {
        store.deleteItem(tripId, catId, item.id)
        announcer.say("\(item.name) deleted")
    }
}

// MARK: what's left

struct LeftView: View {
    let tripId: String
    @Environment(Store.self) private var store
    @Environment(Announcer.self) private var announcer
    // the items not checked when the screen opened stay listed, so checking one doesn't move the others
    @State private var shown: Set<String>?
    @State private var editing: Editing?

    struct Group: Identifiable {
        let cat: Category
        let items: [Item]
        var id: String { cat.id }
    }

    struct Editing: Identifiable {
        let catId: String
        let item: Item
        var id: String { item.id }
    }

    var body: some View {
        let trip = store.trip(tripId)
        let groups: [Group] = (trip?.categories ?? []).compactMap { c in
            let items = c.items.filter { shown?.contains($0.id) ?? !$0.done }
            return items.isEmpty ? nil : Group(cat: c, items: items)
        }
        List {
            if groups.isEmpty {
                Text("Everything is checked. Have a great trip!")
                    .font(.headline)
                    .listRowBackground(Color.clear)
            }
            ForEach(groups) { group in
                let cat = group.cat
                Section {
                    ForEach(group.items) { item in
                        ItemRow(
                            item: item,
                            onToggle: { toggleItem(store, announcer, tripId, cat.id, item) },
                            onStep: { stepItem(store, announcer, tripId, cat.id, item, $0) },
                            onEdit: { editing = Editing(catId: cat.id, item: item) },
                            onDelete: { delete(cat.id, item) }
                        )
                    }
                } header: {
                    Text(cat.name).accessibilityAddTraits(.isHeader)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle("What's left")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if shown == nil, let trip {
                shown = Set(trip.allItems.filter { !$0.done }.map(\.id))
            }
        }
        .sheet(item: $editing) { e in
            ItemEditor(
                item: e.item,
                onSave: { n, q, note in
                    store.updateItem(tripId, e.catId, e.item.id) { $0.name = n; $0.qty = q; $0.note = note; $0.custom = true }
                },
                onDelete: { delete(e.catId, e.item) },
                onMove: nil,
                onMakeStandard: { makeStandard(store, announcer, e.item) }
            )
        }
    }

    private func delete(_ catId: String, _ item: Item) {
        store.deleteItem(tripId, catId, item.id)
        announcer.say("\(item.name) deleted")
    }
}

// MARK: standard items

struct StandardView: View {
    @Environment(Store.self) private var store
    @Environment(Announcer.self) private var announcer
    @State private var editing: StandardItem?

    var body: some View {
        List {
            Section {
                Text("Things you always bring. They are added to the My items list of every new trip.")
                    .foregroundStyle(Palette.muted)
                    .listRowBackground(Color.clear)
            }
            if !store.data.myItems.isEmpty {
                Section {
                    ForEach(store.data.myItems) { m in
                        StandardRow(item: m,
                                    onStep: { step(m, $0) },
                                    onEdit: { editing = m },
                                    onDelete: { delete(m) })
                    }
                }
            }
            AddItemSection { name, qty in
                announcer.say(store.addStandard(name: name, qty: qty) ? "\(name) added" : "\(name) is already on the list")
            }
            if !store.data.myItems.isEmpty && !store.data.trips.isEmpty {
                Section {
                    Menu("Add these to a trip already made") {
                        ForEach(store.data.trips) { t in
                            Button(t.name) {
                                let n = store.addStandardsTo(t.id)
                                announcer.say(n == 0 ? "\(t.name) already has them all"
                                              : "\(plural(n, "item")) added to \(t.name)")
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle("My standard items")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { m in StandardEditor(item: m) }
    }

    private func step(_ m: StandardItem, _ s: Int) {
        let (new, msg) = stepQty(m.qty, s)
        if let new { store.setStandardQty(m.id, new) } else { announcer.say(msg) }
    }

    private func delete(_ m: StandardItem) {
        store.deleteStandard(m.id)
        announcer.say("\(m.name) deleted")
    }
}

struct StandardRow: View {
    let item: StandardItem
    let onStep: (Int) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    private var hasQty: Bool { !isBlank(item.qty) }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                if hasQty && Int(item.qty!) == nil {
                    Text(item.qty!).font(.subheadline).foregroundStyle(Palette.muted)
                }
            }
            Spacer(minLength: 0)
            if hasQty { QtyStepper(qty: item.qty!, onStep: onStep) }
            Button(action: onEdit) {
                Image(systemName: "pencil").foregroundStyle(Palette.muted).frame(width: 30, height: 34)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .listRowBackground(Palette.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.name)
        .accessibilityValue(item.qty ?? "")
        .accessibilityAction(.default) { onEdit() }
        .adjustable(hasQty, onStep)
        .accessibilityAction(named: "Edit") { onEdit() }
        .accessibilityAction(named: "Delete") { onDelete() }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive, action: onDelete) { Label("Delete", systemImage: "trash") }
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
        }
    }
}

struct StandardEditor: View {
    let item: StandardItem
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var qty = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("How many (optional)", text: $qty)
            }
            .navigationTitle("Edit standard item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateStandard(item.id, name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                             qty: trimmedOrNil(qty))
                        dismiss()
                    }
                    .disabled(isBlank(name))
                }
            }
            .onAppear { name = item.name; qty = item.qty ?? "" }
        }
    }
}

// MARK: help

struct HelpView: View {
    private let sections: [(String, String)] = [
        ("Starting a trip", "Tap New trip. Give the trip a name and answer a few questions: how many days, the weather, how you are travelling, and whether you are leaving the country, swimming, need dressy clothes or are bringing a guide dog. For trips over a week, if you can do laundry, clothing is planned for 7 days."),
        ("Your checklist", "The list is grouped into categories. Clothing says how many of each to pack: one pair of underwear and socks per day plus a spare, one shirt per day, and so on. Sunscreen says how many bottles to bring."),
        ("Checking things off", "Tap an item to check it, and tap again to uncheck it. Use the minus and plus buttons to change how many. With VoiceOver, each item is one element: double tap to check it, swipe up or down to change how many, and use the actions rotor for Edit and Delete. You can also swipe left on an item to edit or delete it."),
        ("What's left", "On a trip's page, What's left lists everything not checked yet, from all categories."),
        ("Changing the list", "Add an item is at the bottom of each category. The edit button on an item lets you rename it, change the amount, add a note, move it, delete it, or bring it on every trip. You can also touch and hold an item, then drag it to a new place. Change trip details, in Trip options, asks the questions again and remakes the list, keeping your checks and your own items."),
        ("My standard items", "Things you always bring. They are added to every new trip."),
        ("Sharing", "In Trip options, Share as a list sends a plain text checklist by message or email. Send this trip to another phone sends a file that Trip Planner on another iPhone or Android phone can open, with the checks cleared so the other person can pack on their own. To open a trip someone sent you, tap the file and share it to Trip Planner, or use Import a trip from a file on the main screen."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(sections, id: \.0) { h, body in
                    Text(h)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Palette.primary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 14)
                    Text(body)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.background)
        .navigationTitle("How it works")
        .navigationBarTitleDisplayMode(.inline)
    }
}
