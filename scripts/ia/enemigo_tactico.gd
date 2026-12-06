extends "res://scripts/enemigo_fps.gd"
## Bots v2: conserva percepcion, dano y parry de v1; navega por destinos reales.
signal estado_cambiado(estado: StringName)

@export var usar_cobertura := false
@export var radio_flanqueo := 4.0
@export var recompensa := 20

@onready var agente: NavigationAgent3D = $NavigationAgent3D
@onready var animaciones: AnimationPlayer = $AnimationPlayer
var estado: StringName = &"Idle"
var destino_tactico := Vector3.ZERO
var tactica_restante := 0.0
var cubriendose := false
var cobertura_restante := 0.0
var reutilizar_cobertura := 0.0
var ataque_restante := 0.0
var ruta_restante := 0.0
var destino_anterior := Vector3.INF


func _ready() -> void:
	agente.radius = (colision.shape as CapsuleShape3D).radius
	agente.height = altura_objetivo
	agente.max_speed = velocidad
	agente.path_desired_distance = 0.45
	agente.target_desired_distance = 0.6
	agente.path_max_distance = 2.5
	if not agente.link_reached.is_connected(_on_enlace):
		agente.link_reached.connect(_on_enlace)
	super._ready()
	_cambiar_estado(&"Idle")


func _on_enlace(detalles: Dictionary) -> void:
	# Enlaces de salto explicitos; nunca teletransportar por una isla de NavMesh.
	if detalles.get("owner") is NavigationLink3D and is_on_floor():
		velocity.y = fuerza_salto
		salto_espera = 1.5


func _ajustar_escala() -> void:
	# Medir todas las mallas en coordenadas del pivot, incluso FBX desplazados.
	var caja := AABB()
	var primera := true
	for nodo in modelo.find_children("*", "MeshInstance3D", true, false):
		var malla := nodo as MeshInstance3D
		var local := modelo.global_transform.affine_inverse() * malla.global_transform
		var limites: AABB = local * malla.get_aabb()
		caja = limites if primera else caja.merge(limites)
		primera = false
	if primera or caja.size.y < 0.01:
		return
	var factor := altura_objetivo / caja.size.y
	var contenido := modelo.get_node("Malla") as Node3D
	contenido.scale *= factor
	contenido.position -= Vector3(caja.get_center().x, caja.position.y, caja.get_center().z) * factor


func navegacion_lista() -> bool:
	var mapa := agente.get_navigation_map()
	return mapa.is_valid() and NavigationServer3D.map_get_iteration_id(mapa) > 0 \
		and not NavigationServer3D.map_get_regions(mapa).is_empty()


func _physics_process(delta: float) -> void:
	if muerto:
		return
	ataque_restante = maxf(0.0, ataque_restante - delta)
	ruta_restante -= delta
	tactica_restante -= delta
	cobertura_restante -= delta
	reutilizar_cobertura -= delta
	if cubriendose and cobertura_restante <= 0.0:
		cubriendose = false
		tactica_restante = 0.0
	if not muerto and is_instance_valid(objetivo) and tactica_restante <= 0.0:
		_elegir_tactica()
		tactica_restante = 0.7
	super._physics_process(delta)
	# La hitbox acompana el pivot animado y su giro; el torso conserva fisica estable.
	cabeza.transform = modelo.transform


func _elegir_tactica() -> void:
	# Sin vision se investiga el recuerdo: nunca conocer su posicion tras un muro.
	if not _ve_objetivo():
		if not cubriendose:
			destino_tactico = ultima_posicion
		return
	if usar_cobertura and vida < vida_maxima * 0.6 and reutilizar_cobertura <= 0.0:
		if _buscar_cobertura():
			cubriendose = true
			cobertura_restante = 2.8
			reutilizar_cobertura = 7.0
	if cubriendose:
		return
	var hacia := objetivo.global_position - global_position
	hacia.y = 0.0
	if hacia.length() <= distancia_golpe and not dispara:
		destino_tactico = objetivo.global_position
		return
	var radial := -hacia.normalized()
	var lateral := Vector3(-radial.z, 0, radial.x) * lado
	var radio := distancia_minima + 2.0 if dispara else radio_flanqueo
	destino_tactico = objetivo.global_position + (radial + lateral * 0.85).normalized() * radio
	if not dispara and hacia.length() < radio_flanqueo + 1.0:
		destino_tactico = objetivo.global_position


