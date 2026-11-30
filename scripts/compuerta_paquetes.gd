extends Node3D
class_name CompuertaPaquetes

## Compuerta de clasificacion de paquetes en la Sala de Servidores.
## Detecta al jugador cuando entra con un paquete cargado y valida si corresponde
## al tipo aceptado por esta compuerta.

signal paquete_entregado(compuerta: CompuertaPaquetes, paquete: Node, correcto: bool, creditos_base: int)

@export var tipo_aceptado: int = 0
@export var nombre_compuerta: String = "DATOS"
@export var color_compuerta: Color = Color(0.0, 0.9, 1.0, 1.0)
@export var creditos_base: int = 25
@export var tamano_zona: Vector3 = Vector3(2.4, 2.2, 2.4)
@export var mostrar_arco: bool = true

@onready var zona_entrega: Area3D = $ZonaEntrega
@onready var forma_zona: CollisionShape3D = $ZonaEntrega/Forma
@onready var plataforma: MeshInstance3D = $Plataforma
@onready var arco: Node3D = $Arco
@onready var etiqueta: Label3D = $Etiqueta
@onready var luz: OmniLight3D = $Luz

var _mat_plataforma: StandardMaterial3D
var _mat_arco: StandardMaterial3D
var _pulso_feedback: float = 0.0
var _color_feedback: Color = Color.WHITE


func _ready() -> void:
	add_to_group("compuertas")
	_configurar_visual()
	zona_entrega.body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _pulso_feedback > 0.0:
		_pulso_feedback = maxf(0.0, _pulso_feedback - delta * 2.4)
		var color_actual := color_compuerta.lerp(_color_feedback, _pulso_feedback)
		if _mat_plataforma != null:
			_mat_plataforma.emission = color_actual
			_mat_plataforma.emission_energy_multiplier = 1.4 + _pulso_feedback * 2.8
		if _mat_arco != null:
			_mat_arco.emission = color_actual
			_mat_arco.emission_energy_multiplier = 1.2 + _pulso_feedback * 2.5
		if luz != null:
			luz.light_color = color_actual
			luz.light_energy = 1.6 + _pulso_feedback * 3.0


func _configurar_visual() -> void:
	var caja := BoxShape3D.new()
	caja.size = tamano_zona
	forma_zona.shape = caja
	forma_zona.position = Vector3(0.0, tamano_zona.y * 0.5, 0.0)

	_mat_plataforma = StandardMaterial3D.new()
	_mat_plataforma.albedo_color = color_compuerta.darkened(0.55)
	_mat_plataforma.emission_enabled = true
	_mat_plataforma.emission = color_compuerta
	_mat_plataforma.emission_energy_multiplier = 1.4
	_mat_plataforma.roughness = 0.35
	plataforma.material_override = _mat_plataforma

	_mat_arco = StandardMaterial3D.new()
	_mat_arco.albedo_color = Color(0.08, 0.1, 0.14, 1.0)
	_mat_arco.emission_enabled = true
	_mat_arco.emission = color_compuerta
	_mat_arco.emission_energy_multiplier = 1.2
	_mat_arco.metallic = 0.6
	_mat_arco.roughness = 0.3
	arco.visible = mostrar_arco
	for hijo in arco.get_children():
		if hijo is MeshInstance3D:
			hijo.material_override = _mat_arco

	etiqueta.text = "COMPUERTA\n%s" % nombre_compuerta
	etiqueta.modulate = color_compuerta.lightened(0.25)
	luz.light_color = color_compuerta


func _on_body_entered(cuerpo: Node3D) -> void:
	if not cuerpo.is_in_group("jugador"):
		return
	intentar_entregar_desde(cuerpo)


func intentar_entregar_desde(jugador: Node) -> bool:
	if not jugador.has_method("entregar_paquete_cargado"):
		return false
	var paquete: Node = jugador.entregar_paquete_cargado()
	if paquete == null:
		return false
	var correcto: bool = int(paquete.get("tipo")) == tipo_aceptado
	_disparar_feedback(correcto)
	paquete_entregado.emit(self, paquete, correcto, creditos_base)
	return true


func _disparar_feedback(correcto: bool) -> void:
	_pulso_feedback = 1.0
	_color_feedback = Color(0.25, 1.0, 0.45, 1.0) if correcto else Color(1.0, 0.15, 0.15, 1.0)
