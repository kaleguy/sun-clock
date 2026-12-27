import Foundation
import Observation

/// A single forecast period from the National Weather Service.
struct ForecastPeriod: Identifiable, Decodable {
    var number: Int
    var name: String
    var temperature: Int
    var temperatureUnit: String
    var windSpeed: String
    var windDirection: String
    var shortForecast: String

    var id: Int { number }

    var summary: String {
        "\(temperature)°\(temperatureUnit) — \(shortForecast). Wind \(windSpeed) \(windDirection)"
    }
}

/// Fetches the NOAA/NWS forecast for a location. US locations only — the API
/// returns 404 elsewhere, which is treated as "no weather available".
@Observable
final class WeatherService {
    private(set) var symbolName: String?
    private(set) var periods: [ForecastPeriod] = []

    private var task: Task<Void, Never>?

    /// A neutral client name: the API asks for contact details, but we send
    /// nothing identifying about the user.
    private static let userAgent = "SunMoonDay/2.0 (iOS app)"

    func clear() {
        task?.cancel()
        task = nil
        symbolName = nil
        periods = []
    }

    func load(for city: City) {
        task?.cancel()
        symbolName = nil
        periods = []

        task = Task { [weak self] in
            guard let self else { return }
            do {
                let forecast = try await Self.fetchForecast(
                    latitude: city.latitude,
                    longitude: city.longitude
                )
                guard !Task.isCancelled, let today = forecast.first else { return }
                await MainActor.run {
                    self.periods = Array(forecast.prefix(6))
                    self.symbolName = Self.symbol(for: today.shortForecast)
                }
            } catch {
                // Non-US location or a network problem: leave the dial clean.
            }
        }
    }

    // MARK: - Networking

    private struct PointsResponse: Decodable {
        struct Properties: Decodable { var forecast: String? }
        var properties: Properties
    }

    private struct ForecastResponse: Decodable {
        struct Properties: Decodable { var periods: [ForecastPeriod] }
        var properties: Properties
    }

    private static func fetchForecast(latitude: Double, longitude: Double) async throws -> [ForecastPeriod] {
        let pointsURL = URL(string: String(
            format: "https://api.weather.gov/points/%.4f,%.4f", latitude, longitude
        ))!

        let points: PointsResponse = try await get(pointsURL)
        guard let forecastURLString = points.properties.forecast,
              let forecastURL = URL(string: forecastURLString) else {
            return []
        }

        let forecast: ForecastResponse = try await get(forecastURL)
        return forecast.properties.periods
    }

    private static func get<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: - Icon mapping

    /// Maps the NWS short forecast text onto an SF Symbol.
    static func symbol(for shortForecast: String) -> String {
        let text = shortForecast.lowercased()

        if text.contains("thunder") || text.contains("storm") { return "cloud.bolt.rain" }
        if text.contains("rain") || text.contains("shower") || text.contains("drizzle") { return "cloud.rain" }
        if text.contains("snow") || text.contains("blizzard") || text.contains("flurr") { return "cloud.snow" }
        if text.contains("fog") || text.contains("mist") || text.contains("haze") { return "cloud.fog" }
        if text.contains("partly") || text.contains("mostly sunny") { return "cloud.sun" }
        if text.contains("cloud") || text.contains("overcast") { return "cloud" }
        if text.contains("sunny") || text.contains("clear") { return "sun.max" }
        return "cloud"
    }
}
