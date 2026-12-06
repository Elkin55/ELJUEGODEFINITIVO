# 2.2 Programación de ciclos de vida, movimiento y damseñales

## Propósito de la implementación

El prototipo representa una tarea de ciberseguridad dentro de un servidor físico. Un paquete malicioso sale del rack de entrada, avanza por la cinta transportadora y debe ser recogido por el operador antes de ser depositado en el hueco de cuarentena marcado en amarillo.

Esta implementación demuestra los tres elementos solicitados en el punto 2.2:

1. Uso de los ciclos de vida `_ready()`, `_input(event)` y `_process(delta)`.
2. Movimiento del jugador y transformación del paquete de datos.
3. Comunicación entre nodos mediante señales de Godot.

## Nodos involucrados

| Nodo | Función dentro del prototipo |
| --- | --- |
| `Node3D` | Controlador principal de la ronda. Coordina al jugador, paquete y cuarentena. |
| `Personaje` | Operador controlado por teclado. Usa `player_controller.gd`. |
| `PaqueteDatos` | Caja roja que sale del servidor y recorre la cinta. Usa `data_package.gd`. |
| `ZonaCuarentena` | `Area3D` invisible situada sobre el hueco negro de borde amarillo. Recibe clics y emite una señal. |
| `Escenario_FirewallFisico` | Escenario principal; sirve como referencia para mantener los objetos alineados cuando el mapa cambia de posición. |

## 1. `_ready()`: inicialización y conexiones

En `node_3d.gd`, `_ready()` se ejecuta una sola vez cuando todos los nodos hijos ya existen. Primero alinea personajes, ruta del paquete y zona de cuarentena respecto del escenario. Después conecta las señales del paquete y de la zona interactiva.

```gdscript
func _ready() -> void:
	_alinear_elementos_con_escenario()
	paquete.solicitud_recoger.connect(_on_solicitud_recoger)
	paquete.estado_cambiado.connect(_on_estado_paquete_cambiado)
	zona_cuarentena.interaccion_solicitada.connect(_on_interaccion_cuarentena)
```

La función `_alinear_elementos_con_escenario()` calcula el nivel del piso desde el propio modelo importado. Por eso, si el grupo mueve el escenario en el editor, los personajes, la cinta y el hueco siguen funcionando en la posición correcta.

## 2. `_input(event)`: interacción puntual

`_input(event)` detecta la tecla `E`. Su objetivo no es mover al jugador, sino iniciar una acción única: recoger un paquete cercano o desechar el paquete que ya está siendo transportado.

```gdscript
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_intentar_interaccion()
```

La misma interacción se puede activar con el clic izquierdo sobre el paquete o sobre el hueco de cuarentena. Para ello se usan nodos `Area3D` con colisionadores.

## 3. `_process(delta)`: movimiento independiente de FPS

El controlador del operador lee `WASD` y las flechas cada cuadro. El vector de dirección se multiplica por `velocidad_movimiento * delta`; así el desplazamiento depende del tiempo transcurrido y no de la cantidad de cuadros por segundo.

```gdscript
var direccion := Vector3(entrada.x, 0.0, entrada.y)
if direccion != Vector3.ZERO:
	global_position += direccion * velocidad_movimiento * delta
	look_at(global_position + direccion, Vector3.UP, true)
```

El paquete también usa `_process(delta)`. Mientras está en la cinta, avanza con `move_toward()`. Cuando el jugador lo recoge, actualiza su posición para acompañar al operador. Si llega a cuarentena, espera dos segundos y luego reinicia la ruta desde el servidor.

```gdscript
match estado_actual:
	Estado.ENTRANTE:
		global_position = global_position.move_toward(fin_cinta, velocidad_cinta * delta)
	Estado.TRANSPORTADO:
		global_position = operador.global_position + Vector3(0.0, 18.0, 0.0)
```

## 4. Señales y eventos

El sistema utiliza señales para que cada nodo comunique un evento sin depender directamente de la lógica completa de los otros nodos.

```text
PaqueteDatos ── solicitud_recoger ──> Node3D ──> recoger(jugador)
ZonaCuarentena ── interaccion_solicitada ──> Node3D ──> enviar_a_cuarentena()
PaqueteDatos ── estado_cambiado ──> Node3D ──> actualizar mensaje en pantalla
```

La zona de cuarentena utiliza la señal integrada `input_event` de `Area3D`. El script `area_3d.gd` la transforma en la señal propia `interaccion_solicitada`:

```gdscript
signal interaccion_solicitada(zona: Area3D)

func _on_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		interaccion_solicitada.emit(self)
```

Este diseño separa responsabilidades: el `Area3D` detecta el clic, el paquete administra su estado y el nodo principal decide qué debe ocurrir en la ronda.

## 5. Animaciones asociadas al estado

`player_controller.gd` actualiza las animaciones según el movimiento y si el jugador transporta un paquete:

- Sin moverse: `Idle`.
- Caminando: `Correr`.
- Al recoger o transportar: `Agarrar`, `CargarIdle` y `CorrerCargando` cuando esas animaciones están disponibles.
- Al soltar en cuarentena: `Soltar` o regreso a `Idle`.

Antes de reproducir una animación, el código verifica que exista con `has_animation()`. Esto evita errores si el modelo importado cambia o una animación no está disponible.

## Secuencia para demostrar el funcionamiento

1. Ejecutar `node_3d.tscn` con `F6`.
2. Mostrar el paquete rojo saliendo del servidor y recorriendo la cinta.
3. Mover al personaje con `WASD` o flechas.
4. Recoger el paquete con `E` cuando el jugador esté cerca.
5. Llevarlo al hueco amarillo y presionar `E` para enviarlo a cuarentena.
6. Mostrar el mensaje de amenaza neutralizada y la llegada del siguiente paquete.

## Archivos de evidencia

- `node_3d.gd`: inicialización, `_input(event)`, conexión de señales y lógica de cuarentena.
- `player_controller.gd`: movimiento del operador con `delta` y animaciones.
- `data_package.gd`: estados y transformación del paquete de datos.
- `area_3d.gd`: emisión de la señal desde la zona interactiva.
- `node_3d.tscn`: nodos `PaqueteDatos` y `ZonaCuarentena` dentro de la escena.
