extends CharacterBody3D

## Enemigo basico: te busca, se detiene a distancia de golpe y ataca.
## Al morir se desploma y desaparece.

signal murio(enemigo: Node3D)

@export var vida_maxima := 60
@export var velocidad := 5.2
@export var aceleracion := 24.0
@export var gravedad := 26.0
@export var distancia_golpe := 2.1
@export var distancia_vista := 28.0
@export var dano := 8
@export var cadencia := 1.9
@export var giro_suavizado := 10.0

@onready var modelo: Node3D = $Modelo
@onready var colision: CollisionShape3D = $Colision

var anim: AnimationPlayer
var vida: int
var objetivo: Node3D
var espera := 0.0
var aturdido := 0.0
var muerto := false
var empuje_externo := Vector3.ZERO


func _ready() -> void:
	vida = vida_maxima
	anim = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	add_to_group("enemigos")
	_reproducir("Rbt_Idle")
	await get_tree().process_frame
	_buscar_objetivo()


func _buscar_objetivo() -> void:
	var jugadores := get_tree().get_nodes_in_group("jugador")
	if jugadores.size() > 0:
		objetivo = jugadores[0]


func _physics_process(paso: float) -> void:
	if muerto:
		velocity = velocity.move_toward(Vector3.ZERO, 40.0 * paso)
		if not is_on_floor():
			velocity.y -= gravedad * paso
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y -= gravedad * paso

	espera = maxf(0.0, espera - paso)
	aturdido = maxf(0.0, aturdido - paso)

	if empuje_externo.length() > 0.05:
		velocity.x = empuje_externo.x
		velocity.z = empuje_externo.z
		empuje_externo = empuje_externo.move_toward(Vector3.ZERO, 30.0 * paso)
		move_and_slide()
		return

	if objetivo == null:
		_buscar_objetivo()
		move_and_slide()
		return

	var hacia := objetivo.global_position - global_position
	hacia.y = 0.0
	var distancia := hacia.length()

	if aturdido > 0.0 or distancia > distancia_vista:
		velocity.x = move_toward(velocity.x, 0.0, aceleracion * paso)
		velocity.z = move_toward(velocity.z, 0.0, aceleracion * paso)
		move_and_slide()
		return

	var dir := hacia.normalized()
	_mirar_hacia(dir, paso)

	if distancia > distancia_golpe:
		var plano := Vector3(velocity.x, 0.0, velocity.z)
		plano = plano.move_toward(dir * velocidad, aceleracion * paso)
		velocity.x = plano.x
		velocity.z = plano.z
		_reproducir("Rbt_Correr")
	else:
		velocity.x = move_toward(velocity.x, 0.0, aceleracion * paso)
		velocity.z = move_toward(velocity.z, 0.0, aceleracion * paso)
		if espera <= 0.0:
			_atacar()
		else:
			_reproducir("Rbt_Idle")

	move_and_slide()


func _mirar_hacia(dir: Vector3, paso: float) -> void:
	modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(dir.x, dir.z), giro_suavizado * paso)


func _atacar() -> void:
	espera = cadencia
	_reproducir("Rbt_Accionar", 0.05, 1.5)
	await get_tree().create_timer(0.35).timeout
	if muerto or objetivo == null or not is_inside_tree():
		return
	var d := objetivo.global_position - global_position
	d.y = 0.0
	if d.length() <= distancia_golpe + 0.7 and objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano, d.normalized())


func recibir_dano(cantidad: int, empuje: Vector3 = Vector3.ZERO) -> void:
	if muerto:
		return
	vida -= cantidad
	aturdido = 0.28
	espera = maxf(espera, 0.4)
	empuje_externo = empuje.normalized() * 9.0
	empuje_externo.y = 0.0
	if vida <= 0:
		_morir()
	else:
		_reproducir("Rbt_Alerta", 0.05, 2.0)


func _morir() -> void:
	muerto = true
	collision_layer = 0
	collision_mask = 1
	if colision != null:
		colision.set_deferred("disabled", true)
	_reproducir("Rbt_Apagarse", 0.1, 1.2)
	murio.emit(self)
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree():
		queue_free()


func _reproducir(nombre: String, mezcla := 0.15, escala := 1.0) -> void:
	if anim == null or not anim.has_animation(nombre):
		return
	if anim.current_animation == nombre and anim.is_playing():
		return
	anim.speed_scale = escala
	anim.play(nombre, mezcla)
