extends NavigationAgent3D

var _recalculo := 0.0
var _destino := Vector3.INF
var _posicion := Vector3.INF
var _atasco := 0.0

func _ready() -> void:
	radius = 0.44
	height = 1.85
	max_speed = get_parent().velocidad
	path_desired_distance = 0.12
	target_desired_distance = 0.65
	path_max_distance = 1.5

func direccion(destino: Vector3, delta: float) -> Vector3:
	var bot := get_parent() as Node3D
	var navegacion := get_tree().get_first_node_in_group("navegacion_sala")
	var directo := destino - bot.global_position
	directo.y = 0.0
	if navegacion == null:
		return directo.normalized()
	if not navegacion.lista:
		return Vector3.ZERO
	_recalculo -= delta
	if _posicion.is_finite() and bot.global_position.distance_to(_posicion) < 0.01:
		_atasco += delta
	else:
		_atasco = 0.0
	_posicion = bot.global_position
	if _recalculo <= 0.0 and (destino.distance_to(_destino) > 0.4 or _atasco > 0.7):
		target_position = destino
		_destino = destino
		_recalculo = 0.3
		_atasco = 0.0
	var siguiente := get_next_path_position()
	if is_navigation_finished():
		return Vector3.ZERO
	var hacia := siguiente - bot.global_position
	hacia.y = 0.0
	return hacia.normalized()
