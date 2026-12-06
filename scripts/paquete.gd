extends CharacterBody3D
class_name PaqueteDatos

## Paquete de red que viaja sobre la cinta transportadora de la Sala de Servidores.
## Puede ser recogido por el jugador (E) y depositado en la compuerta correspondiente.

signal llego_al_final(paquete: PaqueteDatos)

enum Tipo {
	DATOS = 0,
	MALWARE = 1,
	CIFRADO = 2,
	PRIORIDAD = 3,
}

enum Estado {
	EN_CINTA,
	CARGADO,
	SUELTO,
	ENTREGADO,
}

const NOMBRES_TIPO: Dictionary = {
	Tipo.DATOS: "DATOS",
	Tipo.MALWARE: "MALWARE",
	Tipo.CIFRADO: "CIFRADO",
	Tipo.PRIORIDAD: "PRIORIDAD",
}

const COLORES_TIPO: Dictionary = {
	Tipo.DATOS: Color(0.0, 0.9, 1.0, 1.0),
	Tipo.MALWARE: Color(1.0, 0.18, 0.3, 1.0),
	Tipo.CIFRADO: Color(1.0, 0.78, 0.12, 1.0),
	Tipo.PRIORIDAD: Color(0.18, 1.0, 0.48, 1.0),
}

@export var tipo: int = Tipo.DATOS
@export var limite_x_cinta: float = 5.65
@export var gravedad: float = 26.0
@export_range(0.05, 0.5) var duracion_agarre: float = 0.25
@export_range(0.05, 0.5) var duracion_suelta: float = 0.2

@onready var colision: CollisionShape3D = $Colision
@onready var zona_recogida: Area3D = $ZonaRecogida
@onready var malla: MeshInstance3D = $Malla
@onready var etiqueta: Label3D = $Etiqueta
@onready var luz: OmniLight3D = $Luz

var estado: int = Estado.EN_CINTA
var velocidad_cinta: float = 1.4
var portador: Node3D = null
var tiempo_pulso: float = 0.0
var jugadores_cercanos: Array[Node3D] = []
var _material: StandardMaterial3D
var _origen_agarre: Vector3
var _progreso_agarre: float = 1.0
var _origen_suelta: Vector3
var _destino_suelta: Vector3
var _progreso_suelta: float = 1.0


func _ready() -> void:
	add_to_group("paquetes")
	zona_recogida.body_entered.connect(_on_jugador_entro)
	zona_recogida.body_exited.connect(_on_jugador_salio)
	_aplicar_estilo()


func configurar(nuevo_tipo: int, velocidad_inicial: float, limite_x: float = 5.65) -> void:
	tipo = nuevo_tipo
	velocidad_cinta = velocidad_inicial
	limite_x_cinta = limite_x
	if is_node_ready():
		_aplicar_estilo()


func actualizar_velocidad(nueva_velocidad: float) -> void:
	velocidad_cinta = nueva_velocidad


func obtener_nombre_tipo() -> String:
	return String(NOMBRES_TIPO.get(tipo, "DATOS"))


func obtener_color_tipo() -> Color:
	return COLORES_TIPO.get(tipo, Color(0.0, 0.9, 1.0, 1.0))


func _on_jugador_entro(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group("jugador") and not jugadores_cercanos.has(cuerpo):
		jugadores_cercanos.append(cuerpo)


func _on_jugador_salio(cuerpo: Node3D) -> void:
	jugadores_cercanos.erase(cuerpo)


func puede_recoger(jugador: Node3D) -> bool:
	return estado in [Estado.EN_CINTA, Estado.SUELTO] and jugadores_cercanos.has(jugador)


func _activar_colision(activa: bool) -> void:
	# Capa 4 (bit 8): paquetes. La mascara 1 detecta el escenario.
	collision_layer = 8 if activa else 0
	collision_mask = 1 if activa else 0
	colision.set_deferred("disabled", not activa)
	velocity = Vector3.ZERO


func recoger(nuevo_portador: Node3D) -> void:
	if estado not in [Estado.EN_CINTA, Estado.SUELTO]:
		return
	_activar_colision(false)
	_origen_agarre = global_position
	_progreso_agarre = 0.0
	portador = nuevo_portador
	estado = Estado.CARGADO


func soltar(posicion_mundo: Vector3) -> void:
	_activar_colision(true)
	portador = null
	estado = Estado.SUELTO
	_origen_suelta = global_position
	_destino_suelta = posicion_mundo
	_progreso_suelta = 0.0
	rotation = Vector3.ZERO


func animar_entrega(destino: Vector3) -> void:
	if estado == Estado.ENTREGADO:
		return
	estado = Estado.ENTREGADO
	_activar_colision(false)
	zona_recogida.set_deferred("monitoring", false)
	jugadores_cercanos.clear()
	portador = null
	remove_from_group("paquetes")
	var transicion := create_tween().set_parallel()
	transicion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	transicion.tween_property(self, "global_position", destino, 0.25)
	transicion.tween_property(malla, "scale", Vector3.ZERO, 0.25)
	transicion.tween_property(etiqueta, "modulate:a", 0.0, 0.25)
	transicion.tween_property(luz, "light_energy", 0.0, 0.25)
	transicion.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	tiempo_pulso += delta
	if _material != null:
		_material.emission_energy_multiplier = 1.6 + sin(tiempo_pulso * 5.0) * 0.35

	match estado:
		Estado.EN_CINTA:
			move_and_collide(Vector3.RIGHT * velocidad_cinta * delta)
			malla.rotation.y += delta * 0.6
			if global_position.x >= limite_x_cinta:
				estado = Estado.SUELTO
				llego_al_final.emit(self)
		Estado.CARGADO:
			if portador == null or not is_instance_valid(portador):
				soltar(global_position)
				return
			var destino: Vector3 = portador.global_position + Vector3(0.0, 1.25, 0.0)
			if portador.has_method("obtener_posicion_carga"):
				destino = portador.obtener_posicion_carga()
			_progreso_agarre = minf(1.0, _progreso_agarre + delta / duracion_agarre)
			global_position = _origen_agarre.lerp(destino, smoothstep(0.0, 1.0, _progreso_agarre))
			malla.rotation.y += delta * 1.4
		Estado.SUELTO:
			if _progreso_suelta < 1.0:
				_progreso_suelta = minf(1.0, _progreso_suelta + delta / duracion_suelta)
				var destino := _origen_suelta.lerp(_destino_suelta, smoothstep(0.0, 1.0, _progreso_suelta))
				move_and_collide(destino - global_position)
			else:
				velocity.y -= gravedad * delta
				move_and_slide()
			malla.rotation.y += delta * 0.35


func _aplicar_estilo() -> void:
	var color := obtener_color_tipo()
	_material = StandardMaterial3D.new()
	_material.albedo_color = color.darkened(0.25)
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 1.6
	_material.roughness = 0.25
	_material.metallic = 0.4
	if malla != null:
		malla.material_override = _material
	if etiqueta != null:
		etiqueta.text = obtener_nombre_tipo()
		etiqueta.modulate = color.lightened(0.2)
	if luz != null:
		luz.light_color = color
