import SwiftUI
import UniformTypeIdentifiers

@main
struct TripPlannerApp: App {
    @State private var store = Store()
    @State private var announcer = Announcer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(announcer)
                .tint(Palette.primary)
        }
    }
}

enum Route: Hashable {
    case trip(String)
    case category(String, String)
    case left(String)
    case standard
    case help
}

@MainActor
@Observable
final class Router {
    var path: [Route] = []
    func go(_ r: Route) { path.append(r) }
    func back() { if !path.isEmpty { path.removeLast() } }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(Announcer.self) private var announcer
    @State private var router = Router()
    @State private var newTrip = false
    @State private var choosingFile = false
    @State private var importing: Trip?

    var body: some View {
        NavigationStack(path: $router.path) {
            HomeView(onNew: { newTrip = true }, onImport: { choosingFile = true })
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .trip(let id): TripView(tripId: id)
                    case .category(let t, let c): CategoryView(tripId: t, catId: c)
                    case .left(let id): LeftView(tripId: id)
                    case .standard: StandardView()
                    case .help: HelpView()
                    }
                }
        }
        .environment(router)
        .overlay(alignment: .bottom) {
            if let m = announcer.message { Banner(text: m) }
        }
        .animation(.spring(duration: 0.3), value: announcer.message)
        .sheet(isPresented: $newTrip) {
            TripForm(existing: nil) { name, answers in
                newTrip = false
                let trip = store.newTrip(name: name, answers: answers)
                router.path = [.trip(trip.id)]
                announcer.say("Your checklist is ready, with \(plural(trip.totalCount, "item"))")
            }
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json, .plainText, .data]) { result in
            if case .success(let url) = result { open(url) }
        }
        .onOpenURL { open($0) }
        .alert(importing.map { "Add the trip \($0.name)?" } ?? "",
               isPresented: Binding(get: { importing != nil }, set: { if !$0 { importing = nil } }),
               presenting: importing) { t in
            Button("Add trip") {
                importing = nil
                store.importTrip(t)
                router.path = [.trip(t.id)]
                announcer.say("\(t.name) added")
            }
            Button("Cancel", role: .cancel) { importing = nil }
        } message: { t in
            Text("\(plural(t.totalCount, "item")), for \(Suggestions.summary(t.answers)) The checks start cleared, so you can pack on your own.")
        }
    }

    private func open(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let data = try? Data(contentsOf: url), let t = Sharing.parseShared(data) {
            importing = t
        } else {
            announcer.say("That file isn't a Trip Planner trip")
        }
    }
}

// MARK: shared actions

/// Check or uncheck, saying so when a category or the whole trip is done.
@MainActor
func toggleItem(_ store: Store, _ announcer: Announcer, _ tripId: String, _ catId: String, _ item: Item) {
    store.updateItem(tripId, catId, item.id) { $0.done.toggle() }
    if item.done { announcer.speak("not checked"); return }
    guard let trip = store.trip(tripId), let c = trip.categories.first(where: { $0.id == catId }) else { return }
    if trip.doneCount == trip.totalCount {
        announcer.say("Everything is checked. Have a great trip to \(trip.name)!")
    } else if c.items.allSatisfy(\.done) {
        announcer.say("Everything in \(c.name) is checked")
    } else {
        announcer.speak("checked")
    }
}

/// Step an item's amount, telling the user when it can't go further.
@MainActor
func stepItem(_ store: Store, _ announcer: Announcer, _ tripId: String, _ catId: String, _ item: Item, _ step: Int) {
    let (new, msg) = stepQty(item.qty, step)
    if let new { store.updateItem(tripId, catId, item.id) { $0.qty = new } } else { announcer.say(msg) }
}

@MainActor
func makeStandard(_ store: Store, _ announcer: Announcer, _ item: Item) {
    announcer.say(store.addStandard(name: item.name, qty: item.qty, note: item.note)
                  ? "\(item.name) will be added to every new trip"
                  : "\(item.name) is already one of your standard items")
}
