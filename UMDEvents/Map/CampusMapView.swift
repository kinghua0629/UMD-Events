import MapKit
import SwiftUI

/// Opens the campus map, on one building when there is one.
struct CampusMapRoute: Hashable {
    var buildingID: String?
}

struct CampusMapView: View {
    private enum Filter: Hashable {
        case all, classes
        case kind(CampusBuilding.Kind)
    }

    private static let campus = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 38.9880, longitude: -76.9422),
        latitudinalMeters: 1400, longitudinalMeters: 1300)

    @Environment(AppSettings.self) private var settings
    @State private var camera: MapCameraPosition
    @State private var selection: String?
    @State private var filter: Filter = .kind(.academic)
    @State private var searchText = ""
    @State private var isSearching = false

    init(route: CampusMapRoute) {
        let building = CampusBuilding.all.first { $0.id == route.buildingID }
        _selection = State(initialValue: building?.id)
        _camera = State(initialValue: .region(building.map(Self.region) ?? Self.campus))
    }

    private static func region(_ building: CampusBuilding) -> MKCoordinateRegion {
        MKCoordinateRegion(center: building.coordinate, latitudinalMeters: 500, longitudinalMeters: 500)
    }

    private var selected: CampusBuilding? { CampusBuilding.all.first { $0.id == selection } }

    /// Saved classes by building number.
    private var classes: [String: [ClassSection]] {
        var result: [String: [ClassSection]] = [:]
        for section in settings.classes {
            for id in Set(section.meetings.compactMap { CampusBuilding.classroom($0.place)?.id }) {
                result[id, default: []].append(section)
            }
        }
        return result
    }

    private var visible: [CampusBuilding] {
        let classes = classes
        return CampusBuilding.all.filter { building in
            if building.id == selection { return true }
            return switch filter {
            case .all: true
            case .classes: classes[building.id] != nil
            case .kind(let kind): building.kind == kind
            }
        }
    }

    var body: some View {
        Map(position: $camera, selection: $selection) {
            ForEach(visible) { building in
                marker(building).tint(building.kind.color).tag(building.id)
            }
        }
        // Our own markers already name the buildings.
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .safeAreaInset(edge: .bottom) {
            if let selected, searchText.isEmpty {
                BuildingCard(building: selected, classes: classes[selected.id] ?? [])
            }
        }
        .overlay {
            if !searchText.isEmpty { results }
        }
        .navigationTitle("Campus Map")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, isPresented: $isSearching,
                    placement: .navigationBarDrawer(displayMode: .always), prompt: "Building name or code")
        .autocorrectionDisabled()
        .onChange(of: filter) { _, _ in
            // The chosen buildings may be outside a zoomed-in map.
            selection = nil
            withAnimation { camera = .region(Self.campus) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Show", selection: $filter) {
                        if !classes.isEmpty {
                            Label("My Classes", systemImage: "backpack").tag(Filter.classes)
                        }
                        ForEach(CampusBuilding.Kind.allCases, id: \.self) { kind in
                            Label { Text(kind.title) } icon: { Image(systemName: kind.symbol) }.tag(Filter.kind(kind))
                        }
                        Label("All Buildings", systemImage: "building.2").tag(Filter.all)
                    }
                } label: {
                    Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
                }
            }
        }
    }

    /// Shows the code from the class schedule when there is one: names only fit once you zoom in.
    @MapContentBuilder private func marker(_ building: CampusBuilding) -> some MapContent {
        if building.code.isEmpty {
            Marker(building.name, systemImage: building.kind.symbol, coordinate: building.coordinate)
        } else {
            Marker(building.name, monogram: Text(verbatim: building.code), coordinate: building.coordinate)
        }
    }

    @ViewBuilder private var results: some View {
        let found = CampusBuilding.search(searchText)
        List(found) { building in
            Button { show(building) } label: {
                Label {
                    VStack(alignment: .leading) {
                        Text(building.name)
                        if !building.code.isEmpty {
                            Text(building.code).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: building.kind.symbol).foregroundStyle(building.kind.color)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
        .background(Color(.systemBackground))
        .overlay {
            if found.isEmpty {
                ContentUnavailableView("No Results", systemImage: "magnifyingglass",
                                       description: Text("Try another name or a code like IRB."))
            }
        }
    }

    private func show(_ building: CampusBuilding) {
        searchText = ""
        isSearching = false
        selection = building.id
        withAnimation { camera = .region(Self.region(building)) }
    }
}

private struct BuildingCard: View {
    let building: CampusBuilding
    let classes: [ClassSection]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(building.name).font(.headline)
                HStack(spacing: 6) {
                    Label { Text(building.kind.title) } icon: { Image(systemName: building.kind.symbol) }
                        .foregroundStyle(building.kind.color)
                    if !building.code.isEmpty { Text(verbatim: "· \(building.code)") }
                    if let number = building.number { Text("· Building \(number)") }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            ForEach(classes) { section in
                ForEach(section.meetings.filter { CampusBuilding.classroom($0.place) == building }, id: \.self) { meeting in
                    Text(verbatim: "\(section.course) · \(meeting.days) \(meeting.time) · \(meeting.place)")
                        .font(.subheadline)
                }
            }
            Button(action: openDirections) {
                Label("Walking Directions", systemImage: "figure.walk").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    /// Apple Maps asks for the location itself, so this app never needs it.
    private func openDirections() {
        let item = MKMapItem(location: CLLocation(latitude: building.latitude, longitude: building.longitude), address: nil)
        item.name = building.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

extension CampusBuilding.Kind {
    var title: LocalizedStringResource {
        switch self {
        case .academic: "Academic"
        case .library: "Libraries"
        case .dining: "Dining Halls"
        case .housing: "Housing"
        case .athletics: "Sports Venues"
        case .parking: "Parking Garages"
        case .other: "Other Places"
        }
    }

    var symbol: String {
        switch self {
        case .academic: "graduationcap.fill"
        case .library: "books.vertical.fill"
        case .dining: "fork.knife"
        case .housing: "bed.double.fill"
        case .athletics: "sportscourt.fill"
        case .parking: "parkingsign"
        case .other: "building.2.fill"
        }
    }

    var color: Color {
        switch self {
        case .academic: .red
        case .library: .brown
        case .dining: .orange
        case .housing: .indigo
        case .athletics: .green
        case .parking: .blue
        case .other: .gray
        }
    }
}
