import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    static let fondo = Color(hex: 0x08090A)
    static let fondoClaro = Color(hex: 0x45484D)
    static let carbon = Color(hex: 0x16171A)
    static let oro = Color(hex: 0xC9993F)
    static let oroClaro = Color(hex: 0xF0D597)
    static let hueso = Color(hex: 0xE8E9EC)
    static let tinta = Color(hex: 0x221506)
}

struct ContentView: View {
    @StateObject private var brujula = Brujula()
    @State private var confirmar = false
    @Environment(\.openURL) private var abrirURL

    var body: some View {
        ZStack {
            RadialGradient(colors: [.fondoClaro, .fondo], center: UnitPoint(x: 0.5, y: 0.35),
                           startRadius: 0, endRadius: 600)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                if !avisos.isEmpty {
                    Text(avisos)
                        .font(.system(size: 13, design: .serif))
                        .foregroundColor(.hueso.opacity(0.8))
                }

                Compas(aguja: brujula.anguloAguja, rosa: brujula.anguloRosa)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                ficha
                acciones
                modos
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            brujula.zarpar()
            UIApplication.shared.isIdleTimerDisabled = true
        }
    }

    /// Solo lo que importa: permisos, brújula sin señal y llegada
    private var avisos: String {
        var partes: [String] = []
        if brujula.permisoNegado { partes.append("Activa la ubicación en Ajustes") }
        if brujula.rumboTelefono == nil { partes.append("sin señal de brújula") }
        if let yo = brujula.posicion, let lugar = brujula.elegido, lugar.ubicacion.distance(from: yo) < 25 {
            partes.append("¡Tierra a la vista!")
        }
        return partes.joined(separator: " · ")
    }

    private var distancia: String {
        guard let yo = brujula.posicion, let lugar = brujula.elegido else { return "—" }
        let m = lugar.ubicacion.distance(from: yo)
        if m < 1000 { return "\(Int((m / 5).rounded()) * 5) m" }
        return String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",")
    }

    private var ficha: some View {
        VStack(spacing: 2) {
            Text(distancia)
                .font(.system(size: 38, weight: .bold, design: .serif))
                .foregroundColor(.oroClaro)
            Text(brujula.elegido?.nombre ?? brujula.mensajeVacio)
                .font(.system(size: 17, weight: .bold, design: .serif))
                .lineLimit(1)
            Text(brujula.elegido?.detalle ?? " ")
                .font(.system(size: 13, design: .serif))
                .lineLimit(1)
        }
        .foregroundColor(.hueso)
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color.carbon)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.oro))
    }

    private var acciones: some View {
        HStack(spacing: 8) {
            boton("Siguiente ⟳", activo: brujula.candidatos.count > 1) { brujula.siguiente() }
            boton("Ruta", activo: brujula.elegido != nil) { brujula.abrirEnMapas() }
            boton("Buscar en Maps", activo: brujula.posicion != nil) { buscarEnMapas() }
            boton(brujula.elegido?.mio == true ? "Borrar marca" : "Marcar aquí",
                  activo: brujula.posicion != nil) { confirmar = true }
        }
        .confirmationDialog("¿Seguro?", isPresented: $confirmar, titleVisibility: .visible) {
            if let lugar = brujula.elegido, lugar.mio {
                Button("Borrar esta marca", role: .destructive) { brujula.borrar(lugar) }
            } else {
                Button("Guardar este punto") { brujula.marcarAqui() }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    private func boton(_ texto: String, activo: Bool, accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Text(texto)
                .font(.system(size: 14, design: .serif))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
                .padding(.vertical, 8)
                .padding(.horizontal, 2)
                .foregroundColor(.hueso)
                .background(Color.black.opacity(0.25))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.oro))
        }
        .disabled(!activo)
        .opacity(activo ? 1 : 0.4)
    }

    /// Busca la categoría directamente en Apple Maps
    private func buscarEnMapas() {
        guard let yo = brujula.posicion else { return }
        var partes = URLComponents(string: "https://maps.apple.com/")
        partes?.queryItems = [
            URLQueryItem(name: "q", value: brujula.modo.consultas[0]),
            URLQueryItem(name: "sll", value: "\(yo.coordinate.latitude),\(yo.coordinate.longitude)"),
            URLQueryItem(name: "z", value: "15")
        ]
        if let url = partes?.url { abrirURL(url) }
    }

    private var modos: some View {
        HStack(spacing: 8) {
            ForEach(Modo.allCases) { m in
                Button {
                    brujula.cambiar(m)
                } label: {
                    VStack(spacing: 2) {
                        Text(m.icono).font(.system(size: 22))
                        Text(m.titulo)
                            .font(.system(size: 12, design: .serif))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundColor(brujula.modo == m ? .tinta : .hueso)
                    .background(brujula.modo == m ? Color.oro : Color.black.opacity(0.25))
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.oro))
                }
            }
        }
    }
}
