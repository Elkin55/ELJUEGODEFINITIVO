extends Node3D
class_name CaidaFiltro

## La derrota de la zona 01: el firewall cae y la sala revienta.
##
##   alarma     la cinta se para, la luz pasa a rojo y suena la sirena
##   cadena     los servidores explotan de uno en uno, del fondo a la cabina
##   final      la ultima explosion llega al puesto y el operador se cubre
##   apagon     negro y silencio; despues, el resultado sobre la sala rota
##
## La cadena empieza lejos y se acerca a proposito: se ve venir, y es lo
## que hace que la ultima se sienta encima. Las explosiones van a menos de
## tres por segundo y solo hay un destello a pantalla completa, por quien
## sea sensible a las luces. ENTER o ESPACIO la saltan: quien reintenta
## muchas veces no tiene por que verla entera siempre.
##
## Todo el movimiento sale de _process con un reloj propio, sin fisicas:
## asi la pausa lo congela y saltarlo es solo adelantar el final.

signal terminada

## Que servidores revientan en cada golpe: segundo y [lado, fila]. La fila
## 4 es la del fondo.
const CADENA := [
	[0.90, [[-1, 4]]], [1.28, [[1, 4]]], [1.66, [[-1, 3]]], [2.04, [[1, 3]]],
	[2.42, [[-1, 2], [1, 2]]], [2.80, [[-1, 1], [-1, 0]]], [3.18, [[1, 1], [1, 0]]],
]
## Las dos salidas laterales tapan los racks de delante. Caen con ellos y
## dejan ver el fuego: pieza, rotulo y texto, por lado.
const SALIDAS := {
	-1: ["Salida_Izq", "Rotulo", "TextoCuarentena"],
	1: ["Salida_Der", "Rotulo_001", "TextoCifrado"],
}
const FINAL := 3.56          ## la que llega a la cabina
const NEGRO := 3.95          ## la pantalla ya esta a oscuras
const FIN := 4.55            ## sale el resultado
const ESPERA_SALTO := 0.5    ## para no saltarla con la ultima pulsacion

## Medidas de los racks en tools/cabina_filtro.py.
const FILA_Z := -5.4
const PASO_Z := -1.7
const BANDEJA_Y := 0.45
const PASO_BANDEJA := 0.31
const BORDE_X := 3.85        ## canto que da al pasillo: sobre el se vuelcan
const GRAVEDAD := 9.8

const EXPLOSION := preload("res://audio/explosion.wav")
const EXPLOSION_FINAL := preload("res://audio/explosion_final.wav")
const ALARMA := preload("res://audio/alarma_caida.wav")

@export var gestor: GestorFiltro
@export var sala: SalaFiltro
@export var camara: Camera3D
@export var manos: Node3D
@export var entorno: WorldEnvironment

var activa := false
var reloj := 0.0
var velo: ColorRect
var servidores := {}         ## Vector2i(lado, fila) -> {"cuerpo", "bandejas"}
var _siguiente := 0
var _reviento := false
var _acabada := false
var _restos: Array[Dictionary] = []
var _luces: Array[OmniLight3D] = []
var _luz := 0
var _bola: Texture2D
var _quemado: StandardMaterial3D


func _ready() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 15              # encima del HUD y debajo del resultado
	add_child(capa)
	velo = ColorRect.new()
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.color = Color.TRANSPARENT
	capa.add_child(velo)
	gestor.firewall_caido.connect(empezar)


func empezar() -> void:
	if activa:
		return
	activa = true
	for p in get_tree().get_nodes_in_group("paquetes_filtro"):
		p.set_physics_process(false)     # la cinta se ha parado
	sala.alarma()
	_trocear()
	for i in range(3):
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.55, 0.2)
		luz.light_energy = 0.0
		luz.omni_range = 7.0
		add_child(luz)
		_luces.append(luz)
	# Copia propia: el recurso es de la escena y sobrevive al reintento.
	entorno.environment = entorno.environment.duplicate()
	create_tween().tween_property(entorno.environment, "ambient_light_color",
		Color(0.55, 0.22, 0.22), 0.5)
	_sonar(ALARMA, -10.0)
	camara.sacudir(0.25)


