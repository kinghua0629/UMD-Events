import CoreLocation
import Foundation

/// A place on the campus map. The list ships with the app in CampusBuildings.json, so it works offline.
struct CampusBuilding: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case academic, library, dining, housing, athletics, parking, other
    }

    /// The university's building number, like "432". Parks and stations have their own IDs.
    let id: String
    let name: String
    /// Abbreviation used in the Schedule of Classes, like "IRB". Empty when there is none.
    let code: String
    let kind: Kind
    let latitude: Double
    let longitude: Double
    /// Former and everyday names.
    let aliases: [String]

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    /// Nil for places that aren't buildings.
    var number: String? { id.allSatisfy(\.isNumber) ? id : nil }

    static let all: [CampusBuilding] = {
        guard let url = Bundle.main.url(forResource: "CampusBuildings", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([CampusBuilding].self, from: data)) ?? []
    }()

    /// The building of a class meeting, whose place looks like "IRB 0324".
    static func classroom(_ place: String) -> CampusBuilding? {
        guard let code = place.split(separator: " ").first else { return nil }
        return all.first { $0.code == code }
    }

    /// Finds the building an organizer wrote as free text, like "Grand Ballroom, Adele H. Stamp Student Union".
    /// The longest name wins, so "McKeldin Mall" isn't the library. Returns nil when unsure.
    static func matching(location: String) -> CampusBuilding? {
        let text = words(location)
        var best: (building: CampusBuilding, length: Int)?
        for building in all {
            for name in [building.name] + building.aliases {
                let name = words(name)
                if name.count > best?.length ?? 0, text.contains(name) { best = (building, name.count) }
            }
        }
        if let best { return best.building }
        // Codes can be ordinary words, so they need a room number: "XR Lab - AVW 4176".
        for match in location.matches(of: #/\b([A-Z]{3})[ -]?[A-Z]?\d{3,4}[A-Z]?\b/#) {
            if let building = all.first(where: { $0.code == match.1 }) { return building }
        }
        return nil
    }

    static func search(_ query: String) -> [CampusBuilding] {
        let terms = words(query).split(separator: " ")
        guard !terms.isEmpty else { return [] }
        let code = query.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return all.filter { building in
            let text = words(([building.name, building.code, building.id] + building.aliases).joined(separator: " "))
            // Each term starts a word, so "art" doesn't find "Martin".
            return terms.allSatisfy { text.contains(" " + $0) }
        }
        .sorted { ($0.code == code ? 0 : 1, $0.name) < ($1.code == code ? 0 : 1, $1.name) }
    }

    /// Lowercase words without accents or punctuation, padded with spaces so whole words can be compared.
    private static func words(_ text: String) -> String {
        let plain = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .replacing(#/['’.]/#, with: "")
        return " " + plain.split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " "
    }
}
