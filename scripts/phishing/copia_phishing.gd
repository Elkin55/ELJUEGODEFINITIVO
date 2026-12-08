extends Area3D
## Hitbox de un mensaje flotante. No recibe gravedad ni daño convencional.
var encuentro: Node3D
var indice := 0
var ficha: Dictionary = {}
var fase := 0.0
var inspeccionada := false

@onready var visual: Node3D = $Visual
@onready var etiqueta: Label3D = $Visual/Etiqueta
@onready var aro: MeshInstance3D = $Visual/Aro


func _ready() -> void:
	add_to_group("copia_phishing")
	etiqueta.text = "MENSAJE %02d" % (indice + 1)


func _process(delta: float) -> void:
	fase += delta
	visual.position.y = sin(fase * 1.6 + indice * 1.7) * 0.16
	visual.rotation.z = sin(fase + indice) * 0.045
	aro.rotation.y += delta * 0.65
	var camara := get_viewport().get_camera_3d()
	if camara != null:
		var hacia := camara.global_position
		hacia.y = global_position.y
		if global_position.distance_squared_to(hacia) > 0.01:
			look_at(hacia, Vector3.UP, true)


func recibir_defensa(defensa: StringName) -> int:
	# 0: rechazado; 1: acierto; 2: jefe neutralizado. Permite feedback veraz.
	if is_instance_valid(encuentro):
		return encuentro.resolver_disparo(indice, defensa)
	return 0


func recibir_dano(_dano: int, _empuje: Vector3 = Vector3.ZERO) -> void:
	# Incluye cuchillos lanzados: ningún ataque genérico salta la mecánica.
	recibir_defensa(&"")


func resaltar(activa: bool) -> void:
	if inspeccionada == activa:
		return
	inspeccionada = activa
	etiqueta.modulate = Color(0.95, 0.81, 0.53) if activa else Color(0.81, 0.88, 0.92)
