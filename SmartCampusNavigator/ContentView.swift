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

        return NavigationStack {
            List {
                Section("Upcoming Classes") {
                    ForEach(topThreeClasses.indices, id: \.self) { index in
                        let item = topThreeClasses[index]

                        VStack(alignment: .leading) {
                            Text(item.title ?? "")

                            if let start = item.start {
                                Text(start, style: .time)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Tasks Due Soon") {
                    ForEach(dueSoonTasks.indices, id: \.self) { index in
                        let task = dueSoonTasks[index]
                        Text(task.title ?? "")
                    }
                }

                Section("Quick Links") {
                    NavigationLink("Open Map") {
                        CampusMapView()
                    }

                    NavigationLink("View Events") {
                        EventsView()
                    }
                }
            }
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

                    VStack(alignment: .leading) {
                        Text(item.title ?? "")

                        if let start = item.start {
                            Text(start, style: .date)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    vm.delete(offsets, from: items)
                }
            }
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
                        TextField("Title", text: $vm.title)
                        DatePicker("Start", selection: $vm.start)
                        DatePicker("End", selection: $vm.end)
                        TextField("Location", text: $vm.location)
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

                    HStack {
                        Button {
                            vm.toggle(task)
                        } label: {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                        }

                        VStack(alignment: .leading) {
                            Text(task.title ?? "")

                            if let due = task.dueDate {
                                Text(due, style: .date)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    vm.delete(offsets, from: items)
                }
            }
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
                        TextField("Title", text: $vm.title)
                        DatePicker(
                            "Due",
                            selection: Binding(
                                get: { vm.dueDate ?? Date() },
                                set: { vm.dueDate = $0 }
                            ),
                            displayedComponents: .date
                        )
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
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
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
    /// User-visible load failure (renamed so `catch` never shadows this property).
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
                    ProgressView()
                } else if let message = vm.loadError {
                    Text(message)
                } else {
                    List(vm.events) { event in
                        VStack(alignment: .leading) {
                            Text(event.title)
                                .font(.headline)

                            Text(event.date, style: .date)
                                .foregroundStyle(.secondary)

                            Text(event.location)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Events")
        }
        .task {
            await vm.load()
        }
    }
}
