# Validacion de pantallas de resultado

Las capturas 01_sala.png, 02_arena_derrota.png y 03_arena_victoria.png se obtuvieron ejecutando las escenas oficiales y activando sus eventos de resultado de forma controlada. Permiten revisar la interfaz; sus cifras no representan una partida completa jugada despues del rediseño.

El script tests/probar_resultados.gd comprueba estadisticas, ingresos separados del saldo, congelacion inmediata, bloqueo de pausa, reinicios y regreso al menu. Resultado: 23 comprobaciones, 0 fallos; ver pruebas.log.

Tambien se comprobaron las acciones con raton, R, Escape y navegacion de teclado en el juego. El aviso de UID de la textura de arms_rig.glb ya existia antes de estos cambios.
