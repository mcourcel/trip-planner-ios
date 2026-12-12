import SwiftUI
import UIKit

// MARK: messages

/// Short messages: VoiceOver speaks them, and a banner shows them at the bottom of the screen.
@MainActor
@Observable
final class Announcer {
    var message: String?
    @ObservationIgnored private var hide: Task<Void, Never>?

    /// Shows a banner and speaks it.
    func say(_ text: String) {
        message = text
        speak(text)
        hide?.cancel()
        hide = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self.message = nil }
        }
    }

    /// Speaks with VoiceOver only, for small things the screen already shows.
    func speak(_ text: String) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        Task { @MainActor in
            // a moment's wait, so VoiceOver isn't still reading the button that was pressed
            try? await Task.sleep(for: .milliseconds(150))
            var s = AttributedString(text)
            s.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(s).post()
        }
    }
}

struct Banner: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.82)))
            .padding(.horizontal, 24).padding(.bottom, 16)
            .accessibilityHidden(true)   // VoiceOver already spoke it
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: small pieces

struct ProgressBar: View {
    let done: Int
    let total: Int
    var body: some View {
        let fraction = total == 0 ? 0 : Double(done) / Double(total)
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.track)
                Capsule().fill(done == total && total > 0 ? Palette.tertiary : Palette.primary)
                    .frame(width: max(0, g.size.width * fraction))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)   // the text beside it says the same thing
        .animation(.easeOut(duration: 0.25), value: fraction)
    }
}

/// A round badge with a category's first letter; decoration only, so VoiceOver skips it.
struct CategoryBadge: View {
    let name: String
    var size: CGFloat = 44
    var body: some View {
        let (bg, fg) = Palette.badge(name)
        Text(String(name.prefix(1)).uppercased())
            .font(.headline)
            .foregroundStyle(fg)
            .frame(width: size, height: size)
            .background(Circle().fill(bg))
            .accessibilityHidden(true)
    }
}

struct QtyStepper: View {
    let qty: String
    let onStep: (Int) -> Void
    var body: some View {
        HStack(spacing: 4) {
            Button { onStep(-1) } label: {
                Image(systemName: "minus").frame(width: 34, height: 34)
            }
            .buttonStyle(.bordered).buttonBorderShape(.circle)
            Text(qtyNumber(qty))
                .font(.headline.monospacedDigit())
                .frame(minWidth: 30)
            Button { onStep(1) } label: {
                Image(systemName: "plus").frame(width: 34, height: 34)
            }
            .buttonStyle(.bordered).buttonBorderShape(.circle)
        }
    }
}

/// Swipe up or down with VoiceOver to change an amount, on rows that have one.
private struct Adjustable: ViewModifier {
    let enabled: Bool
    let onStep: (Int) -> Void
    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onStep(1)
                case .decrement: onStep(-1)
                @unknown default: break
                }
            }
        } else {
            content
        }
    }
}

extension View {
    func adjustable(_ enabled: Bool, _ onStep: @escaping (Int) -> Void) -> some View {
        modifier(Adjustable(enabled: enabled, onStep: onStep))
    }
}

// MARK: an item

/// One item: tap it to check it.  Items with an amount show a minus and plus beside it.
/// VoiceOver reads it as one element, "Underwear, 8, not checked": double tap checks it, swipe up
/// or down changes the amount, and the actions rotor has Edit and Delete.
struct ItemRow: View {
    let item: Item
    var place: String? = nil
    let onToggle: () -> Void
    let onStep: (Int) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var hasQty: Bool { !isBlank(item.qty) }

    private var label: String {
        var s = item.name
        if let place { s += ", in \(place)" }
        if !isBlank(item.note) { s += ". \(item.note!)" }
        return s
    }

    private var value: String {
        let state = item.done ? "checked" : "not checked"
        return hasQty ? "\(item.qty!), \(state)" : state
    }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(item.done ? Palette.tertiary : Palette.muted)
                        .contentTransition(.symbolEffect(.replace))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.body)
                            .strikethrough(item.done)
                            .foregroundStyle(item.done ? Palette.muted : Color.primary)
                        if hasQty && Int(item.qty!) == nil {
                            Text(item.qty!).font(.subheadline).foregroundStyle(Palette.muted)
                        }
                        if let place {
                            Text(place).font(.footnote).foregroundStyle(Palette.muted)
                        }
                        if !isBlank(item.note) {
                            Text(item.note!).font(.footnote).foregroundStyle(Palette.muted)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            if hasQty { QtyStepper(qty: item.qty!, onStep: onStep) }

            Button(action: onEdit) {
                Image(systemName: "pencil").foregroundStyle(Palette.muted).frame(width: 30, height: 34)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .listRowBackground(item.done ? Palette.cardDone : Palette.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) { onToggle() }
        .adjustable(hasQty, onStep)
        .accessibilityAction(named: "Edit") { onEdit() }
        .accessibilityAction(named: "Delete") { onDelete() }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive, action: onDelete) { Label("Delete", systemImage: "trash") }
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
        }
    }
}

/// Edit an item: name, amount and note, plus moving, deleting and making it a standard item.
struct ItemEditor: View {
    let item: Item
    let onSave: (String, String?, String?) -> Void
    let onDelete: () -> Void
    let onMove: ((Int) -> Void)?
    let onMakeStandard: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var qty = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("How many (optional)", text: $qty)
                    TextField("Note (optional)", text: $note, axis: .vertical)
                }
                Section {
                    if let onMove {
                        Button("Move up") { onMove(-1) }
                        Button("Move down") { onMove(1) }
                    }
                    Button("Bring this on every trip") { dismiss(); onMakeStandard() }
                }
                Section {
                    Button("Delete item", role: .destructive) { dismiss(); onDelete() }
                }
            }
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        dismiss()
                        onSave(name.trimmingCharacters(in: .whitespacesAndNewlines), trimmedOrNil(qty), trimmedOrNil(note))
                    }
                    .disabled(isBlank(name))
                }
            }
            .onAppear {
                name = item.name
                qty = item.qty ?? ""
                note = item.note ?? ""
            }
        }
    }
}

/// The "Add an item" section at the bottom of a list.
struct AddItemSection: View {
    let onAdd: (String, String?) -> Void
    @State private var name = ""
    @State private var qty = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        Section {
            TextField("Item name", text: $name)
                .focused($nameFocused)
                .submitLabel(.next)
            HStack {
                TextField("How many (optional)", text: $qty)
                    .submitLabel(.done)
                    .onSubmit(add)
                Button("Add", action: add)
                    .buttonStyle(.borderedProminent)
                    .disabled(isBlank(name))
            }
        } header: {
            Text("Add an item").accessibilityAddTraits(.isHeader)
        }
    }

    private func add() {
        guard !isBlank(name) else { return }
        onAdd(name.trimmingCharacters(in: .whitespacesAndNewlines), trimmedOrNil(qty))
        name = ""
        qty = ""
        nameFocused = true
    }
}
