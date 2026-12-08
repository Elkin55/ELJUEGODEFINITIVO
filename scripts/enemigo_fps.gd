extends CharacterBody3D

## Enemigo de la zona hack and slash. Los modelos vienen sin animacion,
## asi que el movimiento es por codigo: paso bamboleante al avanzar,
## estirada al golpear, sacudida al recibir y caida al morir.
## Tiene una zona de cabeza aparte para los criticos.

signal murio(enemigo: Node3D)

@export var vida_maxima := 100
@export var velocidad := 6.0
@export var aceleracion := 30.0
@export var gravedad := 30.0
@export var distancia_golpe := 2.2
@export var distancia_vista := 40.0
@export var dano := 12
@export var cadencia := 1.8
@export var fuerza_salto := 11.0
@export var altura_objetivo := 1.85
@export var proyectil: PackedScene
@export var dispara := false
@export var color_neon := Color(0.95, 0.15, 0.55)
@export var distancia_minima := 0.0   ## los tiradores guardan distancia

@export_group("Respuesta al impacto")
@export_range(0.0, 1.0, 0.05) var resistencia_empuje := 0.0
@export_range(0.0, 1.0, 0.05) var resistencia_aturdimiento := 0.0
@export var umbral_interrupcion := 0
@export var tiempo_aviso_golpe := 0.3

@export_group("Percepcion y movimiento")
@export var tiempo_memoria := 6.0
@export var tiempo_busqueda := 5.0
@export var distancia_oido := 12.0
@export var distancia_obstaculo := 1.6
## Igual que en el jugador: sin esto el bot se clava en cada peldano de
## las escaleras de la arena y solo sale de ahi saltando.
@export var altura_escalon := 0.62
@export var diferencia_altura_golpe := 1.8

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
var ultima_posicion := Vector3.ZERO
var recuerdo_restante := 0.0
var busqueda_restante := 0.0
var destino_busqueda := Vector3.ZERO
var cambio_busqueda := 0.0
var lado := 1.0
var cambio_lado := 0.0
var rodeo_restante := 0.0
var salto_espera := 0.0
var ataque_version := 0


func _ready() -> void:
	vida = vida_maxima
	# Mismo limite que el jugador: las rampas de las escaleras de la
	# arena van a casi 50 grados y con 45 el bot las lee como pared.
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.5
	lado = -1.0 if randf() < 0.5 else 1.0
	cambio_lado = randf_range(1.5, 3.0)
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
		# Al entrar en la arena conocen la posicion inicial, pero despues
		# necesitan verlo u oirlo para actualizarla.
		ultima_posicion = objetivo.global_position
		recuerdo_restante = tiempo_memoria
		busqueda_restante = tiempo_busqueda


func _linea_despejada(origen: Vector3, destino: Vector3) -> bool:
	var consulta := PhysicsRayQueryParameters3D.create(origen, destino)
	consulta.collision_mask = 1 # escenario; los demas enemigos no son paredes
	var excluidos: Array[RID] = [get_rid()]
	# El jugador comparte la capa del escenario, pero no bloquea su propia vision.
	if is_instance_valid(objetivo) and objetivo is CollisionObject3D:
		excluidos.append((objetivo as CollisionObject3D).get_rid())
	consulta.exclude = excluidos
	return get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


func _ve_objetivo() -> bool:
	if not is_instance_valid(objetivo) or not objetivo.is_inside_tree():
		return false
	var origen := global_position + Vector3.UP * 1.3
	var destino := objetivo.global_position + Vector3.UP * 0.9
	return origen.distance_to(destino) <= distancia_vista and _linea_despejada(origen, destino)


func _oye_objetivo(distancia: float) -> bool:
	var cuerpo := objetivo as CharacterBody3D
	if cuerpo == null or distancia > distancia_oido:
		return false
	return Vector3(cuerpo.velocity.x, 0.0, cuerpo.velocity.z).length() > 1.0


func _estorba(origen: Vector3, destino: Vector3) -> bool:
	## No todo lo que toca un rayo es un obstaculo. Una rampa o un escalon
	## se suben; una pared no. Si no se distingue, el bot rodea la rampa de
	## las escaleras y nunca llega a la pasarela.
	var consulta := PhysicsRayQueryParameters3D.create(origen, destino)
	consulta.collision_mask = 1
	var excluidos: Array[RID] = [get_rid()]
	if is_instance_valid(objetivo) and objetivo is CollisionObject3D:
		excluidos.append((objetivo as CollisionObject3D).get_rid())
	consulta.exclude = excluidos
	var golpe := get_world_3d().direct_space_state.intersect_ray(consulta)
	if golpe.is_empty():
		return false
	var normal: Vector3 = golpe["normal"]
	if normal.angle_to(Vector3.UP) <= floor_max_angle:
		return false                                   # es suelo en cuesta
	var punto: Vector3 = golpe["position"]
	return punto.y - global_position.y > altura_escalon   # peldano bajo: se sube


