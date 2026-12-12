import SwiftUI

// MARK: home

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(Router.self) private var router
    let onNew: () -> Void
    let onImport: () -> Void

    var body: some View {
        List {
            if store.data.trips.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Where are you off to?")
                            .font(.title.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text("Answer a few questions about your trip and get a packing list, with how many of each thing to bring. Then check things off as you get ready.")
                        Button("Plan a trip", action: onNew)
                            .buttonStyle(.borderedProminent)
                            .padding(.top, 6)
                    }
                    .foregroundStyle(Palette.onPrimaryContainer)
                    .padding(.vertical, 12)
                    .listRowBackground(Palette.primaryContainer)
                }
            }
            ForEach(store.data.trips) { trip in
                NavigationLink(value: Route.trip(trip.id)) { TripCard(trip: trip) }
                    .listRowBackground(Palette.card)
            }
        }
        .listRowSpacing(10)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle("Trip Planner")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button("My standard items", systemImage: "star") { router.go(.standard) }
                    Button("Import a trip from a file", systemImage: "square.and.arrow.down", action: onImport)
                    Button("How it works", systemImage: "questionmark.circle") { router.go(.help) }
                } label: {
                    Label("More options", systemImage: "ellipsis.circle")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onNew) { Label("New trip", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.secondary)
            }
        }
    }
}

