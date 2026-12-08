extends CharacterBody3D

## Jugador en primera persona con movimiento de arena shooter:
## aceleracion y friccion separadas, control de aire que premia el strafe,
## deslizamiento que conserva la velocidad, dash con cargas y salto con
## margen de perdon. La idea es no frenar nunca.

signal vida_cambiada(actual: int, maxima: int)
signal murio
signal salto_doble

@export_group("Movimiento")
@export var velocidad_suelo := 11.0
@export var aceleracion_suelo := 110.0
@export var friccion_suelo := 70.0
@export var aceleracion_aire := 28.0
@export var velocidad_aire_max := 2.2   ## tope del empuje lateral en el aire
@export var fuerza_salto := 7.6
@export var gravedad := 30.0
@export var margen_coyote := 0.12
@export var margen_salto := 0.14
@export var saltos_extra := 1          ## saltos en el aire (doble salto)
@export var fuerza_salto_aire := 1.35  ## el segundo salto sube mas que el primero
## Altura que el cuerpo sube solo al toparse con un escalon. Las escaleras
## de la arena tienen peldanos de 0.37 y rematan en un salto de 0.58 hasta
## la pasarela, asi que con menos de eso el jugador se queda enganchado.
@export var altura_escalon := 0.62

@export_group("Deslizamiento")
@export var velocidad_desliz := 17.0
@export var friccion_desliz := 7.0
@export var duracion_desliz := 0.85
@export var altura_normal := 1.75
@export var altura_agachado := 0.95

@export_group("Dash")
@export var dash_velocidad := 34.0
@export var dash_duracion := 0.13
@export var dash_recarga := 1.1
@export var dash_cargas_max := 3

@export_group("Vida")
@export var vida_maxima := 150
@export var regeneracion := 4.0        ## vida por segundo tras no recibir dano
@export var espera_regeneracion := 5.0

@export_group("Camara")
@export var sensibilidad := 0.0022
@export var balanceo := 0.035

@onready var cabeza: Node3D = $Cabeza
@onready var camara: Camera3D = $Cabeza/Camara
@onready var colision: CollisionShape3D = $Colision
@onready var techo: RayCast3D = $DetectorTecho
@onready var arsenal: Node3D = $Cabeza/Camara/Arsenal

var vida: int
var dash_cargas: float
var dash_restante := 0.0
var dash_dir := Vector3.ZERO
var invulnerable := 0.0
var sin_dano := 0.0

var coyote := 0.0
var salto_guardado := 0.0
var saltos_aire := 0
var deslizando := false
var desliz_restante := 0.0
var inclinacion := 0.0
var bobeo := 0.0


