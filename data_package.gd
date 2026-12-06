extends Node3D

# Paquete de datos: avanza por la cinta, se adjunta visualmente al operador y
# finalmente se deposita en cuarentena. Cada transición notifica por señal.
signal solicitud_recoger
signal estado_cambiado(nuevo_estado: String)

enum Estado { ENTRANTE, TRANSPORTADO, CUARENTENA }

@export var velocidad_cinta := 18.0
@export var inicio_cinta := Vector3(40.0, 161.0, 202.0)
@export var fin_cinta := Vector3(138.0, 161.0, 202.0)
@export var distancia_recogida := 55.0

var estado_actual := Estado.ENTRANTE
var operador: Node3D
var tiempo_en_cuarentena := 0.0

@onready var area_seleccion: Area3D = $Area3D


func _ready() -> void:
	area_seleccion.input_ray_pickable = true
	area_seleccion.input_event.connect(_on_input_event)
	reiniciar_ruta()


func _process(delta: float) -> void:
	match estado_actual:
		Estado.ENTRANTE:
			global_position = global_position.move_toward(fin_cinta, velocidad_cinta * delta)
			if global_position.distance_to(fin_cinta) < 0.2:
				reiniciar_ruta()
		Estado.TRANSPORTADO:
			if is_instance_valid(operador):
				# Transformación del objeto: el paquete se mantiene flotando junto al operador.
				global_position = operador.global_position + Vector3(0.0, 18.0, 0.0)
		Estado.CUARENTENA:
			tiempo_en_cuarentena += delta
			if tiempo_en_cuarentena >= 2.0:
				reiniciar_ruta()


func _on_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		solicitud_recoger.emit()


func puede_ser_recogido_por(jugador: Node3D) -> bool:
	return estado_actual == Estado.ENTRANTE and jugador.global_position.distance_to(global_position) <= distancia_recogida


func esta_siendo_transportado_por(jugador: Node3D) -> bool:
	return estado_actual == Estado.TRANSPORTADO and operador == jugador


func recoger(jugador: Node3D) -> void:
	operador = jugador
	estado_actual = Estado.TRANSPORTADO
	estado_cambiado.emit("transportado")


func enviar_a_cuarentena(destino: Vector3) -> void:
	operador = null
	global_position = destino
	estado_actual = Estado.CUARENTENA
	tiempo_en_cuarentena = 0.0
	estado_cambiado.emit("cuarentena")


func configurar_ruta(nuevo_inicio: Vector3, nuevo_fin: Vector3) -> void:
	inicio_cinta = nuevo_inicio
	fin_cinta = nuevo_fin
	reiniciar_ruta()


func reiniciar_ruta() -> void:
	operador = null
	global_position = inicio_cinta
	estado_actual = Estado.ENTRANTE
	tiempo_en_cuarentena = 0.0
	estado_cambiado.emit("entrante")
