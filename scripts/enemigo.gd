extends CharacterBody3D
## Estados visuales gobernados por AnimationTree. Los golpes pendientes se
## invalidan al recibir dano: no hay ataques fantasma tras morir o aturdirse.
signal murio(enemigo: Node3D)
signal vida_cambiada(actual: int, maxima: int)
@export var vida_maxima: int = 60
@export var velocidad: float = 5.2
@export var aceleracion: float = 24.0
@export var gravedad: float = 26.0
@export var distancia_golpe: float = 2.1
@export var distancia_vista: float = 28.0
@export var dano: int = 8
@export var cadencia: float = 1.9
@export var giro_suavizado: float = 10.0
@onready var modelo: Node3D = $Modelo
@onready var colision: CollisionShape3D = $Colision
@onready var arbol: AnimationTree = $AnimationTree
var anim: AnimationPlayer
var reproduccion: AnimationNodeStateMachinePlayback
var vida: int
var objetivo: Node3D
var espera: float = 0.0
var aturdido: float = 0.0
var muerto: bool = false
var empuje_externo: Vector3 = Vector3.ZERO
var _ataque_restante: float = 0.0
var _version_ataque: int = 0
var estado: StringName = &"Idle"
var navegacion: NavigationAgent3D


func _ready() -> void:
	vida = vida_maxima
	anim = $Modelo/Malla/AnimationPlayer
	for nombre in [&"Rbt_Idle", &"Rbt_Correr"]:
		anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	arbol.active = true
	reproduccion = arbol.get("parameters/playback")
	reproduccion.start(&"Idle")
	add_to_group("enemigos")
	var indicador := preload("res://escenas/VidaBotSala.tscn").instantiate()
	add_child(indicador)
	indicador.configurar(self)
	navegacion = NavigationAgent3D.new()
	navegacion.name = "Navegacion"
	navegacion.set_script(preload("res://scripts/ia/persecucion_sala.gd"))
	add_child(navegacion)


func _buscar_objetivo() -> void:
	objetivo = get_tree().get_first_node_in_group("jugador") as Node3D


func _physics_process(paso: float) -> void:
	if not is_on_floor():
		velocity.y -= gravedad * paso
	espera = maxf(0.0, espera - paso)
	aturdido = maxf(0.0, aturdido - paso)
	_ataque_restante = maxf(0.0, _ataque_restante - paso)
	if muerto:
		_frenar(paso)
		move_and_slide()
		return
	if not is_instance_valid(objetivo):
		_buscar_objetivo()
	if aturdido > 0.0 or _ataque_restante > 0.0:
		_frenar(paso)
		velocity.x += empuje_externo.x * paso * 8.0
		velocity.z += empuje_externo.z * paso * 8.0
		empuje_externo = empuje_externo.move_toward(Vector3.ZERO, 30.0 * paso)
		move_and_slide()
		return
	if not is_instance_valid(objetivo):
		_frenar(paso)
		_cambiar_estado(&"Idle")
		move_and_slide()
		return
	var hacia := objetivo.global_position - global_position
	hacia.y = 0.0
	var distancia := hacia.length()
	if distancia > distancia_vista:
		_frenar(paso)
		_cambiar_estado(&"Idle")
	elif distancia > distancia_golpe or not _alcance_despejado():
		var dir: Vector3 = navegacion.direccion(objetivo.global_position, paso)
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-giro_suavizado * paso))
		var plano := Vector3(velocity.x, 0.0, velocity.z).move_toward(dir * velocidad, aceleracion * paso)
		velocity.x = plano.x
		velocity.z = plano.z
		_cambiar_estado(&"Correr")
	else:
		_frenar(paso)
		if espera <= 0.0:
			_atacar()
		else:
			_cambiar_estado(&"Idle")
	move_and_slide()


func _frenar(paso: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, aceleracion * paso)
	velocity.z = move_toward(velocity.z, 0.0, aceleracion * paso)


func _cambiar_estado(nuevo: StringName) -> void:
	if estado == nuevo or (muerto and nuevo != &"Muerte"):
		return
	estado = nuevo
	if reproduccion != null:
		reproduccion.travel(nuevo)


func _alcance_despejado() -> bool:
	if not is_instance_valid(objetivo) or absf(objetivo.global_position.y - global_position.y) > 1.0:
		return false
	var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, objetivo.global_position + Vector3.UP, 1)
	consulta.exclude = [get_rid(), (objetivo as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


func _atacar() -> void:
	espera = cadencia
	_ataque_restante = 0.6
	_version_ataque += 1
	var version := _version_ataque
	_cambiar_estado(&"Atacar")
	await get_tree().create_timer(0.35).timeout
	if muerto or version != _version_ataque or not is_instance_valid(objetivo):
		return
	var d := objetivo.global_position - global_position
	if d.length() <= distancia_golpe + 0.7 and _alcance_despejado() and objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano, d.normalized())


func recibir_dano(cantidad: int, empuje: Vector3 = Vector3.ZERO) -> void:
	if muerto or cantidad <= 0:
		return
	vida = maxi(0, vida - cantidad)
	vida_cambiada.emit(vida, vida_maxima)
	_version_ataque += 1
	_ataque_restante = 0.0
	aturdido = 0.8
	espera = maxf(espera, 0.8)
	empuje_externo = Vector3(empuje.x, 0.0, empuje.z).normalized() * 9.0
	if vida == 0:
		_morir()
	else:
		_cambiar_estado(&"Impacto")


func _morir() -> void:
	_cambiar_estado(&"Muerte")
	muerto = true
	collision_layer = 0
	collision_mask = 1
	colision.set_deferred("disabled", true)
	murio.emit(self)
	await get_tree().create_timer(2.5).timeout
	queue_free()
