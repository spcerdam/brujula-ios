import SwiftUI
import CoreMotion
import QuartzCore

/// Lee el giroscopio. La brújula compensa el movimiento, como si se mantuviera horizontal.
final class Inclinacion: ObservableObject {
    @Published private(set) var x: Double = 30      // grados de inclinación
    @Published private(set) var y: Double = -14     // grados de ladeo

    private let sensor = CMMotionManager()

    func empezar() {
        guard sensor.isDeviceMotionAvailable, !sensor.isDeviceMotionActive else { return }
        sensor.deviceMotionUpdateInterval = 1.0 / 60.0
        sensor.startDeviceMotionUpdates(to: .main) { [weak self] datos, _ in
            guard let self, let g = datos?.gravity else { return }
            let frente = asin(limitar(-g.y, -1, 1)) * 180 / .pi      // 0 plano, 90 vertical
            let costado = atan2(g.x, -g.z) * 180 / .pi               // positivo: baja el lado derecho
            let estable = limitar((85 - abs(frente)) / 25, 0, 1)     // vertical, el costado salta
            let metaX = limitar(12 + frente * 0.6, 0, 52)
            let metaY = limitar(-costado * 0.8, -30, 30) * estable
            self.x += (metaX - self.x) * 0.12                        // suaviza el temblor de la mano
            self.y += (metaY - self.y) * 0.12
        }
    }

    func parar() {
        sensor.stopDeviceMotionUpdates()
    }
}

private func limitar(_ v: Double, _ minimo: Double, _ maximo: Double) -> Double {
    min(maximo, max(minimo, v))
}

/// Coloca una capa plana a cierta profundidad y la gira en 3D respecto de su centro
private struct Capa3D: GeometryEffect {
    var x: Double       // grados
    var y: Double       // grados
    var z: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        var t = CATransform3DMakeTranslation(-size.width / 2, -size.height / 2, 0)
        t = CATransform3DConcat(t, CATransform3DMakeTranslation(0, 0, z))
        t = CATransform3DConcat(t, CATransform3DMakeRotation(CGFloat(y * .pi / 180), 0, 1, 0))
        t = CATransform3DConcat(t, CATransform3DMakeRotation(CGFloat(x * .pi / 180), 1, 0, 0))
        var perspectiva = CATransform3DIdentity
        perspectiva.m34 = -1 / 950
        t = CATransform3DConcat(t, perspectiva)
        t = CATransform3DConcat(t, CATransform3DMakeTranslation(size.width / 2, size.height / 2, 0))
        return ProjectionTransform(t)
    }
}

/// Brújula de bolsillo de madera y dorado
struct Compas: View {
    let aguja: Double
    let rosa: Double

    @StateObject private var inclinacion = Inclinacion()
    @Environment(\.scenePhase) private var fase

    private let lado: CGFloat = 400      // lienzo de las capas; el centro de la brújula es el centro

    var body: some View {
        GeometryReader { espacio in
            let escala = max(0.4, min(1.2, min(espacio.size.width / 320, espacio.size.height / 375)))
            piezas
                .frame(width: lado, height: lado)
                .scaleEffect(escala)
                .offset(y: 22 * escala)     // la argolla sobresale por arriba
                .position(x: espacio.size.width / 2, y: espacio.size.height / 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Brújula")
        .onAppear { inclinacion.empezar() }
        .onDisappear { inclinacion.parar() }
        .onChange(of: fase) { nueva in
            if nueva == .active { inclinacion.empezar() } else { inclinacion.parar() }
        }
    }

    private var piezas: some View {
        let sombraX = CGFloat(inclinacion.y * 0.4)
        let sombraY = CGFloat(7 + (inclinacion.x - 28) * 0.25)

        return ZStack {
            sombra
                .offset(x: sombraX, y: 24)
                .modifier(capa(-60))

            ForEach((1...14).reversed(), id: \.self) { i in
                Circle()
                    .fill(colorCanto(i))
                    .frame(width: 290, height: 290)
                    .frame(width: lado, height: lado)
                    .modifier(capa(CGFloat(i) * -2.5))
            }

            imagen("argolla").modifier(capa(-16))
            imagen("caja").modifier(capa(2))
            imagen("rosa").rotationEffect(.degrees(rosa)).modifier(capa(2))
            imagen("grabado").modifier(capa(2))
            imagen("sombraaguja")
                .rotationEffect(.degrees(aguja))
                .offset(x: sombraX, y: sombraY)
                .modifier(capa(6))
            imagen("aguja").rotationEffect(.degrees(aguja)).modifier(capa(22))
            imagen("perla").modifier(capa(25))

            vidrio
                .frame(width: lado, height: lado)
                .modifier(capa(34))
        }
        .animation(.easeOut(duration: 0.25), value: aguja)
        .animation(.easeOut(duration: 0.25), value: rosa)
    }

    private func capa(_ z: CGFloat) -> Capa3D {
        Capa3D(x: inclinacion.x, y: inclinacion.y, z: z)
    }

    private func imagen(_ nombre: String) -> some View {
        Image(nombre)
            .resizable()
            .interpolation(.high)
            .frame(width: lado, height: lado)
    }

    private func colorCanto(_ i: Int) -> Color {
        if i > 11 { return Color(hex: 0x1C0F06) }
        if i == 4 || i == 9 { return Color(hex: 0xD9AB52) }
        return Color(hex: i > 6 ? 0x3D2210 : 0x5A3317)
    }

    private var sombra: some View {
        Circle()
            .fill(RadialGradient(colors: [Color.black.opacity(0.72), Color.black.opacity(0)],
                                 center: .center, startRadius: 105, endRadius: 153))
            .frame(width: 308, height: 308)
            .frame(width: lado, height: lado)
    }

    private var vidrio: some View {
        let diametro: CGFloat = 228
        let brilloX = CGFloat(36 - inclinacion.y * 0.8) / 100
        let brilloY = CGFloat(22 - (inclinacion.x - 28) * 0.4) / 100
        let cafe = Color(red: 50 / 255, green: 30 / 255, blue: 5 / 255)

        return ZStack {
            Circle()
                .stroke(cafe.opacity(0.34), lineWidth: 24)
                .blur(radius: 12)
                .offset(y: -8)
            Circle()
                .stroke(Color.white.opacity(0.45), lineWidth: 6)
                .blur(radius: 4)
                .offset(y: 3)
            brillo(radioX: 83, radioY: 48, opacidad: 0.3)
                .offset(x: (brilloX - 0.5) * diametro, y: (brilloY - 0.5) * diametro)
            brillo(radioX: 45, radioY: 19, opacidad: 0.24)
                .offset(x: 0.14 * diametro, y: 0.34 * diametro)
        }
        .frame(width: diametro, height: diametro)
        .clipShape(Circle())
        .allowsHitTesting(false)
    }

    private func brillo(radioX: CGFloat, radioY: CGFloat, opacidad: Double) -> some View {
        Circle()
            .fill(RadialGradient(colors: [Color.white.opacity(opacidad), Color.white.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: radioX))
            .frame(width: radioX * 2, height: radioX * 2)
            .scaleEffect(x: 1, y: radioY / radioX)
    }
}