func _process(delta: float) -> void:
	if not activa or _acabada:
		return
	reloj += delta
	_mover_restos(delta)
	for luz in _luces:
		luz.light_energy = maxf(0.0, luz.light_energy - delta * 16.0)
	while _siguiente < CADENA.size() and reloj >= float(CADENA[_siguiente][0]):
		for cual: Array in CADENA[_siguiente][1]:
			reventar(cual[0], cual[1])
		_siguiente += 1
	if reloj >= FINAL and not _reviento:
		_reventar_cabina()
	if reloj >= FINAL:
		# Naranja claro que se quema a negro.
		var t := reloj - FINAL
		var color := Color(1.0, 0.78, 0.5).lerp(Color.BLACK, smoothstep(0.08, 0.36, t))
		color.a = smoothstep(0.0, 0.10, t) * 0.6 + 0.4 * smoothstep(0.1, 0.36, t)
		velo.color = color
	if reloj >= FIN:
		_terminar()


func _input(evento: InputEvent) -> void:
	if not activa or _acabada or reloj < ESPERA_SALTO:
		return
	if evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		saltar()


func saltar() -> void:
	## La sala queda igual de rota que si se hubiera visto entera.
	while _siguiente < CADENA.size():
		for cual: Array in CADENA[_siguiente][1]:
			reventar(cual[0], cual[1], false)
		_siguiente += 1
	for i in range(90):
		_mover_restos(1.0 / 45.0)
	_terminar()


func _terminar() -> void:
	_acabada = true
	sala.apagar()
	entorno.environment.ambient_light_energy = 0.3
	velo.color = Color.BLACK
	# Tras el apagon, la sala rota asoma detras del balance.
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) \
		.tween_property(velo, "color:a", 0.0, 1.2)
	terminada.emit()


# ------------------------------------------------------------ explosiones
func reventar(lado: int, fila: int, con_efectos := true) -> void:
	var s: Dictionary = servidores.get(Vector2i(lado, fila), {})
	if s.is_empty():
		return
	servidores.erase(Vector2i(lado, fila))
	var cuerpo: MeshInstance3D = s["cuerpo"]
	cuerpo.material_override = _quemado
	# Vuelca hacia el pasillo, cada uno lo suyo.
	var vuelco := cuerpo.create_tween().set_parallel()
	var dura := 0.7 if con_efectos else 0.01
	vuelco.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	vuelco.tween_property(cuerpo, "rotation:z", lado * deg_to_rad(randf_range(10.0, 48.0)), dura) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	vuelco.tween_property(cuerpo, "rotation:y", deg_to_rad(randf_range(-9.0, 9.0)), dura)
	for bandeja: MeshInstance3D in s["bandejas"]:
		_restos.append({
			"nodo": bandeja,
			"vel": Vector3(-lado * randf_range(1.5, 6.5), randf_range(1.0, 5.5),
				randf_range(-1.5, 3.5)),
			"giro": Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9)),
		})
	var centro := Vector3(lado * (BORDE_X - 0.1), 1.35, FILA_Z + PASO_Z * fila)
	if fila == 0:
		_tumbar_salida(lado, dura)
	# Las llamas se quedan: son la luz de la sala cuando todo se apaga.
	_particulas(centro + Vector3(lado * 0.4, -0.7, 0), 12, 0.9, false, _llama())
	if not con_efectos:
		return
	# Hacia el pasillo, que es la parte que se ve desde el puesto.
	_estallar(centro + Vector3(-lado * 0.9, 0.3, 0.3), 1.5)
	_destello(centro + Vector3(-lado * 0.8, 0.4, 0), 7.0)
	var cerca := 1.0 - fila / 5.0
	camara.sacudir(0.25 + 0.35 * cerca)
	_sonar(EXPLOSION, lerpf(-15.0, -7.0, cerca), randf_range(0.85, 1.12))


func _tumbar_salida(lado: int, dura: float) -> void:
	var nombres: Array = SALIDAS[lado]
	var salida := sala.find_child(nombres[0], true, false) as Node3D
	var eje := Node3D.new()
	add_child(eje)
	eje.position = Vector3(lado * 2.6, 0.0, -3.9)
	salida.reparent(eje)
	var cae := eje.create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	cae.tween_property(eje, "rotation:z", -lado * deg_to_rad(38.0), dura) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	cae.tween_property(eje, "rotation:x", deg_to_rad(-24.0), dura)
	cae.tween_property(eje, "position:y", -0.5, dura)
	var texto := sala.find_child(nombres[2], true, false) as Node3D
	var cartel := Node3D.new()
	add_child(cartel)
	cartel.global_position = texto.global_position
	(sala.find_child(nombres[1], true, false) as Node3D).reparent(cartel)
	texto.reparent(cartel)
	_restos.append({"nodo": cartel, "vel": Vector3(-lado * 1.4, 3.2, 1.0),
		"giro": Vector3(2.5, 0.8, lado * 3.5)})
	_estallar(Vector3(lado * 2.2, 1.6, -3.0), 1.3)


