extends Node3D
## Giro exponencial independiente del framerate. El SpringArm sigue resolviendo
## las paredes; no interpolamos la camara mas alla de su colision.
@export_range(1.0, 40.0) var respuesta: float = 16.0
@export var pitch_min: float = -0.95
@export var pitch_max: float = 0.55
@onready var brazo: SpringArm3D = $Brazo
@onready var camara: Camera3D = $Brazo/Camara
@export_range(1.0, 40.0) var respuesta_seguimiento: float = 18.0
var _jugador: Node3D
var _desplazamiento: Vector3
var yaw_objetivo: float
var pitch_objetivo: float


func _ready() -> void:
	_jugador = get_parent() as Node3D
	_desplazamiento = position
	var inicial := global_transform
	top_level = true
	global_transform = inicial
	yaw_objetivo = rotation.y
	pitch_objetivo = brazo.rotation.x
	Opciones.cambiaron.connect(_aplicar_opciones)
	_aplicar_opciones()


func mirar(relativo: Vector2) -> void:
	var sensibilidad := Opciones.sensibilidad_real()
	yaw_objetivo = wrapf(yaw_objetivo - relativo.x * sensibilidad, -PI, PI)
	var signo := -1.0 if Opciones.invertir_y else 1.0
	pitch_objetivo = clampf(pitch_objetivo - relativo.y * sensibilidad * signo, pitch_min, pitch_max)


func _process(delta: float) -> void:
	var destino := _jugador.to_global(_desplazamiento)
	if global_position.distance_to(destino) > 8.0:
		global_position = destino
	else:
		global_position = global_position.lerp(destino, 1.0 - exp(-respuesta_seguimiento * delta))
	var factor := 1.0 - exp(-respuesta * delta)
	rotation.y = lerp_angle(rotation.y, yaw_objetivo, factor)
	brazo.rotation.x = lerpf(brazo.rotation.x, pitch_objetivo, factor)


func _aplicar_opciones() -> void:
	camara.fov = Opciones.fov
