extends CharacterBody3D

## Enemigo de la zona hack and slash. Los modelos vienen sin animacion,
## asi que el movimiento es por codigo: paso bamboleante al avanzar,
## estirada al golpear, sacudida al recibir y caida al morir.
## Tiene una zona de cabeza aparte para los criticos.

signal murio(enemigo: Node3D)

@export var vida_maxima := 90
@export var velocidad := 6.0
@export var aceleracion := 30.0
@export var gravedad := 30.0
@export var distancia_golpe := 2.4
@export var distancia_vista := 40.0
@export var dano := 10
@export var cadencia := 1.7
@export var fuerza_salto := 11.0
@export var altura_objetivo := 1.85
@export var proyectil: PackedScene
@export var dispara := false
@export var color_neon := Color(0.95, 0.15, 0.55)
@export var distancia_minima := 0.0   ## los tiradores guardan distancia

@onready var modelo: Node3D = $Modelo
@onready var colision: CollisionShape3D = $Colision
@onready var cabeza: Area3D = $Cabeza

var vida: int
var objetivo: Node3D
var espera := 0.0
var aturdido := 0.0
var muerto := false
var empuje := Vector3.ZERO
var paso := 0.0
var atasco := 0.0
var sacudida := 0.0
var estirada := 0.0
var material_base: StandardMaterial3D


func _ready() -> void:
	vida = vida_maxima
	add_to_group("enemigos")
	cabeza.add_to_group("cabeza")
	_ajustar_escala()
	_pintar()
	await get_tree().process_frame
	_buscar()


func _pintar() -> void:
	## Los FBX llegan en blanco plano. Les pongo chasis oscuro con
	## reborde de neon: cromo sucio por fuera, luz por los bordes.
	material_base = StandardMaterial3D.new()
	material_base.albedo_color = Color(0.13, 0.12, 0.2)
	material_base.metallic = 0.75
	material_base.metallic_specular = 0.6
	material_base.roughness = 0.34
	material_base.rim_enabled = true
	material_base.rim = 1.0
	material_base.rim_tint = 0.9
	material_base.emission_enabled = true
	material_base.emission = color_neon
	material_base.emission_energy_multiplier = 0.22
	_aplicar_material(modelo)


func _aplicar_material(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = material_base
	for h in n.get_children():
		_aplicar_material(h)


func _destellar(color: Color, fuerza: float) -> void:
	if material_base == null:
		return
	material_base.emission = color
	material_base.emission_energy_multiplier = fuerza
	await get_tree().create_timer(0.09).timeout
	if material_base != null:
		material_base.emission = color_neon
		material_base.emission_energy_multiplier = 0.22


func _ajustar_escala() -> void:
	## Los FBX llegan con tamanos distintos: los normalizo por su caja.
	var malla := _primera_malla(modelo)
	if malla == null:
		return
	var caja := malla.get_aabb()
	var alto := caja.size.y * malla.global_transform.basis.get_scale().y
	if alto > 0.01:
		var f := altura_objetivo / alto
		modelo.scale = Vector3.ONE * f


func _primera_malla(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for h in n.get_children():
		var r := _primera_malla(h)
		if r != null:
			return r
	return null


func _buscar() -> void:
	var l := get_tree().get_nodes_in_group("jugador")
	if l.size() > 0:
		objetivo = l[0]


func _physics_process(p: float) -> void:
	if muerto:
		if not is_on_floor():
			velocity.y -= gravedad * p
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * p)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * p)
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y -= gravedad * p
	espera = maxf(0.0, espera - p)
	aturdido = maxf(0.0, aturdido - p)
	sacudida = maxf(0.0, sacudida - p * 6.0)
	estirada = maxf(0.0, estirada - p * 4.0)

	if empuje.length() > 0.1:
		velocity.x = empuje.x
		velocity.z = empuje.z
		empuje = empuje.move_toward(Vector3.ZERO, 36.0 * p)
		move_and_slide()
		_animar(p, false)
		return

	if objetivo == null:
		_buscar()
		move_and_slide()
		return

	var hacia := objetivo.global_position - global_position
	hacia.y = 0.0
	var d := hacia.length()
	var moviendo := false

	if aturdido <= 0.0 and d < distancia_vista:
		var dir := hacia.normalized()
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(dir.x, dir.z), 9.0 * p)
		if d > distancia_golpe:
			var plano := Vector3(velocity.x, 0.0, velocity.z)
			plano = plano.move_toward(dir * velocidad, aceleracion * p)
			velocity.x = plano.x
			velocity.z = plano.z
			moviendo = true
			# Si se traba contra un escalon o el jugador esta mas arriba, salta.
			var trabado := is_on_wall() and plano.length() < velocidad * 0.35
			var arriba := objetivo.global_position.y - global_position.y > 0.6
			if is_on_floor() and (trabado or (arriba and d < 9.0)):
				atasco += p
				if atasco > 0.25:
					atasco = 0.0
					velocity.y = fuerza_salto
			else:
				atasco = 0.0
		elif d < distancia_minima:
			# Los tiradores no se dejan abrazar: retroceden mientras
			# siguen disparando, y eso es lo que te obliga a moverte.
			var huida := Vector3(velocity.x, 0.0, velocity.z)
			huida = huida.move_toward(-dir * velocidad * 0.8, aceleracion * p)
			velocity.x = huida.x
			velocity.z = huida.z
			moviendo = true
			if espera <= 0.0:
				_atacar()
		else:
			velocity.x = move_toward(velocity.x, 0.0, aceleracion * p)
			velocity.z = move_toward(velocity.z, 0.0, aceleracion * p)
			if espera <= 0.0:
				_atacar()
	else:
		velocity.x = move_toward(velocity.x, 0.0, aceleracion * p)
		velocity.z = move_toward(velocity.z, 0.0, aceleracion * p)

	move_and_slide()
	_animar(p, moviendo)


