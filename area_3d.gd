extends Area3D

# Zona reutilizable que convierte un clic sobre una estación 3D en una señal
# de juego. Evita que el controlador principal dependa de eventos de ratón.
signal interaccion_solicitada(zona: Area3D)


func _ready() -> void:
	input_ray_pickable = true
	input_event.connect(_on_input_event)


func _on_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		interaccion_solicitada.emit(self)
