import Foundation
import SwiftUI
import MapKit
import CoreLocation

// Turn-by-turn on the watch, so the next turn is on your wrist instead of in your pocket.
//
//   iPhone: MKDirections route + CoreLocation  →  BLE  →  watch (arrow, distance, street)
//
// Apple Maps is used rather than Google: MKDirections needs no API key, no billing account and no
// quota, and for "which way do I turn next" the two are indistinguishable.
//
// MapKit gives a route as steps with human-readable `instructions` and a `polyline` each, but it
// does NOT expose a maneuver type. The arrow is therefore derived from the geometry — the heading
// at the end of one step versus the start of the next — which is independent of the instruction
// language.
//
// Apple's own navigation cannot be read by third-party apps, so a place shared from Apple Maps
// (Share → Strive, see Extensions/Share) is routed here too, and the step the user is on is tracked
// here: the route is fixed at the start, and progress is the distance to the end of the current step.

@MainActor
final class NavigationIntegration: NSObject, WatchIntegration, CLLocationManagerDelegate {
    private weak var host: WatchIntegrationHost?
    private let manager = CLLocationManager()

    private let watchPackage = "com.farhan.watch.nav"
    var watchPackages: [String] { [watchPackage] }

    // MARK: Route state

    private struct Step {
        let instruction: String
        let distance: CLLocationDistance
        /// Where this step ends — progress is measured against this point.
        let end: CLLocationCoordinate2D
        /// 0 straight, 1 left, 2 right, 3 u-turn, 4 arrive. Slight and sharp turns collapse into
        /// plain left/right: at 466 px on a wrist the distinction is not worth an extra arrow.
        let maneuver: Int
    }

    private var steps: [Step] = []
    private var current = 0
    private var destinationName = ""
    private var routeTotal: CLLocationDistance = 0
    private var lastSent = Date.distantPast
    private var lastKey = ""

    var isNavigating: Bool { !steps.isEmpty }

    func attach(to host: WatchIntegrationHost) {
        self.host = host
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
    }

    // MARK: Watch messages

    func handle(_ message: [String: Any], from package: String) async -> Bool {
        switch message["t"] as? String {
        case "nv":                      // the watch asking for the current state
            push(force: true)
            return true
        case "sk":                      // skip to the next step by hand
            if current + 1 < steps.count { current += 1 }
            push(force: true)
            return true
        case "xx":
            stop()
            return true
        default:
            return false
        }
    }

    private func send(_ message: [String: Any]) {
        host?.bridge(for: watchPackage)?.send(message)
    }

    // MARK: Routing

    /// Where to go, as Apple Maps shares it: a coordinate when the link has one, otherwise a name or address to search.
    struct Destination {
        var name: String
        var coordinate: CLLocationCoordinate2D?
    }

    /// Starts the route on the watch, then hands the phone over to Apple Maps with the same destination.
    func start(to destination: Destination) {
        // Ask the first time; the route needs a position before it can be worked out
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
        host?.inBackground("nav-route") { [weak self] in
            await self?.route(to: destination)
        }
    }

    private func route(to destination: Destination) async {
        // Opened from the share sheet, the first fix may still be on its way
        for _ in 0..<20 where manager.location == nil { try? await Task.sleep(for: .milliseconds(250)) }
        guard let origin = manager.location else {
            send(["t": "nv", "m": 4, "d": "", "s": "Location not ready", "r": ""])
            return
        }
        do {
            let place: MKMapItem
            if let coordinate = destination.coordinate {
                place = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
                place.name = destination.name
            } else {
                let search = MKLocalSearch.Request()
                search.naturalLanguageQuery = destination.name
                search.region = MKCoordinateRegion(center: origin.coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000)
                guard let found = try await MKLocalSearch(request: search).start().mapItems.first else {
                    send(["t": "nv", "m": 4, "d": "", "s": "Place not found", "r": ""])
                    return
                }
                place = found
            }
            destinationName = place.name ?? destination.name

            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate))
            request.destination = place
            request.transportType = .automobile
            guard let route = try await MKDirections(request: request).calculate().routes.first else {
                send(["t": "nv", "m": 4, "d": "", "s": "No route", "r": ""])
                return
            }

