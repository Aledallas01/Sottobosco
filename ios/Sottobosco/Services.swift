import Foundation
import CoreLocation
import ImageIO
import Security
import UIKit

// MARK: - Chiave API

/// La chiave sta nel portachiavi; se il portachiavi non è disponibile
/// (succede con alcune installazioni non firmate) ripiega sulle preferenze dell'app.
enum Keychain {
    private static let service = "com.aledallas.sottobosco"
    private static let account = "gemini-api-key"
    private static let fallbackKey = "geminiApiKeyFallback"

    static var apiKey: String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
           let data = out as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty {
            return key
        }
        return UserDefaults.standard.string(forKey: fallbackKey)
    }

    static func setAPIKey(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        UserDefaults.standard.removeObject(forKey: fallbackKey)
        guard !trimmed.isEmpty else { return }

        var add = base
        add[kSecValueData as String] = Data(trimmed.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        if SecItemAdd(add as CFDictionary, nil) != errSecSuccess {
            UserDefaults.standard.set(trimmed, forKey: fallbackKey)
        }
    }

    static var hasKey: Bool { !(apiKey ?? "").isEmpty }
}

// MARK: - Posizione

@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// Posizione attuale (una sola lettura). Restituisce nil se negata o dopo 12 secondi.
    func currentLocation() async -> CLLocation? {
        guard continuation == nil else { return nil }
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted { return nil }

        return await withCheckedContinuation { (cont: CheckedContinuation<CLLocation?, Never>) in
            continuation = cont
            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                self?.finish(nil)
            }
        }
    }

    private func finish(_ location: CLLocation?) {
        guard let cont = continuation else { return }
        continuation = nil
        cont.resume(returning: location)
    }

    private func authorizationChanged() {
        guard continuation != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finish(nil)
        default:
            break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.authorizationChanged() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in self.finish(last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }

    /// "Parco del Valentino, Torino"
    static func placeName(for location: CLLocation) async -> String? {
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "it_IT"))
        guard let pm = placemarks?.first else { return nil }
        var pieces: [String] = []
        for candidate in [pm.areasOfInterest?.first, pm.subLocality, pm.locality, pm.administrativeArea] {
            if let value = candidate, !value.isEmpty, !pieces.contains(value) {
                pieces.append(value)
            }
            if pieces.count == 2 { break }
        }
        return pieces.isEmpty ? pm.name : pieces.joined(separator: ", ")
    }
}

// MARK: - Metadati della foto (data e GPS dall'EXIF)

struct PhotoMetadata {
    var date: Date?
    var location: CLLocation?

    static func read(from data: Data) -> PhotoMetadata {
        var meta = PhotoMetadata()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return meta
        }
        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let raw = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy:MM:dd HH:mm:ss"
            meta.date = f.date(from: raw)
        }
        if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           let latValue = gps[kCGImagePropertyGPSLatitude] as? Double,
           let lonValue = gps[kCGImagePropertyGPSLongitude] as? Double {
            let lat = (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S" ? -latValue : latValue
            let lon = (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W" ? -lonValue : lonValue
            meta.location = CLLocation(latitude: lat, longitude: lon)
        }
        return meta
    }
}

// MARK: - Immagini

extension UIImage {
    /// Ridimensiona mantenendo le proporzioni (e raddrizza l'orientamento).
    func downscaled(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let scale = longest > maxDimension ? maxDimension / longest : 1
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
