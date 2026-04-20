import Foundation
import SwiftUI
import Combine

struct CampusEvent: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let date: Date
    let location: String
    let latitude: Double?
    let longitude: Double?
}

struct EventsAPIService {
    private static let remoteURLStrings = [
        "https://raw.githubusercontent.com/anagantikrutika/SmartCampusNavigator/main/SmartCampusNavigator/campus_events.json",
        "https://raw.githubusercontent.com/anagantikrutika/SmartCampusNavigator/master/SmartCampusNavigator/campus_events.json"
    ]

    func fetch() async throws -> [CampusEvent] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        for urlString in Self.remoteURLStrings {
            guard let url = URL(string: urlString) else {
                continue
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                if let http = response as? HTTPURLResponse,
                   (200..<300).contains(http.statusCode) {
                    let events = try decoder.decode([CampusEvent].self, from: data)
                    return events
                }
            } catch {
                continue
            }
        }

        guard let localURL = Bundle.main.url(forResource: "campus_events", withExtension: "json") else {
            throw URLError(.fileDoesNotExist)
        }
        let data = try Data(contentsOf: localURL)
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
        } catch let urlError as URLError {
            events = []
            loadError = urlError.localizedDescription
        } catch {
            events = []
            loadError = "Could not load or decode campus events."
        }
    }
}