func _ready() -> void:
	add_to_group("jugador")
	# Las dos escaleras de la arena suben 4.71 m en solo 4 m de fondo
	# (casi 50 grados): con el limite de 45 por defecto el cuerpo las
	# trata como pared y no sube. Las rampas de RampasEscaleras.tscn
	# tienen esa misma pendiente, asi que hay que admitirla.
	floor_max_angle = deg_to_rad(55.0)
	# Pisada mas larga para que al correr cuesta abajo no despegue.
	floor_snap_length = 0.5
	var o := get_node_or_null("/root/Opciones")
	if o != null:
		camara.fov = o.fov
		balanceo = 0.035 * o.balanceo_camara
	vida = vida_maxima
	dash_cargas = dash_cargas_max
	preload("res://scripts/audio/sonido_juego.gd").iniciar(self, "arena")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	vida_cambiada.emit(vida, vida_maxima)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := sensibilidad
		var invertida := 1.0
		if Engine.has_singleton("Opciones") or get_node_or_null("/root/Opciones") != null:
			var o := get_node("/root/Opciones")
			s = o.sensibilidad_real()
			invertida = -1.0 if o.invertir_y else 1.0
		rotate_y(-e.relative.x * s)
		cabeza.rotation.x = clampf(
			cabeza.rotation.x - e.relative.y * s * invertida, -1.5, 1.5)
		# el arma se queda atras cuando giras: eso es el balanceo
		var br := camara.get_node_or_null("Brazos")
		if br != null and br.has_method("avisar_raton"):
			br.avisar_raton(e.relative)
	elif e.is_action_pressed("liberar_raton"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(p: float) -> void:
	_temporizadores(p)

	if dash_restante > 0.0:
		dash_restante -= p
		velocity = dash_dir * dash_velocidad
		move_and_slide()
		_camara_efectos(p, 0.0)
		return

	var eje := Input.get_vector("mover_izq", "mover_der", "mover_adelante", "mover_atras")
	var dir := (transform.basis * Vector3(eje.x, 0.0, eje.y)).normalized()

	if Input.is_action_just_pressed("dash") and dash_cargas >= 1.0:
		_dash(dir)
		return

	if is_on_floor():
		coyote = margen_coyote
		saltos_aire = saltos_extra
		if Input.is_action_just_pressed("deslizar") and not deslizando:
			_empezar_deslizamiento()
		if deslizando:
			_mover_deslizando(p)
		else:
			_mover_suelo(dir, p)
	else:
		velocity.y -= gravedad * p
		_mover_aire(dir, p)
		if deslizando:
			_terminar_deslizamiento()

	if salto_guardado > 0.0 and coyote > 0.0:
		velocity.y = fuerza_salto
		salto_guardado = 0.0
		coyote = 0.0
		if deslizando:
			_terminar_deslizamiento()
	elif salto_guardado > 0.0 and saltos_aire > 0:
		# Doble salto: el segundo borra la caida en vez de sumarse a
		# ella, asi sirve igual aunque lo uses ya cayendo.
		velocity.y = fuerza_salto * fuerza_salto_aire
		saltos_aire -= 1
		salto_guardado = 0.0
		salto_doble.emit()
		# Si vas pulsando una direccion, el salto la obedece: es lo que
		# hace que encadenar saltos se sienta agil y no a trompicones.
		if dir != Vector3.ZERO:
			var plano := Vector3(velocity.x, 0.0, velocity.z)
			var deseado := dir * maxf(plano.length(), velocidad_suelo * 0.75)
			plano = plano.lerp(deseado, 0.55)
			velocity.x = plano.x
			velocity.z = plano.z

	_subir_escalon(p)
	move_and_slide()
	_camara_efectos(p, eje.x)


func _subir_escalon(p: float) -> void:
	## Un CharacterBody3D no sube peldanos solo: choca con la cara vertical
	## y se para. Esto es lo que hacen los shooters: si delante hay algo
	## bajo y justo encima queda hueco, se levanta el cuerpo, se avanza y
	## se vuelve a pegar al suelo. Si arriba no habia suelo, se deshace.
	if not is_on_floor() or deslizando:
		return
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	if plano.length_squared() < 0.04:
		return
	# La sonda no puede ser solo lo que avanzas en un cuadro: cuando ya
	# estas tocando el peldano, move_and_slide te deja la velocidad a cero
	# y el siguiente cuadro apenas avanzas un milimetro, asi que el tanteo
	# nunca llegaria a tocar nada y no subirias nunca.
	var avance := plano.normalized() * maxf(plano.length() * p, 0.15)
	if not test_move(global_transform, avance):
		return                                   # no hay nada delante
	var alzado := global_transform.translated(Vector3.UP * altura_escalon)
	if test_move(alzado, avance):
		return                                   # es pared, no escalon
	var antes := global_position
	global_position = alzado.origin + avance
	var apoyo := move_and_collide(Vector3.DOWN * (altura_escalon + 0.1))
	if apoyo == null or apoyo.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		global_position = antes                  # arriba no habia suelo pisable


func _temporizadores(p: float) -> void:
	coyote = maxf(0.0, coyote - p)
	salto_guardado = maxf(0.0, salto_guardado - p)
	invulnerable = maxf(0.0, invulnerable - p)
	if Input.is_action_just_pressed("saltar"):
		salto_guardado = margen_salto
	if dash_cargas < dash_cargas_max:
		dash_cargas = minf(dash_cargas_max, dash_cargas + p / dash_recarga)
	sin_dano += p
	if sin_dano > espera_regeneracion and vida < vida_maxima and vida > 0:
		vida = mini(vida_maxima, vida + int(ceil(regeneracion * p)))
		vida_cambiada.emit(vida, vida_maxima)


func _mover_suelo(dir: Vector3, p: float) -> void:
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	if dir != Vector3.ZERO:
		plano = plano.move_toward(dir * velocidad_suelo, aceleracion_suelo * p)
	else:
		plano = plano.move_toward(Vector3.ZERO, friccion_suelo * p)
	velocity.x = plano.x
	velocity.z = plano.z


func _mover_aire(dir: Vector3, p: float) -> void:
	## Empuje lateral limitado: acelerar solo lo que falta para el tope.
	## Esto es lo que deja encadenar saltos sin perder velocidad.
	if dir == Vector3.ZERO:
		return
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	var actual := plano.dot(dir)
	var falta := velocidad_aire_max - actual
	if falta <= 0.0:
		return
	var empuje := minf(aceleracion_aire * p, falta)
	velocity.x += dir.x * empuje
	velocity.z += dir.z * empuje


func _empezar_deslizamiento() -> void:
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	if plano.length() < 4.0:
		return
	deslizando = true
	desliz_restante = duracion_desliz
	var impulso: Vector3 = plano.normalized() * maxf(plano.length(), velocidad_desliz)
	velocity.x = impulso.x
	velocity.z = impulso.z
	_altura(altura_agachado)


func _mover_deslizando(p: float) -> void:
	desliz_restante -= p
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	plano = plano.move_toward(Vector3.ZERO, friccion_desliz * p)
	velocity.x = plano.x
	velocity.z = plano.z
	if desliz_restante <= 0.0 or plano.length() < 3.0:
		if not techo.is_colliding():
			_terminar_deslizamiento()


func _terminar_deslizamiento() -> void:
	deslizando = false
	_altura(altura_normal)


func _altura(h: float) -> void:
	var forma: CapsuleShape3D = colision.shape
	forma.height = h
	colision.position.y = h * 0.5
	cabeza.position.y = h - 0.22


func _dash(dir: Vector3) -> void:
	dash_cargas -= 1.0
	dash_restante = dash_duracion
	invulnerable = dash_duracion + 0.08
	dash_dir = dir if dir != Vector3.ZERO else -transform.basis.z
	dash_dir.y = 0.0
	dash_dir = dash_dir.normalized()


func _camara_efectos(p: float, lateral: float) -> void:
	## inclinacion al moverse de lado y cabeceo al correr: lo que hace
	## que la camara se sienta viva sin marear
	var objetivo := -lateral * balanceo
	if deslizando:
		objetivo *= 2.5
	inclinacion = lerpf(inclinacion, objetivo, 10.0 * p)
	var plano := Vector3(velocity.x, 0.0, velocity.z).length()
	if is_on_floor() and plano > 1.0 and not deslizando:
		bobeo += p * plano * 1.1
	camara.rotation.z = inclinacion
	camara.position.y = sin(bobeo) * 0.035
	camara.position.x = cos(bobeo * 0.5) * 0.022


func recibir_dano(dano: int, _empuje: Vector3 = Vector3.ZERO) -> void:
	if invulnerable > 0.0 or vida <= 0:
		return
	vida = maxi(0, vida - dano)
	invulnerable = 0.35
	sin_dano = 0.0
	vida_cambiada.emit(vida, vida_maxima)
	if vida == 0:
		murio.emit()
		set_physics_process(false)


func curar(cantidad: int) -> void:
	vida = mini(vida_maxima, vida + cantidad)
	vida_cambiada.emit(vida, vida_maxima)


func velocidad_plana() -> float:
	return Vector3(velocity.x, 0.0, velocity.z).length()