func _reventar_cabina() -> void:
	_reviento = true
	var centro := Vector3(0.0, 1.9, -3.4)
	_estallar(centro, 1.9)
	_destello(centro, 9.0)
	camara.sacudir(1.0)
	manos.cubrirse()
	_sonar(EXPLOSION_FINAL, -4.0)
	var sonido := get_tree().get_first_node_in_group("sonido_juego")
	if sonido != null:
		sonido.ambiente.stop()       # despues del golpe, silencio
	for p: Node3D in get_tree().get_nodes_in_group("paquetes_filtro"):
		_restos.append({"nodo": p, "vel": Vector3(randf_range(-3, 3), 5.0, -4.0),
			"giro": Vector3(4, 2, 5)})


func _estallar(centro: Vector3, escala: float) -> void:
	_particulas(centro, 16, 0.55, true, {
		"tam": 1.5 * escala, "vel": 3.2 * escala, "sube": 0.8, "aditivo": true,
		"rampa": [Color(1.0, 0.95, 0.75, 0.9), Color(1.0, 0.48, 0.10, 0.6),
			Color(0.5, 0.08, 0.02, 0.0)]})
	_particulas(centro, 12, 2.4, true, {
		"tam": 2.1 * escala, "vel": 1.5 * escala, "sube": 1.0, "aditivo": false,
		"rampa": [Color(0.16, 0.13, 0.12, 0.0), Color(0.09, 0.08, 0.09, 0.55),
			Color(0.05, 0.05, 0.06, 0.0)]})
	_particulas(centro, 40, 0.9, true, {
		"tam": 0.05, "vel": 8.5 * escala, "sube": -9.0, "aditivo": true, "chispa": true,
		"rampa": [Color(1.0, 0.95, 0.7), Color(1.0, 0.6, 0.15), Color(1.0, 0.3, 0.05, 0.0)]})


func _llama() -> Dictionary:
	return {"tam": 0.75, "vel": 0.35, "sube": 1.7, "aditivo": true,
		"rampa": [Color(1.0, 0.7, 0.25, 0.0), Color(1.0, 0.42, 0.08, 0.55),
			Color(0.4, 0.05, 0.0, 0.0)]}


func _particulas(donde: Vector3, cuantas: int, vida: float, golpe: bool, d: Dictionary) -> void:
	var p := CPUParticles3D.new()
	p.amount = cuantas
	p.lifetime = vida
	p.one_shot = golpe
	p.explosiveness = 0.95 if golpe else 0.0
	p.lifetime_randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 180.0 if golpe else 25.0
	p.initial_velocity_min = d["vel"] * 0.3
	p.initial_velocity_max = d["vel"]
	p.gravity = Vector3(0.0, d["sube"], 0.0)
	var rampa := Gradient.new()
	rampa.colors = PackedColorArray(d["rampa"])
	rampa.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.color_ramp = rampa
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if d["aditivo"]:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if d.get("chispa", false):
		# Un palito alineado con su velocidad: se lee como estela.
		var palo := BoxMesh.new()
		palo.size = Vector3(0.018, 0.22, 0.018)
		palo.material = mat
		p.mesh = palo
		p.particle_flag_align_y = true
	else:
		var hoja := QuadMesh.new()
		hoja.size = Vector2.ONE * float(d["tam"])
		mat.albedo_texture = _bola
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		hoja.material = mat
		p.mesh = hoja
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		p.angle_max = 360.0
		if golpe:
			var crece := Curve.new()
			crece.add_point(Vector2(0.0, 0.35))
			crece.add_point(Vector2(0.35, 0.9))
			crece.add_point(Vector2(1.0, 1.0))
			p.scale_amount_curve = crece
	add_child(p)
	p.global_position = donde
	p.emitting = true


func _destello(donde: Vector3, energia: float) -> void:
	var luz := _luces[_luz]
	_luz = (_luz + 1) % _luces.size()
	luz.global_position = donde
	luz.light_energy = energia


func _mover_restos(delta: float) -> void:
	for i in range(_restos.size() - 1, -1, -1):
		var r: Dictionary = _restos[i]
		if not is_instance_valid(r["nodo"]):
			_restos.remove_at(i)
			continue
		var nodo: Node3D = r["nodo"]
		var vel: Vector3 = r["vel"]
		vel.y -= GRAVEDAD * delta
		nodo.position += vel * delta
		nodo.rotation += (r["giro"] as Vector3) * delta
		if nodo.position.y < 0.12 and vel.y < 0.0:
			nodo.position.y = 0.12
			if vel.y > -1.2:
				nodo.rotation = Vector3(0.0, nodo.rotation.y, PI * 0.5)  # queda de plano
				_restos.remove_at(i)
				continue
			vel = Vector3(vel.x * 0.55, -vel.y * 0.3, vel.z * 0.55)
			r["giro"] = (r["giro"] as Vector3) * 0.5
		r["vel"] = vel


