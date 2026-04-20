import SwiftUI
import MapKit
import CoreData
import CoreLocation
import Combine

struct ContentView: View {
    @Environment(\.managedObjectContext) private var context

    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "house") }

            ScheduleView(context: context)
                .tabItem { Label("Schedule", systemImage: "calendar") }

            TasksView(context: context)
                .tabItem { Label("Tasks", systemImage: "checkmark.circle") }

            CampusMapView()
                .tabItem { Label("Map", systemImage: "map") }

            EventsView()
                .tabItem { Label("Events", systemImage: "bell") }
        }
    }
}

struct DashboardView: View {
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \ScheduleItem.start, ascending: true)],
        predicate: NSPredicate(format: "start >= %@", Date() as NSDate)
    ) private var upcoming: FetchedResults<ScheduleItem>

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \TaskItem.dueDate, ascending: true)],
        predicate: NSPredicate(format: "isCompleted == NO")
    ) private var tasks: FetchedResults<TaskItem>

    var body: some View {
        let topThreeClasses = Array(upcoming.prefix(3))
        let dueSoonTasks = Array(tasks.prefix(5))

        NavigationStack {
            List {
                Section {
                    Text("Your next classes and open tasks appear here. Use the tabs to add items or open the map and events list.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                }

                Section("Upcoming Classes") {
                    if topThreeClasses.isEmpty {
                        Text("No upcoming classes yet. Open Schedule and tap Add to create one.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        ForEach(topThreeClasses.indices, id: \.self) { index in
                            let item = topThreeClasses[index]
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.title ?? "Untitled")
                                    .font(.headline)

                                if let start = item.start {
                                    HStack(spacing: 8) {
                                        Text(start, style: .date)
                                        Text(start, style: .time)
                                    }
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Tasks Due Soon") {
                    if dueSoonTasks.isEmpty {
                        Text("No open tasks right now. Open Tasks and tap Add when you have something due.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        ForEach(dueSoonTasks.indices, id: \.self) { index in
                            let task = dueSoonTasks[index]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(task.title ?? "Untitled")
                                    .font(.headline)

                                if let due = task.dueDate {
                                    Text(due, style: .date)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Quick Links") {
                    NavigationLink {
                        CampusMapView()
                    } label: {
                        Label("Campus Map", systemImage: "map")
                    }

                    NavigationLink {
                        EventsView()
                    } label: {
                        Label("Events", systemImage: "calendar")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Dashboard")
        }
    }
}

final class ScheduleViewModel: ObservableObject {
    let context: NSManagedObjectContext

    @Published var title = ""
    @Published var start = Date()
    @Published var end = Date().addingTimeInterval(3600)
    @Published var location = ""

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func add() {
        let item = ScheduleItem(context: context)
        item.id = UUID()
        item.title = title
        item.start = start
        item.end = end
        item.location = location

        try? context.save()
        clear()
    }

    func delete(_ offsets: IndexSet, from list: FetchedResults<ScheduleItem>) {
        offsets.map { list[$0] }.forEach(context.delete)
        try? context.save()
    }

    func clear() {
        title = ""
        start = Date()
        end = Date().addingTimeInterval(3600)
        location = ""
    }
}

struct ScheduleView: View {
    @StateObject private var vm: ScheduleViewModel

    @FetchRequest private var items: FetchedResults<ScheduleItem>

    @State private var showAdd = false

    init(context: NSManagedObjectContext) {
        let request = ScheduleItem.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \ScheduleItem.start, ascending: true)]
        _items = FetchRequest(fetchRequest: request, animation: .default)
        _vm = StateObject(wrappedValue: ScheduleViewModel(context: context))
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]

                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title ?? "Untitled")
                            .font(.headline)

                        if let start = item.start {
                            HStack(spacing: 8) {
                                Text(start, style: .date)
                                Text(start, style: .time)
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }

                        if let end = item.end {
                            HStack(spacing: 4) {
                                Text("Ends")
                                Text(end, style: .time)
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }

                        if let place = item.location?.trimmingCharacters(in: .whitespacesAndNewlines) {
                            if !place.isEmpty {
                                Label(place, systemImage: "mappin.and.ellipse")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete { offsets in
                    vm.delete(offsets, from: items)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Schedule")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add") {
                        showAdd = true
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    Form {
                        Section {
                            TextField("Title", text: $vm.title)
                        }

                        Section("When") {
                            DatePicker("Start", selection: $vm.start)
                            DatePicker("End", selection: $vm.end)
                        }

                        Section("Where") {
                            TextField("Location", text: $vm.location)
                        }
                    }
                    .navigationTitle("New Class")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") {
                                showAdd = false
                            }
                        }

                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                vm.add()
                                showAdd = false
                            }
                        }
                    }
                }
            }
        }
    }
}

final class TasksViewModel: ObservableObject {
    let context: NSManagedObjectContext

    @Published var title = ""
    @Published var dueDate: Date? = nil

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func add() {
        let task = TaskItem(context: context)
        task.id = UUID()
        task.title = title
        task.dueDate = dueDate
        task.isCompleted = false

        try? context.save()
        clear()
    }

    func toggle(_ task: TaskItem) {
        task.isCompleted.toggle()
        try? context.save()
    }

    func delete(_ offsets: IndexSet, from list: FetchedResults<TaskItem>) {
        offsets.map { list[$0] }.forEach(context.delete)
        try? context.save()
    }

    func clear() {
        title = ""
        dueDate = nil
    }
}

struct TasksView: View {
    @StateObject private var vm: TasksViewModel

    @FetchRequest private var items: FetchedResults<TaskItem>

    @State private var showAdd = false

    init(context: NSManagedObjectContext) {
        let request = TaskItem.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TaskItem.dueDate, ascending: true)]
        _items = FetchRequest(fetchRequest: request, animation: .default)
        _vm = StateObject(wrappedValue: TasksViewModel(context: context))
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(items.indices, id: \.self) { index in
                    let task = items[index]

                    HStack(alignment: .top, spacing: 14) {
                        Button {
                            vm.toggle(task)
                        } label: {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .symbolRenderingMode(.hierarchical)
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(task.title ?? "Untitled")
                                .font(.headline)
                                .strikethrough(task.isCompleted)
                                .foregroundStyle(task.isCompleted ? .secondary : .primary)

                            if let due = task.dueDate {
                                HStack(spacing: 4) {
                                    Text("Due")
                                    Text(due, style: .date)
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            } else {
                                Text("No due date")
                                    .font(.subheadline)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .padding(.vertical, 4)
                }
                .onDelete { offsets in
                    vm.delete(offsets, from: items)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Tasks")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add") {
                        showAdd = true
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    Form {
                        Section {
                            TextField("Title", text: $vm.title)
                        }

                        Section("Due date") {
                            DatePicker(
                                "Due",
                                selection: Binding(
                                    get: { vm.dueDate ?? Date() },
                                    set: { vm.dueDate = $0 }
                                ),
                                displayedComponents: .date
                            )
                        }
                    }
                    .navigationTitle("New Task")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") {
                                showAdd = false
                            }
                        }

                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                vm.add()
                                showAdd = false
                            }
                        }
                    }
                }
            }
        }
    }
}

