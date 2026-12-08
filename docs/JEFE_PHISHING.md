# Jefe educativo: El Suplantador

Implementado y verificado en Godot **4.7.2.stable.official.ed1daf0bf**.

## Cómo probarlo

Abre `escenas/phishing/DemoPhishing.tscn` en Godot y pulsa **F6**. El encuentro aparece después de 4,5 segundos, usando el escenario oficial, el jugador FPS, sus colisiones y la pantalla de muerte. Reintentar vuelve a esta demostración.

En una partida normal, entra en **Combate** desde el menú: el jefe aparece una vez, después de eliminar todos los enemigos de la segunda oleada. Al vencerlo continúa la tercera oleada.

| Control | Acción |
| --- | --- |
| WASD / ratón | Moverse y apuntar con los controles habituales. |
| Mantener clic derecho | Ralentizar al 20 % y leer la ficha del mensaje apuntado. |
| Soltar clic derecho | Recuperar la velocidad normal. |
| 6 o rueda del ratón | Equipar el filtro antiphishing. |
| Clic izquierdo | Bloquear el mensaje al que se apunta. |
| Escape | Pausar; se restaura la escala temporal mientras está pausado. |

El clic derecho conserva los ataques secundarios habituales fuera de este encuentro. El filtro reutiliza el modelo y el agarre de la pistola, con nombre, icono de escudo y haz propios; es una herramienta específica, sin daño contra enemigos convencionales. Al derrotar al jefe se vuelve automáticamente al arma anterior.

## Reglas del encuentro

- Cuatro drones con aspecto idéntico flotan sobre la arena. Uno porta el enlace malicioso y tres contienen destinos legítimos dentro del contexto del ejercicio.
- La barra empieza con **400 puntos**. Cada bloqueo correcto con el filtro resta **100**.
- Después de cada acierto no final, las cuatro copias intercambian puestos por trayectorias aéreas; también cambia cuál contiene el mensaje malicioso. Durante la mezcla no aceptan impactos ni permiten inspeccionar una ficha antigua.
- Una ráfaga o impactos simultáneos cuentan como un solo acierto. Las armas normales y el cuchillo lanzado no evitan la identificación.
- Bloquear un mensaje legítimo penaliza con **8 de vida**, con protección frente a penalizaciones repetidas por un mismo impacto. Usar el arma incorrecta muestra una indicación para cambiar al filtro.
- Cada decisión recibe una explicación. Derrotar al jefe entrega **100 créditos una sola vez** y permite continuar las oleadas.
- El encuentro reserva un intervalo para leer: no genera enemigos comunes mientras está activo. El daño de este desafío procede de las decisiones incorrectas.

## Contenido educativo

El dominio autorizado se muestra expresamente como `empresa.example`. Las cuatro rondas se presentan en orden aleatorio y trabajan estos engaños:

| Ejemplo ficticio | Qué debe identificar el jugador |
| --- | --- |
| `https://empresa.example.validar-cuenta.test/acceso` | El destino pertenece a `validar-cuenta.test`; la marca se usa como subdominio engañoso. |
| `https://ernpresa.example/perfil` | `rn` imita visualmente la letra `m`. |
| `https://empresa.example@revision.test/aviso` | El destino aparece después de `@`: `revision.test`. |
| `https://documentos.test/empresa.example/informe` | La marca está en la ruta, no en el dominio de destino. |

Los nombres mostrados, asuntos y colores no delatan la respuesta. El panel recuerda que **HTTPS no demuestra la legitimidad de un sitio**. Todos los enlaces usan dominios reservados `.example` o `.test` y se muestran como texto; el juego no los abre ni hace solicitudes de red.

## Implementación

| Archivo | Responsabilidad |
| --- | --- |
| `scripts/phishing/jefe_phishing.gd` | Integridad, decisiones, mezcla, cambio de mensajes, victoria y cancelación. |
| `scripts/phishing/copia_phishing.gd` | Oscilación aérea, orientación hacia la cámara y recepción de defensas en el Area3D. |
| `scripts/phishing/inspector_phishing.gd` | Raycast, panel legible, señales de interfaz y ciclo de vida de la cámara lenta. |
| `scripts/phishing/mensajes_phishing.gd` | Casos ficticios, destinos legítimos y explicaciones. |
| `scripts/oleadas.gd` | Inserción del encuentro y continuación del combate. |
| `scripts/armas/arsenal.gd` / `datos_arma.gd` | Filtro en la sexta ranura y tipo de defensa explícito para validar impactos. |

Las escenas `CopiaPhishing.tscn`, `JefePhishing.tscn` y `DemoPhishing.tscn` son independientes. Se generan con la API de Godot mediante `tests/generar_phishing.gd`. No se modifican `project.godot`, los modelos GLB ni las escenas oficiales de los compañeros.

Cada copia contiene un `Area3D` con `CollisionShape3D` esférico en la capa de enemigos. Los rayos de inspección y disparo consideran mundo y enemigos: una pared impide leer o alcanzar un mensaje. El movimiento flotante usa `_process(delta)` y la mezcla un `Tween`, sin gravedad ni locomoción terrestre.

El inspector utiliza `PROCESS_MODE_ALWAYS` para restaurar `Engine.time_scale` incluso al pausar. Recupera la escala anterior al soltar, acertar, perder el foco, morir, terminar o abandonar la escena. Los avisos educativos utilizan tiempo real. Las señales de vida y victoria actualizan la barra, desbloquean el director y evitan recompensas duplicadas.

## Verificación y capturas

- **43 comprobaciones del nuevo encuentro**, ejecutadas con ventana para verificar la captura del ratón y la inspección: 0 fallos.
- **138 comprobaciones de regresión** de bots, jefe malware y economía: 0 fallos.
- **13 comprobaciones de integración** de la arena de Richard: 0 fallos.
- Importación/validación del proyecto y revisión visual de las capturas en el motor.

Comandos desde la carpeta del proyecto (sustituye `godot` por tu ejecutable 4.7.2):

```powershell
godot --path . --script res://tests/probar_phishing.gd --fixed-fps 60
godot --headless --path . --script res://tests/probar_richard_v2.gd --fixed-fps 60
godot --headless --path . --script res://tests/probar_integracion_richard.gd --fixed-fps 60
godot --path . --script res://tests/capturar_phishing.gd --resolution 1600x900
```

La primera prueba requiere ventana, porque `--headless` no captura el ratón. Las siguientes imágenes son capturas reales de una demostración controlada y reproducible, no resultados de una evaluación con estudiantes.

### Copias flotantes y barra de vida

![Cuatro mensajes flotantes y filtro equipado](evidencias_phishing/01_copias_flotantes.png)

### Inspección con cámara lenta

![Lectura del dominio engañoso al apuntar](evidencias_phishing/02_inspeccion_enlace.png)

### Acierto y mezcla

![Integridad reducida y explicación del enlace](evidencias_phishing/03_acierto_y_mezcla.png)

### Victoria

![Amenaza neutralizada y recompensa](evidencias_phishing/04_amenaza_neutralizada.png)
