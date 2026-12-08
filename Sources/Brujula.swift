import Foundation
import Combine
import CoreLocation
import MapKit

enum Modo: String, CaseIterable, Identifiable, Codable {
    case botilleria, bar, rey, disco

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .botilleria: return "Botillería"
        case .bar: return "Bares"
        case .rey: return "Micheladas"
        case .disco: return "Discos"
        }
    }

    var icono: String {
        switch self {
        case .botilleria: return "🍾"
        case .bar: return "🍺"
        case .rey: return "👑"
        case .disco: return "🪩"
        }
    }

    /// Lo que se le pregunta a Apple Maps
    var consultas: [String] {
        switch self {
        case .botilleria: return ["botillería", "licorería"]
        case .bar: return ["bar", "pub"]
        case .rey: return ["Rey de las Micheladas"]
        case .disco: return ["discoteca", "club nocturno"]
        }
    }
}

struct Lugar: Identifiable, Codable {
    var id: String
    var nombre: String
    var detalle: String
    var lat: Double
    var lon: Double
    var modo: Modo
    var mio = false

    var ubicacion: CLLocation { CLLocation(latitude: lat, longitude: lon) }
}

struct Punto: Codable {
    var lat: Double
    var lon: Double
    var aprox: Bool
}

/// Sucursales publicadas por la cadena o la prensa. Se pueden agregar o borrar líneas.
let sucursalesRey = [
    "Pío Nono 105, Santiago", "Pío Nono 110, Recoleta", "Pío Nono 114, Santiago",
    "Pío Nono 229, Providencia", "Pío Nono 420, Recoleta", "Avenida Italia 1571, Ñuñoa",
    "Avenida Irarrázaval 3175, Ñuñoa", "Avenida Nueva Providencia 2020, Providencia",
    "Avenida Providencia 455, Providencia", "Doctor Manuel Barros Borgoño 147, Providencia",
    "Chacabuco 73, Maipú", "Colón 1175, San Bernardo", "Eyzaguirre 581, San Bernardo",
    "Mall Plaza Tobalaba, Puente Alto"
]