struct CampusLocation: Identifiable, Codable, Hashable {
    let id: UUID
    let name: String
    let latitude: Double
    let longitude: Double
}

final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var userLocation: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
    }

    func request() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        Task { @MainActor in
            self.userLocation = latest
        }
    }
}

final class CampusMapViewModel: ObservableObject {
    @Published var position: MapCameraPosition = .userLocation(fallback: .automatic)
    private let locationService = LocationService()

    func onAppear() {
        locationService.request()
    }

    func recenter() {
        position = .userLocation(fallback: .automatic)
    }
}

struct CampusMapView: View {
    @StateObject private var vm = CampusMapViewModel()

    var body: some View {
        NavigationStack {
            Map(position: $vm.position) {
                UserAnnotation()
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Campus Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Recenter") {
                        vm.recenter()
                    }
                }
            }
        }
        .onAppear {
            vm.onAppear()
        }
    }
}

struct CampusEvent: Identifiable, Codable, Hashable {
    let id: UUID
    let title: String
    let date: Date
    let location: String
}

struct EventsAPIService {
    func fetch() async throws -> [CampusEvent] {
        let url = URL(string: "https://raw.githubusercontent.com/semihgtrk/mockjson/main/campus_events.json")!
        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([CampusEvent].self, from: data)
    }
}

final class EventsViewModel: ObservableObject {
    @Published var events: [CampusEvent] = []
    @Published var loading = false
    @Published var loadError: String?

    private let api = EventsAPIService()

    @MainActor
    func load() async {
        loading = true
        loadError = nil

        defer {
            loading = false
        }

        do {
            events = try await api.fetch()
        } catch {
            loadError = "Failed to load"
        }
    }
}

struct EventsView: View {
    @StateObject private var vm = EventsViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if vm.loading {
                    ProgressView("Loading events…")
                        .padding()
                } else if let message = vm.loadError {
                    VStack(spacing: 12) {
                        Text(message)
                            .font(.headline)
                        Text("Check your connection and try again.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else {
                    List {
                        if vm.events.isEmpty {
                            Section {
                                Text("No events to show right now.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 8)
                            }
                        } else {
                            Section {
                                ForEach(vm.events) { event in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(event.title)
                                            .font(.headline)

                                        HStack(spacing: 8) {
                                            Image(systemName: "calendar")
                                                .foregroundStyle(.secondary)
                                            Text(event.date, style: .date)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }

                                        Label(event.location, systemImage: "mappin.and.ellipse")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Events")
        }
        .task {
            await vm.load()
        }
    }
}
