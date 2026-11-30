extends Area3D

## Bola de energia que lanzan los enemigos de rango.
##
## Va despacio a proposito: se puede esquivar, y sobre todo se puede
## devolver con el parry del cuchillo, que es de donde sale la mitad de
## la gracia del combate.

@export var velocidad := 16.0
@export var vida_util := 6.0

var direccion := Vector3.FORWARD
var dano := 10
var devuelta := false
var autor: Node3D


func lanzar(dir: Vector3, d: int, quien: Node3D = null) -> void:
	direccion = dir.normalized()
	dano = d
	autor = quien


func _ready() -> void:
	add_to_group("proyectiles")
	body_entered.connect(_on_choque)
	await get_tree().create_timer(vida_util).timeout
	if is_inside_tree():
		queue_free()


func _physics_process(p: float) -> void:
	global_position += direccion * velocidad * p


func _on_choque(cuerpo: Node) -> void:
	if cuerpo == autor:
		return
	if cuerpo.is_in_group("jugador"):
		if devuelta:
			return
		# Parry: si el jugador tiene la ventana abierta, la bola se da la
		# vuelta, acelera y vuelve con el doble de dano.
		var arsenal := cuerpo.find_child("Arsenal", true, false)
		if arsenal != null and arsenal.has_method("esta_en_parry") \
				and arsenal.esta_en_parry():
			_devolver()
			return
		if cuerpo.has_method("recibir_dano"):
			cuerpo.recibir_dano(dano, direccion)
		queue_free()
		return

	if devuelta and cuerpo.is_in_group("enemigos") and cuerpo.has_method("recibir_dano"):
		cuerpo.recibir_dano(dano * 2, direccion * 6.0)
		queue_free()
		return

	if not cuerpo.is_in_group("enemigos"):
		queue_free()   # pared o suelo


func _devolver() -> void:
	devuelta = true
	direccion = -direccion
	velocidad *= 2.2
	var malla := get_node_or_null("Malla") as MeshInstance3D
	if malla != null and malla.get_active_material(0) != null:
		var m: StandardMaterial3D = malla.get_active_material(0).duplicate()
		m.albedo_color = Color(0.3, 1.0, 0.9)
		m.emission = Color(0.2, 1.0, 0.85)
		malla.material_override = m
	var luz := get_node_or_null("Luz") as OmniLight3D
	if luz != null:
		luz.light_color = Color(0.3, 1.0, 0.9)