func _camino_libre(dir: Vector3) -> bool:
	# Dos rayos al ancho del cuerpo evitan rozar esquinas al rodearlas.
	var radio := 0.4
	if colision.shape is CapsuleShape3D:
		radio = (colision.shape as CapsuleShape3D).radius
	var lateral := Vector3(-dir.z, 0.0, dir.x) * maxf(0.2, radio - 0.08)
	var origen := global_position + Vector3.UP * 0.7
	return not _estorba(origen + lateral, origen + lateral + dir * distancia_obstaculo) \
		and not _estorba(origen - lateral, origen - lateral + dir * distancia_obstaculo)


func _evitar_obstaculos(dir: Vector3) -> Vector3:
	if dir.length_squared() < 0.001:
		return Vector3.ZERO
	dir = dir.normalized()
	if rodeo_restante <= 0.0 and _camino_libre(dir):
		return dir
	# Mantener el mismo lado un instante impide vibrar frente a las esquinas.
	for angulo in [45.0, 90.0, 135.0, -45.0, -90.0, -135.0, 180.0]:
		var alternativa := dir.rotated(Vector3.UP, deg_to_rad(angulo * lado))
		if _camino_libre(alternativa):
			if rodeo_restante <= 0.0:
				rodeo_restante = 0.55
			return alternativa
	return Vector3.ZERO


func _mover_hacia(dir: Vector3, factor: float, p: float) -> bool:
	var segura := _evitar_obstaculos(dir)
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	plano = plano.move_toward(segura * velocidad * factor, aceleracion * p)
	velocity.x = plano.x
	velocity.z = plano.z
	return segura != Vector3.ZERO


func _separacion() -> Vector3:
	var separacion := Vector3.ZERO
	for otro in get_tree().get_nodes_in_group("enemigos"):
		if otro == self or not otro is Node3D or otro.get("muerto") == true:
			continue
		var distancia: Vector3 = global_position - otro.global_position
		distancia.y = 0.0
		if distancia.length_squared() < 0.001:
			# Dos enemigos que aparecen en el mismo punto toman lados distintos.
			separacion += Vector3.RIGHT if get_instance_id() < otro.get_instance_id() else Vector3.LEFT
		elif distancia.length_squared() < 1.44:
			separacion += distancia.normalized() * (1.0 - distancia.length() / 1.2)
	return separacion.limit_length(1.0)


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
	rodeo_restante = maxf(0.0, rodeo_restante - p)
	salto_espera = maxf(0.0, salto_espera - p)
	cambio_lado -= p
	if cambio_lado <= 0.0:
		lado *= -1.0
		cambio_lado = randf_range(2.0, 4.0)

	if empuje.length() > 0.1:
		velocity.x = empuje.x
		velocity.z = empuje.z
		empuje = empuje.move_toward(Vector3.ZERO, 36.0 * p)
		move_and_slide()
		_animar(p, false)
		return

	if not is_instance_valid(objetivo) or not objetivo.is_inside_tree():
		objetivo = null
		_buscar()
		velocity.x = move_toward(velocity.x, 0.0, aceleracion * p)
		velocity.z = move_toward(velocity.z, 0.0, aceleracion * p)
		move_and_slide()
		_animar(p, false)
		return

	var hacia := objetivo.global_position - global_position
	hacia.y = 0.0
	var d := hacia.length()
	var moviendo := false
	# "visible" es una propiedad de Node3D: usarla como local la tapa y
	# cualquiera que lea este codigo despues puede creer que esta
	# tocando la visibilidad del enemigo.
	var a_la_vista := _ve_objetivo()
	if a_la_vista or _oye_objetivo(d):
		ultima_posicion = objetivo.global_position
		recuerdo_restante = tiempo_memoria
		busqueda_restante = tiempo_busqueda
	else:
		recuerdo_restante = maxf(0.0, recuerdo_restante - p)
	# Conserva la capacidad de intentar alcanzar al jugador en desniveles.
	if a_la_vista and aturdido <= 0.0 and is_on_floor() and salto_espera <= 0.0 \
			and objetivo.global_position.y - global_position.y > 0.6 and d < 6.0:
		velocity.y = fuerza_salto
		salto_espera = 1.5

	var dir_movimiento := Vector3.ZERO
	var factor := 1.0
	var punto_mirada := ultima_posicion
	if aturdido <= 0.0:
		if a_la_vista:
			var dir := hacia.normalized()
			var lateral := Vector3(-dir.z, 0.0, dir.x) * lado
			if d > distancia_golpe:
				dir_movimiento = dir
			elif dispara and d < distancia_minima:
				dir_movimiento = (-dir + lateral * 0.35).normalized()
				factor = 0.8
			else:
				# Los tiradores se desplazan lateralmente; los melee rodean
				# mas despacio entre golpes para no quedarse clavados.
				dir_movimiento = lateral
				factor = 0.55 if dispara else 0.28
			if d <= distancia_golpe and espera <= 0.0:
				_atacar()
		elif recuerdo_restante > 0.0:
			var hacia_recuerdo := ultima_posicion - global_position
			hacia_recuerdo.y = 0.0
			if hacia_recuerdo.length() > 0.8:
				dir_movimiento = hacia_recuerdo.normalized()
			else:
				recuerdo_restante = 0.0
		elif busqueda_restante > 0.0:
			# Explora alrededor de donde lo vio por ultima vez, sin seguir
			# la posicion real del jugador a traves de las paredes.
			busqueda_restante = maxf(0.0, busqueda_restante - p)
			cambio_busqueda -= p
			if cambio_busqueda <= 0.0:
				var angulo := randf_range(0.0, TAU)
				destino_busqueda = ultima_posicion + Vector3(cos(angulo), 0.0, sin(angulo)) * 2.0
				cambio_busqueda = 2.0
			var hacia_busqueda := destino_busqueda - global_position
			hacia_busqueda.y = 0.0
			if hacia_busqueda.length() > 0.6:
				dir_movimiento = hacia_busqueda.normalized()
				factor = 0.6
			punto_mirada = destino_busqueda

	var mirada := punto_mirada - global_position
	mirada.y = 0.0
	if mirada.length_squared() > 0.01:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(mirada.x, mirada.z), minf(1.0, 9.0 * p))
	if dir_movimiento != Vector3.ZERO:
		dir_movimiento = (dir_movimiento + _separacion() * 0.8).normalized()
	moviendo = _mover_hacia(dir_movimiento, factor, p)
	# Se mide el movimiento real, no la velocidad deseada, para detectar
	# cuando la fisica lo deja trabado contra un obstaculo.
	var real := get_real_velocity()
	if dir_movimiento != Vector3.ZERO and is_on_floor() and Vector3(real.x, 0.0, real.z).length() < 0.3:
		atasco += p
		if atasco > 0.7:
			lado *= -1.0
			rodeo_restante = 0.0
			atasco = 0.0
			if is_on_wall() and salto_espera <= 0.0:
				velocity.y = fuerza_salto
				salto_espera = 1.5
	else:
		atasco = 0.0

	_subir_escalon(p)
	move_and_slide()
	_animar(p, moviendo)


