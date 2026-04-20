import SwiftUI
import CoreData
import Combine

struct ContentView: View {
    @Environment(\.managedObjectContext) private var context

    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "house")
                }

            ScheduleView(context: context)
                .tabItem {
                    Label("Schedule", systemImage: "calendar")
                }

            TasksView(context: context)
                .tabItem {
                    Label("Tasks", systemImage: "checkmark.circle")
                }

            CampusMapView()
                .tabItem {
                    Label("Map", systemImage: "map")
                }

            EventsView()
                .tabItem {
                    Label("Events", systemImage: "bell")
                }
        }
    }
}

struct DashboardView: View {
    @Environment(\.managedObjectContext) private var context
    @StateObject private var vm = DashboardViewModel()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Your next classes and open tasks appear here. Use the tabs to add items or open the map and events list.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                }

                Section("Upcoming Classes") {
                    if vm.upcomingClasses.isEmpty {
                        Text("No upcoming classes yet. Open Schedule and tap Add to create one.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        ForEach(vm.upcomingClasses, id: \.objectID) { item in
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
                    if vm.openTasks.isEmpty {
                        Text("No open tasks right now. Open Tasks and tap Add when you have something due.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        ForEach(vm.openTasks, id: \.objectID) { task in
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
            .onAppear {
                vm.refresh(using: context)
            }
            .refreshable {
                vm.refresh(using: context)
            }
        }
    }
}

final class ScheduleViewModel: ObservableObject {
    let context: NSManagedObjectContext

    @Published var title = ""
    @Published var start = Date()
    @Published var end = Date().addingTimeInterval(3600)
    @Published var location = ""
    @Published var saveError: String?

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

        do {
            try context.save()
            saveError = nil
            clear()
        } catch {
            saveError = "Could not save this class."
        }
    }

    func delete(_ offsets: IndexSet, from list: FetchedResults<ScheduleItem>) {
        for index in offsets {
            context.delete(list[index])
        }
        do {
            try context.save()
            saveError = nil
        } catch {
            saveError = "Could not delete."
        }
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
            .alert("Save problem", isPresented: Binding(
                get: { vm.saveError != nil },
                set: { if !$0 { vm.saveError = nil } }
            )) {
                Button("OK", role: .cancel) {
                    vm.saveError = nil
                }
            } message: {
                Text(vm.saveError ?? "")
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
                                if vm.saveError == nil {
                                    showAdd = false
                                }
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
    @Published var saveError: String?

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func add() {
        let task = TaskItem(context: context)
        task.id = UUID()
        task.title = title
        task.dueDate = dueDate
        task.isCompleted = false

        do {
            try context.save()
            saveError = nil
            clear()
        } catch {
            saveError = "Could not save this task."
        }
    }

    func toggle(_ task: TaskItem) {
        task.isCompleted.toggle()
        do {
            try context.save()
            saveError = nil
        } catch {
            saveError = "Could not update the task."
        }
    }

    func delete(_ offsets: IndexSet, from list: FetchedResults<TaskItem>) {
        for index in offsets {
            context.delete(list[index])
        }
        do {
            try context.save()
            saveError = nil
        } catch {
            saveError = "Could not delete."
        }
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
            .alert("Save problem", isPresented: Binding(
                get: { vm.saveError != nil },
                set: { if !$0 { vm.saveError = nil } }
            )) {
                Button("OK", role: .cancel) {
                    vm.saveError = nil
                }
            } message: {
                Text(vm.saveError ?? "")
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
                                if vm.saveError == nil {
                                    showAdd = false
                                }
                            }
                        }
                    }
                }
            }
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
                        .padding(.vertical, 24)
                } else if let message = vm.loadError {
                    VStack(spacing: 16) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text(message)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                        Text("Try again after checking your connection.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Retry") {
                            Task {
                                await vm.load()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(24)
                } else {
                    List {
                        if vm.events.isEmpty {
                            Section {
                                Text("No campus events to show right now.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 8)
                            }
                        } else {
                            Section("ASU area") {
                                ForEach(vm.events) { event in
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text(event.title)
                                            .font(.headline)

                                        HStack(alignment: .top, spacing: 10) {
                                            Image(systemName: "calendar")
                                                .foregroundStyle(.secondary)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(event.date, style: .date)
                                                Text(event.date, style: .time)
                                            }
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        }

                                        Label(event.location, systemImage: "building.columns")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 6)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Campus Events")
        }
        .task {
            await vm.load()
        }
    }
}