@MainActor
final class Brujula: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var posicion: CLLocation?
    @Published private(set) var rumboTelefono: Double?
    @Published private(set) var modo: Modo = .botilleria
    @Published private(set) var elegidoID: String?
    @Published private(set) var anguloAguja: Double = 0
    @Published private(set) var anguloRosa: Double = 0
    @Published private(set) var permisoNegado = false
    @Published private var encontrados: [Modo: [Lugar]] = [:]
    @Published private var mios: [Lugar] = []
    @Published private var puntosRey: [String: Punto] = [:]
    @Published private var buscando: Set<Modo> = []
    @Published private var fallidos: Set<Modo> = []

    private let gps = CLLocationManager()
    private var centros: [Modo: CLLocation] = [:]
    private var intentos: [Modo: Date] = [:]
    private var ubicandoRey = false

    override init() {
        super.init()
        let guardado = UserDefaults.standard
        modo = Modo(rawValue: guardado.string(forKey: "modo") ?? "") ?? .botilleria
        mios = Self.leer([Lugar].self, "mios") ?? []
        puntosRey = Self.leer([String: Punto].self, "puntosRey") ?? [:]
        gps.delegate = self
        gps.desiredAccuracy = kCLLocationAccuracyBest
        gps.distanceFilter = 5
        gps.headingFilter = 1
    }

    func zarpar() {
        gps.requestWhenInUseAuthorization()
        gps.startUpdatingLocation()
        gps.startUpdatingHeading()
    }

    // MARK: - Lugares

    var candidatos: [Lugar] {
        guard let yo = posicion else { return [] }
        var lista = mios.filter { $0.modo == modo } + (encontrados[modo] ?? [])
        if modo == .rey {
            for direccion in sucursalesRey {
                guard let p = puntosRey[direccion] else { continue }
                let lugar = Lugar(id: "rey/" + direccion,
                                  nombre: "El Rey de las Micheladas",
                                  detalle: (p.aprox ? "≈ aprox. · " : "") + direccion,
                                  lat: p.lat, lon: p.lon, modo: .rey)
                let repetido = (encontrados[.rey] ?? []).contains {
                    $0.ubicacion.distance(from: lugar.ubicacion) < 30
                }
                if !repetido { lista.append(lugar) }
            }
        }
        lista.sort { $0.ubicacion.distance(from: yo) < $1.ubicacion.distance(from: yo) }
        return Array(lista.prefix(12))
    }

    var elegido: Lugar? {
        let lista = candidatos
        return lista.first { $0.id == elegidoID } ?? lista.first
    }

    var mensajeVacio: String {
        if permisoNegado { return "Activa la ubicación en Ajustes" }
        if posicion == nil { return "Buscando tu posición…" }
        if buscando.contains(modo) { return "Oteando el horizonte…" }
        if fallidos.contains(modo) { return "No hubo respuesta del mapa" }
        return "Nada cerca en el mapa"
    }

    func cambiar(_ nuevo: Modo) {
        modo = nuevo
        elegidoID = nil
        UserDefaults.standard.set(nuevo.rawValue, forKey: "modo")
        buscar()
        apuntar()
    }

    func siguiente() {
        let lista = candidatos
        guard let actual = elegido, let i = lista.firstIndex(where: { $0.id == actual.id }) else { return }
        let j = (i + 1) % lista.count
        // En la primera posición se vuelve a seguir "el más cercano"
        elegidoID = j == 0 ? nil : lista[j].id
        apuntar()
    }

    func marcarAqui() {
        guard let yo = posicion else { return }
        mios.append(Lugar(id: UUID().uuidString, nombre: "Mi lugar (\(modo.titulo))",
                          detalle: "Marcado por ti",
                          lat: yo.coordinate.latitude, lon: yo.coordinate.longitude,
                          modo: modo, mio: true))
        Self.escribir(mios, "mios")
        elegidoID = nil
        apuntar()
    }

    func borrar(_ lugar: Lugar) {
        mios.removeAll { $0.id == lugar.id }
        Self.escribir(mios, "mios")
        elegidoID = nil
        apuntar()
    }

    func abrirEnMapas() {
        guard let lugar = elegido else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: lugar.ubicacion.coordinate))
        item.name = lugar.nombre
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }

    // MARK: - Búsqueda en Apple Maps

    private func buscar() {
        guard let yo = posicion else { return }
        let m = modo
        if m == .rey { ubicarRey() }
        if buscando.contains(m) { return }
        if let centro = centros[m], centro.distance(from: yo) < 400 { return }
        if let ultimo = intentos[m], Date().timeIntervalSince(ultimo) < 15 { return }
        intentos[m] = Date()
        buscando.insert(m)
        fallidos.remove(m)

        Task {
            var lugares: [Lugar] = []
            var fallo = false
            for consulta in m.consultas {
                let pedido = MKLocalSearch.Request()
                pedido.naturalLanguageQuery = consulta
                pedido.region = MKCoordinateRegion(center: yo.coordinate,
                                                   latitudinalMeters: 4000, longitudinalMeters: 4000)
                pedido.resultTypes = .pointOfInterest
                do {
                    let respuesta = try await MKLocalSearch(request: pedido).start()
                    for item in respuesta.mapItems {
                        let c = item.placemark.coordinate
                        let nombre = item.name ?? m.titulo
                        let calle = [item.placemark.thoroughfare, item.placemark.subThoroughfare]
                            .compactMap { $0 }.joined(separator: " ")
                        let lugar = Lugar(id: "\(nombre)/\(c.latitude)/\(c.longitude)",
                                          nombre: nombre, detalle: calle,
                                          lat: c.latitude, lon: c.longitude, modo: m)
                        if lugar.ubicacion.distance(from: yo) > 30_000 { continue }
                        if m == .rey && !nombre.localizedCaseInsensitiveContains("michelada") { continue }
                        let repetido = lugares.contains {
                            $0.nombre == nombre && $0.ubicacion.distance(from: lugar.ubicacion) < 30
                        }
                        if !repetido { lugares.append(lugar) }
                    }
                } catch let error as MKError where error.code == .placemarkNotFound {
                    // sin resultados para esta palabra
                } catch {
                    fallo = true
                }
            }
            if fallo && lugares.isEmpty {
                fallidos.insert(m)
            } else {
                encontrados[m] = lugares
                centros[m] = yo
            }
            buscando.remove(m)
            apuntar()
        }
    }

    /// Convierte cada dirección en coordenadas una sola vez y las guarda
    private func ubicarRey() {
        if ubicandoRey { return }
        let pendientes = sucursalesRey.filter { puntosRey[$0] == nil }
        if pendientes.isEmpty { return }
        ubicandoRey = true

        Task {
            for direccion in pendientes {
                let pedido = MKLocalSearch.Request()
                pedido.naturalLanguageQuery = direccion + ", Chile"
                pedido.region = MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: -33.45, longitude: -70.65),
                    latitudinalMeters: 60_000, longitudinalMeters: 60_000)
                do {
                    let respuesta = try await MKLocalSearch(request: pedido).start()
                    if let item = respuesta.mapItems.first {
                        let c = item.placemark.coordinate
                        let sinNumero = item.placemark.subThoroughfare == nil && !direccion.hasPrefix("Mall")
                        puntosRey[direccion] = Punto(lat: c.latitude, lon: c.longitude, aprox: sinNumero)
                        Self.escribir(puntosRey, "puntosRey")
                        apuntar()
                    }
                } catch let error as MKError where error.code == .placemarkNotFound {
                    // se intentará otra vez más adelante
                } catch {
                    break
                }
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
            // Pausa antes de permitir otro intento
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            ubicandoRey = false
        }
    }

    // MARK: - Aguja

    private func apuntar() {
        let telefono = rumboTelefono ?? 0
        anguloRosa = acercar(anguloRosa, -telefono)
        if let yo = posicion, let destino = elegido {
            anguloAguja = acercar(anguloAguja, rumbo(yo.coordinate, destino.ubicacion.coordinate) - telefono)
        }
    }

    /// Gira siempre por el camino más corto
    private func acercar(_ actual: Double, _ meta: Double) -> Double {
        var delta = (meta - actual).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return actual + delta
    }

    private func rumbo(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    // MARK: - Sensores

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let ultima = locations.last else { return }
        Task { @MainActor in
            self.posicion = ultima
            self.buscar()
            self.apuntar()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        let grados = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in
            self.rumboTelefono = grados
            self.apuntar()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let estado = manager.authorizationStatus
        Task { @MainActor in
            self.permisoNegado = estado == .denied || estado == .restricted
        }
    }

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }

    // MARK: - Guardado local

    private static func leer<T: Decodable>(_ tipo: T.Type, _ clave: String) -> T? {
        guard let datos = UserDefaults.standard.data(forKey: clave) else { return nil }
        return try? JSONDecoder().decode(tipo, from: datos)
    }

    private static func escribir<T: Encodable>(_ valor: T, _ clave: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(valor), forKey: clave)
    }
}