struct TripCard: View {
    let trip: Trip
    var body: some View {
        let done = trip.doneCount, total = trip.totalCount
        let ready = done == total && total > 0
        VStack(alignment: .leading, spacing: 6) {
            Text(trip.name).font(.title3.weight(.semibold))
            Text("\(plural(trip.answers.days, "day")), \(Suggestions.weatherShort(trip.answers.weather))")
                .font(.subheadline).foregroundStyle(Palette.muted)
            ProgressBar(done: done, total: total).padding(.top, 6)
            Text(ready ? "All packed and ready" : progressText(done, total))
                .font(.footnote.weight(.medium))
                .foregroundStyle(ready ? Palette.tertiary : Palette.muted)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: the trip questions

struct TripForm: View {
    let existing: Trip?
    let onDone: (String, Answers) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(Announcer.self) private var announcer

    @State private var name = ""
    @State private var daysText = ""
    @State private var laundry = true
    @State private var weather: String?
    @State private var transport: String?
    @State private var abroad = false
    @State private var swim = false
    @State private var dressy = false
    @State private var dog = false
    @State private var tried = false
    @State private var loaded = false

    private var days: Int? {
        guard let d = Int(daysText), (1...365).contains(d) else { return nil }
        return d
    }

    private var problems: [String] {
        var p: [String] = []
        if existing == nil && isBlank(name) { p.append("a name") }
        if days == nil { p.append("the number of days, from 1 to 365") }
        if weather == nil { p.append("the weather") }
        if transport == nil { p.append("how you are travelling") }
        return p
    }

    var body: some View {
        NavigationStack {
            Form {
                if existing == nil {
                    Section {
                        TextField("Trip name, such as where you are going", text: $name)
                            .textInputAutocapitalization(.words)
                    } header: { heading("Trip name") }
                }
                Section {
                    HStack {
                        TextField("Days", text: $daysText)
                            .keyboardType(.numberPad)
                            .onChange(of: daysText) { _, t in
                                let digits = String(t.filter(\.isNumber).prefix(3))
                                if digits != t { daysText = digits }
                            }
                        Stepper("Days", value: Binding(
                            get: { days ?? 7 },
                            set: { daysText = String($0) }
                        ), in: 1...365)
                        .labelsHidden()
                        .accessibilityLabel("Days")
                    }
                    if (days ?? 0) > 7 {
                        Toggle("I can do laundry during the trip", isOn: $laundry)
                    }
                } header: { heading("How many days is the trip?") }

                Section {
                    Picker("Weather", selection: $weather) {
                        ForEach(Suggestions.weather, id: \.key) { Text($0.label).tag(Optional($0.key)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: { heading("What will the weather be like?") }

                Section {
                    Picker("Travelling by", selection: $transport) {
                        ForEach(Suggestions.transport, id: \.key) { Text($0.label).tag(Optional($0.key)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: { heading("How are you travelling?") }

                Section {
                    Toggle("Leaving the country", isOn: $abroad)
                    Toggle("Swimming", isOn: $swim)
                    Toggle("Dressy clothes, for a special occasion or business", isOn: $dressy)
                    Toggle("Bringing a guide dog", isOn: $dog)
                } header: { heading("Anything else?") }

                Section {
                    if tried && !problems.isEmpty {
                        Text("Please fill in " + problems.joined(separator: ", ") + ".")
                            .foregroundStyle(.red)
                    }
                    Button(action: submit) {
                        Text(existing == nil ? "Make my checklist" : "Remake the list")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    .listRowBackground(Color.clear)
                } footer: {
                    if existing != nil {
                        Text("What you have checked stays checked, and items you added are kept. Amounts go back to the suggested numbers.")
                    }
                }
            }
            .navigationTitle(existing == nil ? "New trip" : "Change trip details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear(perform: load)
        }
    }

    private func heading(_ s: String) -> some View {
        Text(s).accessibilityAddTraits(.isHeader)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let t = existing else { return }
        let a = t.answers
        name = t.name
        daysText = String(a.days)
        laundry = a.laundry || a.days <= 7
        weather = a.weather
        transport = a.transport
        abroad = a.abroad; swim = a.swim; dressy = a.dressy; dog = a.dog
    }

    private func submit() {
        tried = true
        if !problems.isEmpty {
            announcer.speak("Please fill in " + problems.joined(separator: ", "))
            return
        }
        let d = days!
        onDone(name.trimmingCharacters(in: .whitespacesAndNewlines),
               Answers(days: d, laundry: d > 7 && laundry, weather: weather!, transport: transport!,
                       abroad: abroad, swim: swim, dressy: dressy, dog: dog))
    }
}

// MARK: one trip

struct TripView: View {
    let tripId: String
    @Environment(Store.self) private var store
    @Environment(Announcer.self) private var announcer
    @Environment(Router.self) private var router
    @State private var editing = false
    @State private var askCategory = false
    @State private var renaming = false
    @State private var unchecking = false
    @State private var deleting = false
    @State private var text = ""

    var body: some View {
        if let trip = store.trip(tripId) {
            content(trip)
        } else {
            ContentUnavailableView("This trip was deleted", systemImage: "suitcase")
        }
    }

    private func content(_ trip: Trip) -> some View {
        let done = trip.doneCount, total = trip.totalCount
        return List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(done == total && total > 0 ? "All packed and ready" : progressText(done, total))
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    ProgressBar(done: done, total: total)
                    Text(Suggestions.summary(trip.answers)).font(.subheadline)
                    Text("Made on \(trip.created)").font(.footnote)
                    if done < total {
                        Button("What's left, \(total - done) not checked") { router.go(.left(trip.id)) }
                            .buttonStyle(.bordered)
                            .padding(.top, 4)
                    }
                }
                .foregroundStyle(Palette.onPrimaryContainer)
                .padding(.vertical, 8)
                .listRowBackground(Palette.primaryContainer)
            }

            Section {
                ForEach(trip.categories) { cat in
                    NavigationLink(value: Route.category(trip.id, cat.id)) {
                        HStack(spacing: 14) {
                            CategoryBadge(name: cat.name)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(cat.name).font(.headline)
                                Text(progressText(cat.doneCount, cat.items.count))
                                    .font(.subheadline).foregroundStyle(Palette.muted)
                                ProgressBar(done: cat.doneCount, total: cat.items.count)
                            }
                        }
                        .padding(.vertical, 6)
                        .accessibilityElement(children: .combine)
                    }
                    .listRowBackground(Palette.card)
                }
                Button {
                    text = ""
                    askCategory = true
                } label: {
                    Label("Add a category", systemImage: "plus")
                }
                .listRowBackground(Palette.card)
            } header: {
                Text("Categories").accessibilityAddTraits(.isHeader)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Change trip details", systemImage: "slider.horizontal.3") { editing = true }
                    ShareLink(item: Sharing.asText(trip), subject: Text("\(trip.name) packing list"),
                              preview: SharePreview("\(trip.name) packing list")) {
                        Label("Share as a list", systemImage: "text.alignleft")
                    }
                    ShareLink(item: store.shareFile(trip), subject: Text("\(trip.name), from Trip Planner"),
                              message: Text("Here is my trip \(trip.name). Open the attached file with Trip Planner.")) {
                        Label("Send this trip to another phone", systemImage: "square.and.arrow.up")
                    }
                    Button("Uncheck everything", systemImage: "arrow.uturn.backward") { unchecking = true }
                    Button("Rename trip", systemImage: "pencil") { text = trip.name; renaming = true }
                    Button("Delete trip", systemImage: "trash", role: .destructive) { deleting = true }
                } label: {
                    Label("Trip options", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $editing) {
            TripForm(existing: trip) { _, answers in
                editing = false
                store.remake(trip.id, answers)
                announcer.say("The list has been remade")
            }
        }
        .alert("Add a category", isPresented: $askCategory) {
            TextField("Category name", text: $text)
            Button("Add") {
                guard let n = trimmedOrNil(text) else { return }
                let cat = store.addCategory(trip.id, n)
                router.go(.category(trip.id, cat.id))
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename trip", isPresented: $renaming) {
            TextField("Trip name", text: $text)
            Button("Save") {
                guard let n = trimmedOrNil(text) else { return }
                store.updateTrip(trip.id) { $0.name = n }
                announcer.say("Renamed to \(n)")
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Uncheck everything?", isPresented: $unchecking) {
            Button("Uncheck") {
                store.uncheckAll(trip.id)
                announcer.say("Everything is unchecked")
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every item in \(trip.name) will be unchecked. This is handy for packing again to come home.")
        }
        .alert("Delete \(trip.name)?", isPresented: $deleting) {
            Button("Delete", role: .destructive) {
                router.back()
                store.deleteTrip(trip.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The trip and its whole checklist will be deleted.")
        }
    }
}
