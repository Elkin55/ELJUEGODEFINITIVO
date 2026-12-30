# Audio del juego

- `disparo.wav`: fragmento 1.845–2.480 s de `Juego.Disparos.wav`, entregado por el usuario; normalizado y con fundidos cortos. Cada disparo usa una sola reproducción, incluso la escopeta con varios perdigones. El tono varía según el arma: pistola 1.05, escopeta 0.65 y ametralladora (slot 5) 1.22. El módulo de audio aplica el tono grave de escopeta sin cambiar el arsenal.
- `muerte.wav`: copia de `Juego.Muerte_cleaned.wav`, entregado por el usuario. Se reproduce una vez al morir el jugador y continúa durante la pantalla de muerte.
- `depositar_paquete.wav`: un solo beep, recortado del intervalo 0.515–1.020 s de `AUD-20261207-WA0023_cleaned.wav`, entregado por el usuario. Se reproduce una vez al depositar un paquete en cualquiera de los cuatro contenedores, tanto en entregas correctas como incorrectas. Un depósito nuevo reinicia el audio para evitar superposiciones; las entregas incorrectas conservan su aviso de error.
- `puniete.wav`: un solo puñetazo del intervalo 0.985–1.205 s de `C:\Users\a\Downloads\puniete.ogg`. Sustituye el golpe sintético del jugador en ambos modos y se activa una vez por ataque ejecutado.
- `cuchillo.wav`: un solo cuchillazo del intervalo 3.270–3.460 s de `C:\Users\a\Downloads\cuchillo.ogg`. Se activa al atacar o lanzar el cuchillo en la zona de combate.
- El puñetazo conserva el recorte original como capa principal y añade un golpe grave descendente de 105 Hz y una resonancia breve de 230 Hz. El cuchillo conserva su recorte como capa principal, con un refuerzo al 82 % de tono y resonancias metálicas breves de 2450 y 3910 Hz. Ambos usan saturación suave, sin ecos ni golpes adicionales.
- Los tres recortes tienen fundidos de 4 ms; los golpes están normalizados a un pico de 0.85. Los OGG originales contienen Opus y se convirtieron a WAV PCM mono de 16 bits para Godot. No se reproducen las grabaciones completas ni se cargan archivos de Descargas durante el juego.
- Los otros 23 WAV son efectos originales sintetizados con `tools/generar_sonidos.gd`: pasos sobre metal y concreto, recarga, movimiento, golpes, robot apagándose, paquetes, interfaz y tres ambientes.
- Las apariciones en combate tienen avisos distintos: `aparicion_killer.wav` (gruñido electrónico), `aparicion_tirador.wav` (tres pitidos ascendentes) y `aparicion_tanque.wav` (alarma grave). Se activan una vez al registrar cada enemigo. Cada tipo usa su propio canal, sin interrupciones por disparos; las apariciones simultáneas del mismo tipo comparten el aviso mientras sigue sonando. Respetan la pausa, el volumen y la muerte del jugador.
- `explosion.wav`, `explosion_final.wav` y `alarma_caida.wav` son sintéticos y los genera `tools/sonidos_caida.py`. Solo los usa la animación de derrota de la zona 01 (`scripts/filtro/caida_filtro.gd`).
- La recarga dura 0.88 s y sigue la animación existente; el arsenal conserva su munición ilimitada.
- Los ambientes se repiten en bucle; el límite se calcula en muestras con `get_length() * mix_rate`, independientemente de la compresión del recurso importado. El volumen de Opciones controla todo el audio; cero lo silencia. La pausa detiene ambiente y efectos del mundo, manteniendo los botones y la voz de muerte.

`escenas/SonidoMundo.tscn` contiene el módulo de audio independiente. Los scripts de jugadores y lobby lo instancian; no requiere un nuevo autoload ni cambios en los niveles. Los WAV y sus metadatos de importación van incluidos en el proyecto. Las rutas de Descargas solo se utilizan al regenerar los recursos, nunca durante el juego.

La escena `tests/PruebaAudioAccionesCinta.tscn` comprueba las entregas, las penalizaciones eléctricas y una reproducción por ataque. Ejecutarla con ventana: la prueba de clic sostenido requiere que Godot capture el ratón.

Para regenerar desde un script de herramientas de Godot: `load("res://tools/generar_sonidos.gd").new().generar()`. Esta operación reemplaza los WAV generados y requiere los dos archivos originales en las rutas indicadas por el usuario.