func _buscar_cobertura() -> bool:
	if not navegacion_lista():
		return false
	var mapa := agente.get_navigation_map()
	var ojo := objetivo.global_position + Vector3.UP * 1.1
	for i in range(12):
		var angulo := TAU * i / 12.0
		var candidato := global_position + Vector3(cos(angulo), 0, sin(angulo)) * 4.0
		var suelo := NavigationServer3D.map_get_closest_point(mapa, candidato)
		if suelo.distance_to(candidato) > 1.5:
			continue
		if _linea_despejada(suelo + Vector3.UP * 1.2, ojo):
			continue
		var camino := NavigationServer3D.map_get_path(mapa, global_position, suelo, true)
		if camino.is_empty() or camino[-1].distance_to(suelo) > 0.7:
			continue
		destino_tactico = suelo
		return true
	return false


func _mover_hacia(dir: Vector3, factor: float, delta: float) -> bool:
	if aturdido > 0.0 or ataque_restante > 0.0:
		return super._mover_hacia(Vector3.ZERO, 0.0, delta)
	if not navegacion_lista():
		return super._mover_hacia(dir, factor, delta)
	var destino := destino_tactico
	if not cubriendose and not _ve_objetivo():
		if recuerdo_restante > 0.0:
			destino = ultima_posicion
		elif busqueda_restante > 0.0:
			destino = destino_busqueda
		else:
			return super._mover_hacia(Vector3.ZERO, 0.0, delta)
	# El destino se actualiza por intervalos, no se reinicia la ruta cada frame.
	if ruta_restante <= 0.0 and destino.distance_to(destino_anterior) > 0.6:
		agente.target_position = destino
		destino_anterior = destino
		ruta_restante = 0.35
	var direccion := Vector3.ZERO
	if not agente.is_navigation_finished():
		direccion = agente.get_next_path_position() - global_position
		direccion.y = 0.0
		direccion = (direccion.normalized() + _separacion() * 0.5).normalized()
	var plano := Vector3(velocity.x, 0, velocity.z).move_toward(direccion * velocidad, aceleracion * delta)
	velocity.x = plano.x
	velocity.z = plano.z
	return direccion.length_squared() > 0.01


func _atacar() -> void:
	if cubriendose:
		return
	ataque_restante = tiempo_aviso_golpe + 0.15
	_cambiar_estado(&"Atacar")
	super._atacar()


func _animar(_delta: float, moviendo: bool) -> void:
	var nuevo: StringName = &"Correr" if moviendo else &"Idle"
	if cubriendose and not moviendo:
		nuevo = &"Cubrirse"
	if ataque_restante > 0.0:
		nuevo = &"Atacar"
	if aturdido > 0.0:
		nuevo = &"Impacto"
	_cambiar_estado(nuevo)


func _cambiar_estado(nuevo: StringName) -> void:
	if estado == nuevo and animaciones.is_playing():
		return
	estado = nuevo
	animaciones.play(nuevo, 0.12)
	estado_cambiado.emit(nuevo)


func _morir() -> void:
	if muerto:
		return
	muerto = true
	ataque_version += 1
	collision_layer = 0
	cabeza.set_deferred("collision_layer", 0)
	cabeza.set_deferred("monitorable", false)
	colision.set_deferred("disabled", true)
	agente.avoidance_enabled = false
	_cambiar_estado(&"Muerte")
	murio.emit(self)
	await get_tree().create_timer(1.8).timeout
	queue_free()