func _subir_escalon(p: float) -> void:
	## Mismo truco que en jugador_fps.gd: si delante hay algo bajo y justo
	## encima queda hueco, se levanta el cuerpo, se avanza y se vuelve a
	## pegar al suelo. Asi sube escalones en vez de atascarse en ellos.
	if not is_on_floor():
		return
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	if plano.length_squared() < 0.04:
		return
	# La sonda tiene un minimo: tocando ya el peldano la velocidad real
	# es casi cero y un tanteo de un solo cuadro no llegaria a chocar.
	var avance := plano.normalized() * maxf(plano.length() * p, 0.15)
	if not test_move(global_transform, avance):
		return
	var alzado := global_transform.translated(Vector3.UP * altura_escalon)
	if test_move(alzado, avance):
		return
	var antes := global_position
	global_position = alzado.origin + avance
	var apoyo := move_and_collide(Vector3.DOWN * (altura_escalon + 0.1))
	if apoyo == null or apoyo.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		global_position = antes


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
	ataque_version += 1
	var version := ataque_version
	await get_tree().create_timer(tiempo_aviso_golpe).timeout
	# Un impacto interrumpe la preparacion, y no se golpea ni dispara
	# a traves de una pared o a un objetivo que ya salio del alcance.
	if muerto or not is_inside_tree() or not is_instance_valid(objetivo) \
			or not objetivo.is_inside_tree() or version != ataque_version or not _ve_objetivo():
		return
	var d := objetivo.global_position - global_position
	var distancia_plana := Vector2(d.x, d.z).length()
	if distancia_plana > distancia_golpe + (0.0 if dispara else 0.8):
		return
	if dispara:
		if proyectil == null:
			return
		var b := proyectil.instantiate()
		get_tree().current_scene.add_child(b)
		b.global_position = global_position + Vector3.UP * 1.3
		var dir: Vector3 = (objetivo.global_position + Vector3.UP * 0.9 - b.global_position).normalized()
		b.lanzar(dir, dano, self)
		return
	if absf(d.y) > diferencia_altura_golpe:
		return
	d.y = 0.0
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
	if cantidad >= umbral_interrupcion:
		ataque_version += 1
	aturdido = 0.22 * (1.0 - resistencia_aturdimiento)
	sacudida = 1.0
	_destellar(Color(1.0, 0.95, 0.9), 2.6)
	espera = maxf(espera, 0.3)
	empuje = Vector3(golpe.x, 0.0, golpe.z).normalized() \
		* minf(golpe.length() * 1.6, 16.0) * (1.0 - resistencia_empuje)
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
