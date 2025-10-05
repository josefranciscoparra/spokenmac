# Instrucciones para compilar y ejecutar PushToTalkToggle

## ✅ Ya completado

1. ✓ Whisper.cpp instalado en `~/bin/whisper-cli`
2. ✓ Modelo descargado en `~/Modelos/ggml-small.bin`
3. ✓ Todos los archivos Swift creados

## 📝 Pasos siguientes

### 1. Abrir el proyecto en Xcode

Abre una terminal y ejecuta:

```bash
cd /Users/josefranciscoparrafernandez/Proyectos/spokenlymio/PushToTalkToggle
open Package.swift
```

Esto abrirá el proyecto en Xcode.

### 2. Configurar el proyecto en Xcode

Una vez abierto Xcode:

1. **Selecciona el esquema**: En la parte superior, asegúrate de que "PushToTalkToggle" esté seleccionado como esquema
2. **Selecciona "My Mac" como destino**: Al lado del esquema
3. **Configura el Info.plist**:
   - Click en el proyecto (icono azul) en el navegador izquierdo
   - Selecciona el target "PushToTalkToggle"
   - Ve a la pestaña "Info"
   - En "Custom macOS Application Target Properties":
     - Click en el botón "+" para añadir una nueva propiedad
     - Escribe: `Privacy - Microphone Usage Description`
     - Valor: `Necesitamos el micrófono para transcribir tu voz en local.`

### 3. Compilar y ejecutar

1. Presiona **⌘R** o click en el botón ▶️ (Run) en la esquina superior izquierda
2. La primera vez te pedirá permisos de **Micrófono** → Acepta

### 4. Configurar permisos de Accesibilidad

Para que la app pueda:
- Escuchar la hotkey global (⌘⌥Space)
- Simular ⌘V para pegar texto

Debes activar permisos de Accesibilidad:

1. Ve a **Preferencias del Sistema → Privacidad y seguridad → Accesibilidad**
2. Click en el candado 🔒 para desbloquear (introduce tu contraseña)
3. Click en el botón **+** y añade la app **PushToTalkToggle**
4. Marca el checkbox para activarla

### 5. Uso de la aplicación

1. Abre la app PushToTalkToggle
2. Verifica que las rutas sean correctas:
   - **Binario Whisper**: `/Users/josefranciscoparrafernandez/bin/whisper-cli`
   - **Modelo GGUF**: `/Users/josefranciscoparrafernandez/Modelos/ggml-small.bin`
   - **Idioma**: `es` (español)
3. Pon el cursor en cualquier campo de texto de otra aplicación
4. Pulsa **⌘⌥Space** → Empieza a grabar (escucharás un beep)
5. Habla lo que quieras dictar
6. Vuelve a pulsar **⌘⌥Space** → Para, transcribe y pega el texto

## 🔧 Troubleshooting

### "No se encontró el binario"
Verifica la ruta en la app. Debe ser: `/Users/josefranciscoparrafernandez/bin/whisper-cli`

### "No se encontró el modelo"
Verifica la ruta en la app. Debe ser: `/Users/josefranciscoparrafernandez/Modelos/ggml-small.bin`

### No pega el texto
Asegúrate de haber añadido la app a **Accesibilidad** en Preferencias del Sistema

### La hotkey no funciona
Asegúrate de haber añadido la app a **Accesibilidad** en Preferencias del Sistema

### Salida vacía o sin texto
- Graba al menos 2-3 segundos
- Prueba cambiar el idioma a `auto` para autodetección
- Revisa que el micrófono esté funcionando correctamente

## 📦 Estructura del proyecto

```
PushToTalkToggle/
├── Package.swift                    # Configuración del paquete Swift
├── INSTRUCCIONES.md                 # Este archivo
└── PushToTalkToggle/
    ├── PushToTalkToggleApp.swift    # Punto de entrada
    ├── ContentView.swift            # Interfaz y lógica principal
    ├── HotkeyGlobal.swift           # Manejo de hotkey global
    ├── Recorder.swift               # Grabación de audio
    ├── Transcriber.swift            # Ejecución de whisper.cpp
    ├── Paster.swift                 # Simulación de ⌘V
    └── Info.plist                   # Permisos
```

## 🎯 Próximos pasos opcionales

- Cambiar la hotkey a otra combinación modificando `HotkeyGlobal.swift:194-195`
- Usar un modelo más grande (`medium`) para mayor precisión
- Añadir post-procesamiento del texto (puntuación automática)
- Configurar la app para que se inicie al arrancar macOS

¡Disfruta de tu dictado por voz 100% local y offline! 🎤