func _animar(p: float, moviendo: bool) -> void:
	## paso bamboleante: sube y baja y se escora un poco a cada zancada
	if moviendo:
		paso += p * 9.0
		modelo.position.y = absf(sin(paso)) * 0.11
		modelo.rotation.z = sin(paso * 0.5) * 0.09
	else:
		modelo.position.y = lerpf(modelo.position.y, 0.0, 8.0 * p)
		modelo.rotation.z = lerpf(modelo.rotation.z, 0.0, 8.0 * p)
	# estirada del ataque y sacudida del impacto
	modelo.position.z = lerpf(modelo.position.z, -estirada * 0.45, 18.0 * p)
	modelo.rotation.x = lerpf(modelo.rotation.x, sacudida * 0.25 - estirada * 0.2, 18.0 * p)


func _atacar() -> void:
	espera = cadencia
	estirada = 1.0
	if dispara and proyectil != null:
		await get_tree().create_timer(0.3).timeout
		if muerto or objetivo == null or not is_inside_tree():
			return
		var b := proyectil.instantiate()
		get_tree().current_scene.add_child(b)
		b.global_position = global_position + Vector3.UP * 1.3
		var dir: Vector3 = (objetivo.global_position + Vector3.UP * 0.9 - b.global_position).normalized()
		b.lanzar(dir, dano)
		return
	await get_tree().create_timer(0.3).timeout
	if muerto or objetivo == null or not is_inside_tree():
		return
	var d := objetivo.global_position - global_position
	d.y = 0.0
	if d.length() > distancia_golpe + 0.8:
		return
	# Si el jugador tiene el parry activo, el golpe le rebota al enemigo.
	var ars := objetivo.find_child("Arsenal", true, false)
	if ars != null and ars.has_method("esta_en_parry") and ars.esta_en_parry():
		recibir_dano(int(dano * 2.5), -d.normalized() * 10.0)
		espera = cadencia * 1.6
		return
	if objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano, d.normalized())


func recibir_dano(cantidad: int, golpe: Vector3 = Vector3.ZERO) -> void:
	if muerto:
		return
	vida -= cantidad
	aturdido = 0.22
	sacudida = 1.0
	_destellar(Color(1.0, 0.95, 0.9), 2.6)
	espera = maxf(espera, 0.3)
	empuje = Vector3(golpe.x, 0.0, golpe.z).normalized() * minf(golpe.length() * 1.6, 16.0)
	if vida <= 0:
		_morir()


func _morir() -> void:
	muerto = true
	collision_layer = 0
	cabeza.monitorable = false
	murio.emit(self)
	var t := create_tween().set_parallel(true)
	t.tween_property(modelo, "rotation:x", deg_to_rad(88.0), 0.45).set_ease(Tween.EASE_IN)
	t.tween_property(modelo, "position:y", -0.25, 0.45)
	t.chain().tween_interval(1.4)
	t.chain().tween_property(modelo, "scale", Vector3.ZERO, 0.3)
	await t.finished
	if is_inside_tree():
		queue_free()
