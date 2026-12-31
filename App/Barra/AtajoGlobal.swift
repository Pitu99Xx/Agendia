import Carbon.HIToolbox
import Foundation

/// Una combinación de teclas que funciona con cualquier app delante. No necesita permisos.
@MainActor
final class AtajoGlobal {
    private var atajo: EventHotKeyRef?
    private var escucha: EventHandlerRef?
    private let accion: @MainActor () -> Void
    /// Otra app ya la usa, o el sistema no la deja.
    private(set) var fallo: OSStatus = noErr

    init(tecla: Int, modificadores: Int, _ accion: @escaping @MainActor () -> Void) {
        self.accion = accion
        var tipo = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // Vive lo que vive la app: no hace falta retenerlo aquí.
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, yo in
            guard let yo else { return noErr }
            let a = Unmanaged<AtajoGlobal>.fromOpaque(yo).takeUnretainedValue()
            MainActor.assumeIsolated { a.accion() }
            return noErr
        }, 1, &tipo, Unmanaged.passUnretained(self).toOpaque(), &escucha)
        fallo = RegisterEventHotKey(UInt32(tecla), UInt32(modificadores), EventHotKeyID(signature: 0x41474E44, id: 1), GetEventDispatcherTarget(), 0, &atajo)
    }
}