func _sonar(clip: AudioStream, volumen: float, tono := 1.0) -> void:
	var voz := AudioStreamPlayer.new()
	voz.stream = clip
	voz.volume_db = volumen
	voz.pitch_scale = tono
	voz.bus = Buses.EFECTOS
	# La cola de la explosion sigue sonando bajo el resultado.
	voz.process_mode = Node.PROCESS_MODE_ALWAYS if clip == EXPLOSION_FINAL \
		else Node.PROCESS_MODE_PAUSABLE
	add_child(voz)
	voz.finished.connect(voz.queue_free)
	voz.play()


# --------------------------------------------------------------- trocear
func _trocear() -> void:
	## En el modelo los diez racks son una sola malla. Aqui se reparte en
	## diez armazones y siete bandejas por armazon, para que cada pieza
	## pueda volar por su cuenta. Se hace al caer y no al cargar: jugando,
	## una malla se dibuja mas barata que ochenta.
	var degradado := Gradient.new()
	degradado.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	degradado.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var bola := GradientTexture2D.new()
	bola.gradient = degradado
	bola.fill = GradientTexture2D.FILL_RADIAL
	bola.fill_from = Vector2(0.5, 0.5)
	bola.fill_to = Vector2(1.0, 0.5)
	bola.width = 128
	bola.height = 128
	_bola = bola
	_quemado = StandardMaterial3D.new()
	_quemado.albedo_color = Color(0.05, 0.045, 0.045)
	_quemado.roughness = 0.95

	var racks := sala.find_child("Racks", true, false) as MeshInstance3D
	var piezas := {}             # [lado, fila, bandeja] -> {material: SurfaceTool}
	for s in range(racks.mesh.get_surface_count()):
		var material := racks.mesh.surface_get_material(s)
		var en_bandeja := material.resource_name in ["Liston", "Led"]
		if material.resource_name == "Led":
			material = material.duplicate()
			material.albedo_color = Color(1.0, 0.12, 0.1)
			material.emission = Color(1.0, 0.12, 0.1)
		var datos := racks.mesh.surface_get_arrays(s)
		var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
		for t in range(0, indices.size(), 3):
			var medio := (puntos[indices[t]] + puntos[indices[t + 1]] + puntos[indices[t + 2]]) / 3.0
			var lado := 1 if medio.x > 0.0 else -1
			var fila := clampi(roundi((medio.z - FILA_Z) / PASO_Z), 0, 4)
			var bandeja := clampi(roundi((medio.y - BANDEJA_Y) / PASO_BANDEJA), 0, 6) \
				if en_bandeja else -1
			var clave := [lado, fila, bandeja]
			if not piezas.has(clave):
				piezas[clave] = {}
			if not piezas[clave].has(material):
				var nuevo := SurfaceTool.new()
				nuevo.begin(Mesh.PRIMITIVE_TRIANGLES)
				nuevo.set_material(material)
				piezas[clave][material] = nuevo
			var st: SurfaceTool = piezas[clave][material]
			var origen := _origen(clave)
			for k in range(3):
				st.set_normal(normales[indices[t + k]])
				st.add_vertex(puntos[indices[t + k]] - origen)
	for clave: Array in piezas:
		var malla := ArrayMesh.new()
		for st: SurfaceTool in piezas[clave].values():
			st.commit(malla)
		var nodo := MeshInstance3D.new()
		nodo.mesh = malla
		add_child(nodo)
		nodo.position = _origen(clave)
		var cual := Vector2i(clave[0], clave[1])
		if not servidores.has(cual):
			servidores[cual] = {"cuerpo": null, "bandejas": []}
		if clave[2] < 0:
			servidores[cual]["cuerpo"] = nodo
		else:
			servidores[cual]["bandejas"].append(nodo)
	racks.hide()


func _origen(clave: Array) -> Vector3:
	## El armazon gira sobre su canto; la bandeja, sobre su centro.
	var y: float = 0.0 if clave[2] < 0 else BANDEJA_Y + PASO_BANDEJA * clave[2]
	return Vector3(clave[0] * BORDE_X, y, FILA_Z + PASO_Z * clave[1])
