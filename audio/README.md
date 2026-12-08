# Audio del juego

- `disparo.wav`: fragmento 1.845–2.480 s de `Juego.Disparos.wav`, entregado por el usuario; normalizado y con fundidos cortos. Cada disparo usa una sola reproducción, incluso la escopeta con varios perdigones. El tono varía según el arma.
- `muerte.wav`: copia de `Juego.Muerte_cleaned.wav`, entregado por el usuario. Se reproduce una vez al morir el jugador y continúa durante la pantalla de muerte.
- `depositar_paquete.wav`: copia exacta de `AUD-20261207-WA0023_cleaned.wav`, entregado por el usuario. Se reproduce completo al depositar un paquete en cualquiera de los cuatro contenedores de la sala, tanto en entregas correctas como incorrectas. Un depósito nuevo reinicia el audio para evitar superposiciones. Reemplaza el aviso sintético de entrega correcta; las entregas incorrectas conservan también su aviso de error.
- Los otros 23 WAV son efectos originales sintetizados con `tools/generar_sonidos.gd`: pasos sobre metal y concreto, recarga, movimiento, golpes, robot apagándose, paquetes, interfaz y tres ambientes.
- Las apariciones en combate tienen avisos distintos: `aparicion_killer.wav` (gruñido electrónico), `aparicion_tirador.wav` (tres pitidos ascendentes) y `aparicion_tanque.wav` (alarma grave). Se activan una vez al registrar cada enemigo. Cada tipo usa su propio canal, sin interrupciones por disparos; las apariciones simultáneas del mismo tipo comparten el aviso mientras sigue sonando. Respetan la pausa, el volumen y la muerte del jugador.
- La recarga dura 0.88 s y sigue la animación existente; el arsenal conserva su munición ilimitada.
- Los ambientes se repiten en bucle; el límite se calcula en muestras con `get_length() * mix_rate`, independientemente de la compresión del recurso importado. El volumen de Opciones controla todo el audio; cero lo silencia. La pausa detiene ambiente y efectos del mundo, manteniendo los botones y la voz de muerte.

`escenas/SonidoMundo.tscn` contiene el módulo de audio independiente. Los scripts de jugadores y lobby lo instancian; no requiere un nuevo autoload ni cambios en los niveles. Los WAV y sus metadatos de importación van incluidos en el proyecto. Las rutas de Descargas solo se utilizan al regenerar los recursos, nunca durante el juego.

Para regenerar desde un script de herramientas de Godot: `load("res://tools/generar_sonidos.gd").new().generar()`. Esta operación reemplaza los WAV generados y requiere los dos archivos originales en las rutas indicadas por el usuario.
