import SipCore
import SwiftUI

/// 35 Search: drink names and notes, scoped to Today, Week or All, with a summary card.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var scope: Scope = .week
    @State private var editing: DrinkEntry?

    enum Scope: String, CaseIterable { case today = "Today", week = "Week", all = "All" }

    var body: some View {
        NavigationStack {
            let results = filtered
            List {
                if !query.isEmpty, !results.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: SipSpace.xs) {
                            Text("\(query.uppercased()), \(scopeTitle)").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            Text("\(results.count) drink\(results.count == 1 ? "" : "s")").font(SipFont.title).foregroundStyle(SipColor.textPrimary)
                            Text("\(model.fmt(results.reduce(0) { $0 + $1.volumeML })) in all")
                                .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                        }
                    }
                }
                Section(query.isEmpty ? "Recent" : "Results") {
                    if results.isEmpty {
                        Text(query.isEmpty ? "Nothing logged yet." : "No drinks match \"\(query)\".")
                            .foregroundStyle(SipColor.textSecondary)
                    }
                    ForEach(results.prefix(100)) { e in
                        Button { editing = e } label: { EntryRow(entry: e, showDate: true) }.buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Drinks and notes")
            .searchScopes($scope) {
                ForEach(Scope.allCases, id: \.self) { Text($0.rawValue) }
            }
            .sheet(item: $editing) { EditEntrySheet(entry: $0) }
        }
        .accessibilityIdentifier("screen.35")
    }

    private var scopeTitle: String {
        switch scope {
        case .today: "TODAY"
        case .week: "THIS WEEK"
        case .all: "ALL TIME"
        }
    }

    private var filtered: [DrinkEntry] {
        let today = model.todayKey
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return model.entries.reversed().filter { e in
            let inScope: Bool = switch scope {
            case .today: e.dayKey == today
            case .week: DayBucketing.days(from: e.dayKey, to: today) < 7
            case .all: true
            }
            guard inScope else { return false }
            guard !q.isEmpty else { return true }
            return e.kind.displayName.lowercased().contains(q) || (e.note?.lowercased().contains(q) ?? false)
        }
    }
}