            steps = Self.convert(route.steps)
            current = 0
            routeTotal = route.distance
            // Started in the foreground, so updates may continue while Apple Maps is in front or the phone is
            // pocketed ("location" background mode in project.yml)
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
            push(force: true)
            place.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
        } catch {
            send(["t": "nv", "m": 4, "d": "", "s": "No route", "r": ""])
            host?.log(.error, "Navigation: \(error.localizedDescription)")
        }
    }

    func stop() {
        manager.allowsBackgroundLocationUpdates = false
        steps = []
        current = 0
        manager.stopUpdatingLocation()
        send(["t": "nv", "m": 4, "d": "", "s": "Navigation ended", "r": ""])
    }

    // MARK: Geometry

    /// Heading in degrees from one coordinate to another.
    private static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180, lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return atan2(y, x) * 180 / .pi
    }

    private static func points(_ polyline: MKPolyline) -> [CLLocationCoordinate2D] {
        var coords = [CLLocationCoordinate2D](repeating: .init(), count: polyline.pointCount)
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
        return coords
    }

    /// MapKit has no maneuver type, so classify the turn by how much the heading changes between
    /// the end of one step and the start of the next.
    private static func convert(_ raw: [MKRoute.Step]) -> [Step] {
        var result: [Step] = []
        let shaped = raw.map { ($0, points($0.polyline)) }

        for (index, item) in shaped.enumerated() {
            let (step, coords) = item
            guard let end = coords.last else { continue }

            var maneuver = 0
            if index + 1 < shaped.count {
                let next = shaped[index + 1].1
                if coords.count >= 2, next.count >= 2 {
                    let incoming = bearing(coords[coords.count - 2], end)
                    let outgoing = bearing(next[0], next[1])
                    var delta = outgoing - incoming
                    while delta > 180 { delta -= 360 }
                    while delta < -180 { delta += 360 }
                    switch delta {
                    case 150...180, (-180)...(-150): maneuver = 3   // u-turn
                    case 25..<150: maneuver = 2                     // right
                    case (-150)...(-25): maneuver = 1               // left
                    default: maneuver = 0                           // straight
                    }
                }
            } else {
                maneuver = 4                                        // arrive
            }
            result.append(Step(instruction: step.instructions,
                               distance: step.distance,
                               end: end,
                               maneuver: maneuver))
        }
        return result
    }

    // MARK: Progress

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.advance(with: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.host?.log(.error, "Nav lokasi: \(error.localizedDescription)") }
    }

    private func advance(with location: CLLocation) {
        guard current < steps.count else { return }
        let target = CLLocation(latitude: steps[current].end.latitude,
                                longitude: steps[current].end.longitude)
        let toTurn = location.distance(from: target)

        // Within 25 m of the end of the step, move on to the next one.
        if toTurn < 25, current + 1 < steps.count {
            current += 1
        }
        push(distanceToTurn: toTurn)
    }

    /// Short distance text: metres under a kilometre, otherwise one decimal of a kilometre.
    private static func metres(_ value: CLLocationDistance) -> String {
        value < 1000 ? "\(Int(value.rounded(.toNearestOrAwayFromZero) / 10) * 10) m"
                     : String(format: "%.1f km", value / 1000)
    }

    private func push(distanceToTurn: CLLocationDistance? = nil, force: Bool = false) {
        guard current < steps.count else { return }
        let step = steps[current]
        let distance = distanceToTurn ?? step.distance

        // Remaining distance: the rest of this step plus every step after it.
        let rest = steps.dropFirst(current + 1).reduce(0) { $0 + $1.distance }
        let remaining = distance + rest

        // The street is the tail of MapKit's instruction ("Turn left onto Jalan X" -> "Jalan X");
        // the arrow already says which way to turn, so the verb is redundant on a 466 px screen.
        var street = step.instruction
        for joiner in [" onto ", " on ", " ke ", " di "] {
            if let range = street.range(of: joiner) {
                street = String(street[range.upperBound...])
                break
            }
        }
        if street.count > 26 { street = String(street.prefix(25)) + "…" }

        // One message per changed state, and at most one every 3 s: each costs ~0.3 s of BLE.
        let key = "\(current)|\(Self.metres(distance))"
        guard force || (key != lastKey && Date().timeIntervalSince(lastSent) > 3) else { return }
        lastKey = key
        lastSent = Date()

        send(["t": "nv",
              "m": step.maneuver,
              "d": Self.metres(distance),
              "s": street.isEmpty ? destinationName : street,
              "r": Self.metres(remaining)])
    }

    // MARK: Opened from the share extension

    /// `strive://navigate?q=<name>&ll=<lat>,<lon>`, built by the share extension from what Apple Maps shared.
    static func destination(from url: URL) -> Destination? {
        guard url.scheme == "strive", url.host() == "navigate",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        let value = { (name: String) in items.first { $0.name == name }?.value }
        var coordinate: CLLocationCoordinate2D?
        if let parts = value("ll")?.split(separator: ",").compactMap({ Double($0) }), parts.count == 2 {
            coordinate = CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1])
        }
        let name = value("q") ?? ""
        guard coordinate != nil || !name.isEmpty else { return nil }
        return Destination(name: name.isEmpty ? "Destination" : name, coordinate: coordinate)
    }
}
