import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    static let mar = Color(hex: 0x0F2226)
    static let marClaro = Color(hex: 0x1B3A3F)
    static let laton = Color(hex: 0xC69A4A)
    static let latonClaro = Color(hex: 0xF0D08A)
    static let pergamino = Color(hex: 0xEAD9B0)
    static let tinta = Color(hex: 0x2C1D10)
    static let coral = Color(hex: 0xB5462F)
}

struct ContentView: View {
    @StateObject private var brujula = Brujula()
    @State private var confirmar = false

    var body: some View {
        ZStack {
            RadialGradient(colors: [.marClaro, .mar], center: .center, startRadius: 20, endRadius: 520)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                Text("La Brújula Sedienta")
                    .font(.system(size: 23, weight: .bold, design: .serif))
                    .foregroundColor(.latonClaro)
                Text(estado)
                    .font(.system(size: 13, design: .serif))
                    .foregroundColor(.pergamino.opacity(0.8))

                Dial(aguja: brujula.anguloAguja, rosa: brujula.anguloRosa)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxHeight: .infinity)

                ficha
                acciones
                modos

                Text("Datos de Apple Maps · Confirma que esté abierto")
                    .font(.system(size: 10, design: .serif))
                    .foregroundColor(.pergamino.opacity(0.55))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .onAppear {
            brujula.zarpar()
            UIApplication.shared.isIdleTimerDisabled = true
        }
    }

    private var estado: String {
        var partes: [String] = []
        if let yo = brujula.posicion { partes.append("GPS ±\(Int(yo.horizontalAccuracy)) m") }
        if brujula.rumboTelefono == nil { partes.append("sin señal de brújula") }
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
            Text(distancia).font(.system(size: 34, weight: .bold, design: .serif))
            Text(brujula.elegido?.nombre ?? brujula.mensajeVacio)
                .font(.system(size: 17, weight: .bold, design: .serif))
                .lineLimit(1)
            Text(brujula.elegido?.detalle ?? " ")
                .font(.system(size: 13, design: .serif))
                .lineLimit(1)
        }
        .foregroundColor(.tinta)
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color.pergamino)
        .cornerRadius(14)
    }

    private var acciones: some View {
        HStack(spacing: 8) {
            boton("Siguiente ⟳") { brujula.siguiente() }
                .disabled(brujula.candidatos.count < 2)
            boton("Abrir en Mapas") { brujula.abrirEnMapas() }
                .disabled(brujula.elegido == nil)
            boton(brujula.elegido?.mio == true ? "Borrar marca" : "Marcar aquí") { confirmar = true }
                .disabled(brujula.posicion == nil)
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

    private func boton(_ texto: String, accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Text(texto)
                .font(.system(size: 14, design: .serif))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .foregroundColor(.pergamino)
                .background(Color.black.opacity(0.25))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.laton))
        }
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
                    .foregroundColor(brujula.modo == m ? .tinta : .pergamino)
                    .background(brujula.modo == m ? Color.laton : Color.black.opacity(0.25))
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.laton))
                }
            }
        }
    }
}

/// Polígono definido en un lienzo de 340 x 340 con el origen al centro
struct Figura: Shape {
    let puntos: [(CGFloat, CGFloat)]

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 340
        var path = Path()
        path.addLines(puntos.map { CGPoint(x: rect.midX + $0.0 * s, y: rect.midY + $0.1 * s) })
        path.closeSubpath()
        return path
    }
}

struct Dial: View {
    let aguja: Double
    let rosa: Double

    private let estrellaGrande: [(CGFloat, CGFloat)] =
        [(0, -104), (12, -12), (104, 0), (12, 12), (0, 104), (-12, 12), (-104, 0), (-12, -12)]
    private let estrellaChica: [(CGFloat, CGFloat)] =
        [(0, -82), (11, -11), (82, 0), (11, 11), (0, 82), (-11, 11), (-82, 0), (-11, -11)]
    private let punta: [(CGFloat, CGFloat)] =
        [(0, -134), (19, -92), (7, -97), (6, 0), (-6, 0), (-7, -97), (-19, -92)]
    private let cola: [(CGFloat, CGFloat)] =
        [(-6, 0), (6, 0), (4, 70), (16, 94), (0, 84), (-16, 94), (-4, 70)]

    var body: some View {
        GeometryReader { geo in
            let lado = min(geo.size.width, geo.size.height)
            let s = lado / 340
            let laton = RadialGradient(colors: [Color(hex: 0xF6DC9C), Color(hex: 0xB8893C), Color(hex: 0x5E4119)],
                                       center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: lado * 0.8)
            ZStack {
                Circle().fill(laton).frame(width: 332 * s, height: 332 * s)
                Circle().fill(Color(hex: 0x3A2511)).frame(width: 300 * s, height: 300 * s)
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xEFE0B8), Color(hex: 0xC3A36A)],
                                         center: .center, startRadius: 70 * s, endRadius: 144 * s))
                    .frame(width: 288 * s, height: 288 * s)

                ForEach(Array(stride(from: 0, to: 360, by: 30)), id: \.self) { g in
                    Circle().fill(Color(hex: 0x3A2511))
                        .frame(width: 7 * s, height: 7 * s)
                        .offset(y: -158 * s)
                        .rotationEffect(.degrees(Double(g)))
                }

                carta(s).rotationEffect(.degrees(rosa))
                flecha(s).rotationEffect(.degrees(aguja))

                Circle().fill(laton).frame(width: 38 * s, height: 38 * s)
                Circle().stroke(Color.tinta, lineWidth: 2.5 * s).frame(width: 38 * s, height: 38 * s)
                Circle().fill(Color.tinta).frame(width: 10 * s, height: 10 * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeOut(duration: 0.25), value: aguja)
            .animation(.easeOut(duration: 0.25), value: rosa)
        }
    }

    private func marca(_ g: Int, _ s: CGFloat) -> some View {
        let mayor = g % 30 == 0
        let ancho: CGFloat = mayor ? 2.5 : 1
        let alto: CGFloat = mayor ? 12 : 6
        let radio: CGFloat = mayor ? -135 : -138
        return Rectangle().fill(Color.tinta)
            .frame(width: ancho * s, height: alto * s)
            .offset(y: radio * s)
            .rotationEffect(.degrees(Double(g)))
    }

    private func carta(_ s: CGFloat) -> some View {
        ZStack {
            ForEach(Array(stride(from: 0, to: 360, by: 6)), id: \.self) { g in
                marca(g, s)
            }
            Figura(puntos: estrellaChica).fill(Color(hex: 0x8A6A38).opacity(0.55))
                .rotationEffect(.degrees(45))
            Figura(puntos: estrellaGrande).fill(Color.tinta.opacity(0.7))
            ForEach(Array(["N", "E", "S", "O"].enumerated()), id: \.offset) { i, letra in
                Text(letra)
                    .font(.system(size: 22 * s, weight: .bold, design: .serif))
                    .foregroundColor(i == 0 ? Color.coral : Color.tinta)
                    .offset(y: -117 * s)
                    .rotationEffect(.degrees(Double(i) * 90))
            }
        }
    }

    private func flecha(_ s: CGFloat) -> some View {
        ZStack {
            Figura(puntos: punta).fill(Color.coral)
            Figura(puntos: punta).stroke(Color.tinta, lineWidth: 2.5 * s)
            Figura(puntos: cola).fill(Color.marClaro)
            Figura(puntos: cola).stroke(Color.tinta, lineWidth: 2.5 * s)
        }
    }
}
