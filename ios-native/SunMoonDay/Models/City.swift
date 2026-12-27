import Foundation

struct City: Identifiable, Hashable {
    var name: String
    var latitude: Double
    var longitude: Double

    var id: String { name }

    var isSouthernHemisphere: Bool { latitude < 0 }
}

extension City {
    /// The cities offered in the picker, in the same order as the web version.
    static let all: [City] = [
        City(name: "New York", latitude: 40.7128, longitude: -74.006),
        City(name: "London", latitude: 51.5074, longitude: -0.1278),
        City(name: "Tokyo", latitude: 35.6762, longitude: 139.6503),
        City(name: "Paris", latitude: 48.8566, longitude: 2.3522),
        City(name: "Sydney", latitude: -33.8688, longitude: 151.2093),
        City(name: "Dubai", latitude: 25.2048, longitude: 55.2708),
        City(name: "Singapore", latitude: 1.3521, longitude: 103.8198),
        City(name: "Hong Kong", latitude: 22.3193, longitude: 114.1694),
        City(name: "Los Angeles", latitude: 34.0522, longitude: -118.2437),
        City(name: "Shanghai", latitude: 31.2304, longitude: 121.4737),
        City(name: "Mumbai", latitude: 19.076, longitude: 72.8777),
        City(name: "São Paulo", latitude: -23.5505, longitude: -46.6333),
        City(name: "Mexico City", latitude: 19.4326, longitude: -99.1332),
        City(name: "Cairo", latitude: 30.0444, longitude: 31.2357),
        City(name: "Moscow", latitude: 55.7558, longitude: 37.6173),
        City(name: "Istanbul", latitude: 41.0082, longitude: 28.9784),
        City(name: "Buenos Aires", latitude: -34.6037, longitude: -58.3816),
        City(name: "Seoul", latitude: 37.5665, longitude: 126.978),
        City(name: "Lagos", latitude: 6.5244, longitude: 3.3792),
        City(name: "Jakarta", latitude: -6.2088, longitude: 106.8456),
        City(name: "Berlin", latitude: 52.52, longitude: 13.405),
        City(name: "Madrid", latitude: 40.4168, longitude: -3.7038),
        City(name: "Rome", latitude: 41.9028, longitude: 12.4964),
        City(name: "Bangkok", latitude: 13.7563, longitude: 100.5018),
        City(name: "Toronto", latitude: 43.6532, longitude: -79.3832),
        City(name: "Chicago", latitude: 41.8781, longitude: -87.6298),
        City(name: "Nairobi", latitude: -1.2921, longitude: 36.8219),
        City(name: "Lima", latitude: -12.0464, longitude: -77.0428),
        City(name: "Tehran", latitude: 35.6892, longitude: 51.389),
        City(name: "Bogotá", latitude: 4.711, longitude: -74.0721),
        City(name: "Delhi", latitude: 28.6139, longitude: 77.209),
        City(name: "Ho Chi Minh City", latitude: 10.8231, longitude: 106.6297),
        City(name: "Johannesburg", latitude: -26.2041, longitude: 28.0473),
        City(name: "Stockholm", latitude: 59.3293, longitude: 18.0686),
        City(name: "Athens", latitude: 37.9838, longitude: 23.7275),
        City(name: "Lisbon", latitude: 38.7223, longitude: -9.1393),
        City(name: "Vienna", latitude: 48.2082, longitude: 16.3738),
        City(name: "Warsaw", latitude: 52.2297, longitude: 21.0122),
        City(name: "Riyadh", latitude: 24.7136, longitude: 46.6753),
        City(name: "Kuala Lumpur", latitude: 3.139, longitude: 101.6869),
        City(name: "Cape Town", latitude: -33.9249, longitude: 18.4241),
        City(name: "Santiago", latitude: -33.4489, longitude: -70.6693),
        City(name: "Manila", latitude: 14.5995, longitude: 120.9842),
        City(name: "Taipei", latitude: 25.033, longitude: 121.5654),
        City(name: "San Francisco", latitude: 37.7749, longitude: -122.4194),
        City(name: "Auckland", latitude: -36.8485, longitude: 174.7633),
        City(name: "Reykjavik", latitude: 64.1466, longitude: -21.9426),
        City(name: "Anchorage", latitude: 61.2181, longitude: -149.9003),
        City(name: "Beijing", latitude: 39.9042, longitude: 116.4074),
        City(name: "Casablanca", latitude: 33.5731, longitude: -7.5898),    ]

    static let defaultIndex = 0
}
