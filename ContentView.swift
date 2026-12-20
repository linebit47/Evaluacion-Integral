import SwiftUI
import SwiftData
import Observation

// ====================
// CAPA DE DOMINIO Y DATOS
// ====================


// Dominio: Entidad de futbol con logica de resultados para la UI
struct Partido: Identifiable {
    let id = UUID()
    var local: String
    var  visitante: String
    var golesLocal: Int
    var golesVisitante: Int
    var estado: String // "Finalizado", "En Vivo
}

// Data: Mapea la estructura JSON valida en Postman
struct PartidoDTO: Codable {
    let homeTeam: String
    let awayTeam: String
    let homeScore: Int
    let awayScore: Int
    let statues: String

}


final class PartidoRepository {
    //Reemplazando el URL por uno de Postman Mock Server
    private let urlString = "https://pstmn.io"
    private let bearerToken = "TOKEN"
    
    private func crearRequest(url: URL, metodo: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = metodo
        // Requisito obligatorio de la rubrica: Bearer Token
        request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }
    
    func fechtResultadosRemote() async throws -> [Partido] {
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        let request = crearRequest(url: <#T##URL#>, metodo: "GET")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
        
        let dtos = try JSONDecoder().decode([PartidoDTO].self, from: data)
        
        return dtos.map { dto in
            Partido(
                local: dto.homeTeam,
                visitante: dto.awayTeam,
                golesLocal: dto.homeScore,
                golesVisitante: dto.awayScore,
                estado: dto.statues
            )
        }
    }
    func crearPartidoRemote(_ partido: Partido) async throws {
        guard let url = URL(string: urlString) else { throw URLError(.badURL)}
        var request = crearRequest(url: url, metodo: "POST")
        let dto = PartidoDTO(homeTeam: partido.local, awayTeam: partido.visitante, homeScore: partido.golesLocal, awayScore: partido.golesVisitante, statues: partido.estado)
        request.httpBody = try JSONEncoder().encode(dto)
        
        let (_, response) = try await URLSession.shared.data(for: request)
        guard  let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
    func actualizarPartidoRemote(_ partido: Partido) async throws {
        guard let  url = URL(string: "\(urlString)/1") else { throw URLError(.badURL)}
        var request = crearRequest(url: url, metodo: "PUT")
        let dto = PartidoDTO(homeTeam: partido.local, awayTeam: partido.visitante, homeScore: partido.golesLocal, awayScore: partido.golesVisitante, statues: partido.estado)
        request.httpBody = try JSONEncoder().encode(dto)
        
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
    func eliminarPartidoRemote() async throws {
        guard let url = URL(string: "\(urlString)/1") else { throw URLError(.badURL) }
        let request = crearRequest(url: url, metodo: "DELETE")
        
        let(_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
    
}

// =========================
// CAPA DE PRESENTACION
// ==========================

@Observable
final class PartidosViewModel {
    var partidos: [Partido] = []
    var estaCargando = false
    var errorMensaje: String? = nil
    
    private let repository = PartidoRepository()
    
    @MainActor
    func cargarResultados() async {
        estaCargando = true
        errorMensaje = nil
        
        do {
            self.partidos = try await repository.fechtResultadosRemote()
        } catch {
            self.errorMensaje = "Error al sincronizar marcadores desde Postman"
        }
        estaCargando = false
    }
    @MainActor
    func agregarPartido(local: String, visitante: String,golesLocal: Int, golesVisitante: Int, estado: String) async {
        let nuevo = Partido(local: local, visitante: visitante, golesLocal: golesLocal, golesVisitante: golesVisitante, estado: estado)
        do {
            try await repository.crearPartidoRemote(nuevo)
            partidos.append(nuevo)
        } catch {
            self.errorMensaje = "Error al crear partido: \(error.localizedDescription)"
        }
    }
}
// Modelo persistente
// Representa el modelo de perfil del usuario persistido localmente mediante SwiftData
@Model
final class PerfilUsuario {
    /// El nombre elegido por el usuario
    var nombre: String
    /// Almacena el momento exacto de la ultima modificacion del perfil
    var fechaActualizacion: Date

    
    /// Inicializa un nuevo perfil con un nombre y establece la fecha actual por defecto.
    /// Nombre del usuario
    init(nombre: String) {
        self.nombre = nombre
        self.fechaActualizacion = .now
    }
}

// Estado observable compartido

/// Gestiona el estado de la aplicacion comaprtido entre diferentes pantallas.
/// Utiliza la macro @Observable para notificar cambios de manera eficiente a SwiftUI
@Observable
final class EstadoAplicacion {
    /// Almacena un mensaje de error si ocurre un fallo; 'nil; si todo funciona correctamente.
    var mensajeError: String? = nil
}

// Vista principal y navegación

/// Vista principal encargada de coordinar la navegacion y la carga inicial de datos
struct ContentView: View {
    @State private var pantallaActual = 1
    @State private var nombreUsuario = ""
    @State private var estado = EstadoAplicacion()
    @Query private var perfiles: [PerfilUsuario]

    var body: some View {
        Group {
            if pantallaActual == 1 {
                FutbolAppProyect(
                    pantallaActual: $pantallaActual,
                    nombre: $nombreUsuario
                )
            } else if pantallaActual == 2 {
                VistaPartidos(
                    pantallaActual: $pantallaActual,
                    nombre: $nombreUsuario
                )
            } else {
                VistaPerfil(
                    pantallaActual: $pantallaActual,
                    nombre: $nombreUsuario
                )
            }
        }
        .environment(estado)
        .onAppear {
            if let perfil = perfiles.first {
                nombreUsuario = perfil.nombre
            }
        }
    }
}

// Pantalla de bienvenida
struct FutbolAppProyect: View {
    @Binding var pantallaActual: Int
    @Binding var nombre: String

    @Environment(\.modelContext) private var modelContext
    @Environment(EstadoAplicacion.self) private var estado
    @Query private var perfiles: [PerfilUsuario]

    var body: some View {
        VStack(spacing: 24) {
            Image("Balon")
                .resizable()
                .scaledToFit()
                .frame(width: 150, height: 150)
                .saturation(0)

            Text("Bienvenido al fútbol de alto nivel")
                .font(.largeTitle)
                .foregroundStyle(.green)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            TextField("Nombre", text: $nombre)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)
                .padding(.horizontal, 40)

            if let mensaje = estado.mensajeError {
                Text(mensaje)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Button("Ingresar") {
                guardarPerfil()
            }
            .font(.headline)
            .foregroundStyle(.black)
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .background(.green)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .disabled(nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
    }

    private func guardarPerfil() {
        let nombreLimpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nombreLimpio.isEmpty else { return }

        do {
            if let perfil = perfiles.first {
                perfil.nombre = nombreLimpio
                perfil.fechaActualizacion = .now
            } else {
                modelContext.insert(PerfilUsuario(nombre: nombreLimpio))
            }

            try modelContext.save()
            nombre = nombreLimpio
            estado.mensajeError = nil
            pantallaActual = 2
        } catch {
            estado.mensajeError = "No se pudo guardar el perfil: \(error.localizedDescription)"
        }
    }
}

// MARK: - Componente reutilizable de partido
struct TarjetaPartido: View {
    let local: String
    let visitante: String
    @Binding var partidoSeleccionado: String?

    private var identificador: String { "\(local) vs \(visitante)" }

    var body: some View {
        Button {
            partidoSeleccionado = identificador
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "soccerball")
                    .font(.title2)
                    .foregroundStyle(.green)

                VStack(alignment: .leading, spacing: 5) {
                    Text(local).font(.headline)
                    Text("vs").font(.caption).foregroundStyle(.secondary)
                    Text(visitante).font(.headline)
                }

                Spacer()

                Image(systemName: partidoSeleccionado == identificador
                      ? "checkmark.circle.fill" : "chevron.right")
                    .foregroundStyle(.green)
            }
            .foregroundStyle(.white)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gray.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Pantalla de partidos
struct VistaPartidos: View {
    @Binding var pantallaActual: Int
    @Binding var nombre: String
    @State private var partidoSeleccionado: String? = nil

    var body: some View {
        VStack(spacing: 20) {
            Text("¡Hola, \(nombre)!")
                .font(.title2)
                .foregroundStyle(.green)

            Text("Partidos disponibles")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            TarjetaPartido(local: "Real Madrid", visitante: "Barcelona",
                           partidoSeleccionado: $partidoSeleccionado)
            TarjetaPartido(local: "Manchester City", visitante: "PSG",
                           partidoSeleccionado: $partidoSeleccionado)

            if let partido = partidoSeleccionado {
                Text("Partido seleccionado: \(partido)")
                    .font(.subheadline)
                    .foregroundStyle(.green)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            Button("Mi perfil") { pantallaActual = 3 }
                .font(.headline)
                .foregroundStyle(.black)
                .padding()
                .frame(maxWidth: .infinity)
                .background(.green)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
    }
}

// Pantalla de perfil
struct VistaPerfil: View {
    @Binding var pantallaActual: Int
    @Binding var nombre: String

    var body: some View {
        VStack(spacing: 30) {
            Text("Mi perfil")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)

            Image(systemName: "person.circle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 100, height: 100)
                .foregroundStyle(.green)

            Text(nombre)
                .font(.title2)
                .foregroundStyle(.white)

            Spacer()

            Button("Cerrar sesión") { pantallaActual = 1 }
                .font(.headline)
                .foregroundStyle(.white)
                .padding()
                .frame(maxWidth: .infinity)
                .background(.red)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: PerfilUsuario.self, inMemory: true)
}
