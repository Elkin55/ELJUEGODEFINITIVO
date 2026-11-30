extends Area3D

## El cuchillo lanzado: vuela recto, hace critico en la cabeza, se clava
## y vuelve solo al arsenal pasado un momento.

@export var velocidad := 42.0
@export var vida_util := 4.0

var direccion := Vector3.FORWARD
var dano := 70
var critico := 2.5
var arsenal: Node = null
var clavado := false
var giro := 0.0


func lanzar(dir: Vector3, d: int, c: float, origen: Node) -> void:
	direccion = dir.normalized()
	dano = d
	critico = c
	arsenal = origen
	look_at(global_position + direccion, Vector3.UP)


func _ready() -> void:
	body_entered.connect(_on_choque)
	area_entered.connect(_on_choque)
	await get_tree().create_timer(vida_util).timeout
	_volver()


func _physics_process(p: float) -> void:
	if clavado:
		return
	global_position += direccion * velocidad * p
	giro += p * 22.0
	$Malla.rotation.z = giro


func _on_choque(cuerpo: Node) -> void:
	if clavado:
		return
	if cuerpo.is_in_group("jugador"):
		return
	clavado = true
	var objetivo := cuerpo
	var final := dano
	if cuerpo.is_in_group("cabeza"):
		objetivo = cuerpo.get_parent()
		final = int(dano * critico)
	if objetivo != null and objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(final, direccion * 4.0)
	await get_tree().create_timer(0.8).timeout
	_volver()


func _volver() -> void:
	if arsenal != null and is_instance_valid(arsenal):
		arsenal.cuchillo_recuperado()
	if is_inside_tree():
		queue_free()
