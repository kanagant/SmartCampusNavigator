import SwiftUI
import MapKit
import CoreLocation
import Combine

struct EventMapPin: Identifiable {
    let id: String
    let title: String
    let coordinate: CLLocationCoordinate2D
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

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.userLocation = nil
        }
    }
}

final class CampusMapViewModel: ObservableObject {
    @Published var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @Published private(set) var lastUserCoordinate: CLLocationCoordinate2D?
    @Published private(set) var eventPins: [EventMapPin] = []

    private let locationService = LocationService()
    private let eventsAPI = EventsAPIService()
    private var cancellables = Set<AnyCancellable>()
    private var latitudeDelta = 0.12
    private var longitudeDelta = 0.12
    private var didApplyInitialRegion = false

    init() {
        locationService.$userLocation
            .receive(on: DispatchQueue.main)
            .sink { [weak self] location in
                guard let self else {
                    return
                }
                guard let coordinate = location?.coordinate else {
                    return
                }
                self.lastUserCoordinate = coordinate
                if !self.didApplyInitialRegion {
                    self.didApplyInitialRegion = true
                    self.applyRegion(center: coordinate)
                }
            }
            .store(in: &cancellables)
    }

    func onAppear() {
        locationService.request()
    }

    @MainActor
    func loadCampusEventPins() async {
        do {
            let events = try await eventsAPI.fetch()
            eventPins = events.compactMap { event in
                guard let la = event.latitude, let lo = event.longitude else {
                    return nil
                }
                let coordinate = CLLocationCoordinate2D(latitude: la, longitude: lo)
                return EventMapPin(id: event.id, title: event.title, coordinate: coordinate)
            }
        } catch {
            eventPins = []
        }
    }

    func recenter() {
        if let center = lastUserCoordinate {
            applyRegion(center: center)
        } else {
            didApplyInitialRegion = false
            position = .userLocation(fallback: .automatic)
            locationService.request()
        }
    }

    func zoomIn() {
        latitudeDelta = max(0.0025, latitudeDelta * 0.62)
        longitudeDelta = max(0.0025, longitudeDelta * 0.62)
        if let center = lastUserCoordinate {
            applyRegion(center: center)
        }
    }

    func zoomOut() {
        latitudeDelta = min(0.45, latitudeDelta * 1.48)
        longitudeDelta = min(0.55, longitudeDelta * 1.48)
        if let center = lastUserCoordinate {
            applyRegion(center: center)
        }
    }

    private func applyRegion(center: CLLocationCoordinate2D) {
        let span = MKCoordinateSpan(
            latitudeDelta: latitudeDelta,
            longitudeDelta: longitudeDelta
        )
        let region = MKCoordinateRegion(center: center, span: span)
        position = .region(region)
    }
}

struct CampusMapView: View {
    @StateObject private var vm = CampusMapViewModel()

    var body: some View {
        NavigationStack {
            Map(position: $vm.position) {
                UserAnnotation()
                ForEach(vm.eventPins) { pin in
                    Annotation(pin.title, coordinate: pin.coordinate) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.orange)
                            .accessibilityLabel(pin.title)
                    }
                }
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Campus Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Zoom +") {
                        vm.zoomIn()
                    }

                    Button("Zoom -") {
                        vm.zoomOut()
                    }

                    Button("Recenter") {
                        vm.recenter()
                    }
                }
            }
        }
        .onAppear {
            vm.onAppear()
        }
        .task {
            await vm.loadCampusEventPins()
        }
    }
}
