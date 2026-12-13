extends Node

const CLIPS := {
	"paso_metal": -15.0, "paso_concreto": -14.0, "recarga": -10.0,
	"salto": -16.0, "aterrizaje": -13.0, "dash": -13.0, "deslizamiento": -16.0,
	"golpe": -12.0, "cuchillo": -12.0, "impacto": -11.0, "robot_apagado": -12.0,
	"recoger": -12.0, "entrega": -10.0, "error": -14.0, "oleada": -13.0,
	"seleccion": -18.0, "confirmar": -12.0, "cambio_arma": -15.0,
	"disparo": -7.0, "muerte": -7.0, "depositar_paquete": -10.0,
	"aparicion_killer": -12.0, "aparicion_tirador": -11.0, "aparicion_tanque": -9.0,
}
const AUDIO := {
	"paso_metal": preload("res://audio/paso_metal.wav"),
	"paso_concreto": preload("res://audio/paso_concreto.wav"),
	"recarga": preload("res://audio/recarga.wav"),
	"salto": preload("res://audio/salto.wav"),
	"aterrizaje": preload("res://audio/aterrizaje.wav"),
	"dash": preload("res://audio/dash.wav"),
	"deslizamiento": preload("res://audio/deslizamiento.wav"),
	"golpe": preload("res://audio/puniete.wav"),
	"cuchillo": preload("res://audio/cuchillo.wav"),
	"impacto": preload("res://audio/impacto.wav"),
	"robot_apagado": preload("res://audio/robot_apagado.wav"),
	"recoger": preload("res://audio/recoger.wav"),
	"entrega": preload("res://audio/entrega.wav"),
	"error": preload("res://audio/error.wav"),
	"oleada": preload("res://audio/oleada.wav"),
	"seleccion": preload("res://audio/seleccion.wav"),
	"confirmar": preload("res://audio/confirmar.wav"),
	"cambio_arma": preload("res://audio/cambio_arma.wav"),
	"disparo": preload("res://audio/disparo.wav"),
	"muerte": preload("res://audio/muerte.wav"),
	"depositar_paquete": preload("res://audio/depositar_paquete.wav"),
	"aparicion_killer": preload("res://audio/aparicion_killer.wav"),
	"aparicion_tirador": preload("res://audio/aparicion_tirador.wav"),
	"aparicion_tanque": preload("res://audio/aparicion_tanque.wav"),
}
const FONDOS := {
	"lobby": preload("res://audio/ambiente_lobby.wav"),
	"sala": preload("res://audio/ambiente_sala.wav"),
	"arena": preload("res://audio/ambiente_arena.wav"),
}
const AMBIENTES := {"lobby": -25.0, "sala": -29.0, "arena": -30.0}

const APARICIONES := {
	"res://escenas/Enemigo_Killer.tscn": "aparicion_killer",
	"res://escenas/Enemigo_Tirador.tscn": "aparicion_tirador",
	"res://escenas/Enemigo_Tanque.tscn": "aparicion_tanque",
	"res://escenas/richard/BotKillerV2.tscn": "aparicion_killer",
	"res://escenas/richard/BotTiradorV2.tscn": "aparicion_tirador",
	"res://escenas/richard/BotTanqueV2.tscn": "aparicion_tanque",
}

var avisos: Dictionary = {}
var modo := ""
var jugador: CharacterBody3D
var ambiente: AudioStreamPlayer
var voz_muerte: AudioStreamPlayer
var voz_deposito: AudioStreamPlayer
var voces: Array[AudioStreamPlayer] = []
var clips: Dictionary = {}
var reproducciones: Dictionary = {}
var _registrados: Dictionary = {}
var _espaciales: Array[AudioStreamPlayer3D] = []
var _posicion_anterior := Vector3.ZERO
var _distancia_paso := 0.0
var _suelo_anterior := false
var _tuvo_suelo := false
var _tiempo_aire := 0.0
var _dash_anterior := false
var _desliz_anterior := false
var _paquete_anterior := 0
var _vida_anterior := 0
var _fallecido := false
var _ultimo_ui := -1000
var _ultimo_tic := -1000
var _agache: Tween

static func iniciar(origen: Node, tipo: String) -> void:
	if origen.get_tree().get_first_node_in_group("sonido_juego") != null:
		return
	var sistema: Node = load("res://escenas/SonidoMundo.tscn").instantiate()
	origen.add_child(sistema)
	sistema.configurar(origen, tipo)

static func emitir(origen: Node, evento: String, tono: float = 1.0, ganancia: float = 0.0) -> void:
	var sistema := origen.get_tree().get_first_node_in_group("sonido_juego")
	if sistema != null:
		if sistema.modo == "arena":
			if evento == "golpe" and origen.get("actual") == 1:
				evento = "cuchillo"
			elif evento == "disparo" and origen.get("actual") == 3:
				tono = 0.65
		sistema.reproducir(evento, tono, ganancia)

func _ready() -> void:
	add_to_group("sonido_juego")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 10
	Buses.montar()
	for evento: String in CLIPS:
		clips[evento] = AUDIO[evento]
	for i in range(16):
		var voz := AudioStreamPlayer.new()
		voz.name = "Efecto%d" % i
		voz.process_mode = Node.PROCESS_MODE_ALWAYS if i >= 12 else Node.PROCESS_MODE_PAUSABLE
		## Las cuatro ultimas son las de interfaz (ver reproducir).
		voz.bus = Buses.INTERFAZ if i >= 12 else Buses.EFECTOS
		add_child(voz)
		voces.append(voz)
	for evento: String in CLIPS:
		if not evento.begins_with("aparicion_"):
			continue
		var aviso := AudioStreamPlayer.new()
		aviso.name = "Aviso_" + evento.trim_prefix("aparicion_")
		aviso.process_mode = Node.PROCESS_MODE_PAUSABLE
		aviso.stream = clips[evento]
		aviso.volume_db = CLIPS[evento]
		aviso.bus = Buses.INTERFAZ
		add_child(aviso)
		avisos[evento] = aviso
	voz_deposito = AudioStreamPlayer.new()
	voz_deposito.name = "DepositoPaquete"
	voz_deposito.process_mode = Node.PROCESS_MODE_PAUSABLE
	voz_deposito.stream = clips["depositar_paquete"]
	voz_deposito.volume_db = CLIPS["depositar_paquete"]
	voz_deposito.bus = Buses.EFECTOS
	add_child(voz_deposito)
	voz_muerte = AudioStreamPlayer.new()
	voz_muerte.name = "Muerte"
	voz_muerte.bus = Buses.INTERFAZ
	add_child(voz_muerte)
	ambiente = AudioStreamPlayer.new()
	ambiente.name = "Ambiente"
	ambiente.process_mode = Node.PROCESS_MODE_PAUSABLE
	ambiente.bus = Buses.MUSICA
	add_child(ambiente)
	var opciones := get_node_or_null("/root/Opciones")
	if opciones != null:
		opciones.cambiaron.connect(_aplicar_volumen)
	_aplicar_volumen()
	get_tree().node_added.connect(_nodo_agregado)

func configurar(origen: Node, tipo: String) -> void:
	modo = tipo
	if origen is CharacterBody3D:
		jugador = origen
		_posicion_anterior = jugador.global_position
		_vida_anterior = int(jugador.get("vida"))
		jugador.connect("vida_cambiada", _vida_cambiada)
		jugador.connect("murio", _morir)
		if jugador.has_signal("salto_doble"):
			jugador.connect("salto_doble", func(): reproducir("salto", 1.3))
	var bucle: AudioStreamWAV = FONDOS[modo].duplicate()
	bucle.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bucle.loop_end = roundi(bucle.get_length() * bucle.mix_rate)
	ambiente.stream = bucle
	ambiente.volume_db = -60.0
	ambiente.play()
	create_tween().tween_property(ambiente, "volume_db", AMBIENTES[modo], 0.8)
	call_deferred("_conectar_escena")

func _aplicar_volumen() -> void:
	var opciones := get_node_or_null("/root/Opciones")
	if opciones != null:
		opciones.aplicar_audio()
	else:
		Buses.maestro(0.8)

func reproducir(evento: String, tono: float = 1.0, ganancia: float = 0.0) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not clips.has(evento):
		return
	var ui := evento in ["seleccion", "confirmar", "error"]
	if _fallecido and not ui:
		return
	if evento == "depositar_paquete":
		if get_tree().paused or not voz_deposito.is_inside_tree():
			return
		voz_deposito.stop()
		voz_deposito.play()
		reproducciones[evento] = int(reproducciones.get(evento, 0)) + 1
		return
	if avisos.has(evento):
		var aviso: AudioStreamPlayer = avisos[evento]
		if get_tree().paused or aviso.playing or not aviso.is_inside_tree():
			return
		aviso.play()
		_agachar(aviso.stream.get_length())
		reproducciones[evento] = int(reproducciones.get(evento, 0)) + 1
		return
	if evento == "oleada":
		_agachar(0.9)
	var inicio := 12 if ui else 0
	var final := 16 if ui else 12
	var voz: AudioStreamPlayer = voces[inicio]
	for i in range(inicio, final):
		if not voces[i].playing:
			voz = voces[i]
			break
	if not voz.is_inside_tree():
		return
	voz.stop()
	voz.stream = clips[evento]
	voz.pitch_scale = clampf(tono, 0.6, 1.6)
	voz.volume_db = float(CLIPS[evento]) + ganancia
	voz.play()
	reproducciones[evento] = int(reproducciones.get(evento, 0)) + 1

func _agachar(segundos: float) -> void:
	## Baja el ambiente mientras suena un aviso y lo devuelve despues.
	## Sin esto el zumbido de fondo compite con la voz que avisa de que
	## acaba de entrar un robot, y las dos se pierden.
	if ambiente == null or not ambiente.playing or not AMBIENTES.has(modo):
		return
	var base: float = AMBIENTES[modo]
	if _agache != null and _agache.is_valid():
		_agache.kill()
	_agache = create_tween()
	_agache.tween_property(ambiente, "volume_db", base - 7.0, 0.12)
	_agache.tween_interval(maxf(segundos, 0.2))
	_agache.tween_property(ambiente, "volume_db", base, 0.5)


func _tic_impacto(critico: bool) -> void:
	## El tic seco al confirmar un impacto. Es el refuerzo que mas se
	## nota en un shooter: sin el, disparar a un robot a diez metros no
	## se distingue de fallar. Con freno, que la ametralladora dispara
	## mas rapido de lo que el oido separa dos clics.
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_tic < 55:
		return
	_ultimo_tic = ahora
	reproducir("seleccion", 1.75 if critico else 1.45, -4.0)


func _sonido_posicional(evento: String, posicion: Vector3) -> void:
	if _fallecido or get_tree().paused:
		return
	for i in range(_espaciales.size() - 1, -1, -1):
		if not is_instance_valid(_espaciales[i]):
			_espaciales.remove_at(i)
	if _espaciales.size() >= 12:
		return
	var voz := AudioStreamPlayer3D.new()
	voz.process_mode = Node.PROCESS_MODE_PAUSABLE
	voz.top_level = true
	voz.bus = Buses.EFECTOS
	voz.stream = clips[evento]
	voz.volume_db = float(CLIPS[evento])
	voz.max_distance = 30.0
	voz.unit_size = 4.0
	voz.pitch_scale = randf_range(0.94, 1.06)
	add_child(voz)
	voz.global_position = posicion
	_espaciales.append(voz)
	voz.finished.connect(voz.queue_free)
	voz.play()
	reproducciones[evento] = int(reproducciones.get(evento, 0)) + 1

func _physics_process(delta: float) -> void:
	if not is_instance_valid(jugador) or _fallecido:
		return
	var ahora := jugador.global_position
	var recorrido := Vector2(ahora.x - _posicion_anterior.x, ahora.z - _posicion_anterior.z).length()
	_posicion_anterior = ahora
	if get_tree().paused:
		_distancia_paso = 0.0
		return
	var suelo := jugador.is_on_floor()
	var dash := float(jugador.get("dash_restante")) > 0.0
	var desliz: bool = modo == "arena" and jugador.get("deslizando") == true
	if dash and not _dash_anterior:
		reproducir("dash", randf_range(0.95, 1.05))
	if desliz and not _desliz_anterior:
		reproducir("deslizamiento")
	if not suelo:
		_tiempo_aire += delta
		if _suelo_anterior and jugador.velocity.y > 2.0 and not dash:
			reproducir("salto")
	elif not _suelo_anterior:
		if _tuvo_suelo and _tiempo_aire > 0.18:
			reproducir("aterrizaje", randf_range(0.94, 1.04))
		_tiempo_aire = 0.0
		_tuvo_suelo = true
	if suelo and not dash and not desliz and recorrido > 0.001 and recorrido < 2.0:
		_distancia_paso += recorrido
		if _distancia_paso >= (3.1 if modo == "arena" else 2.8):
			_distancia_paso = 0.0
			reproducir("paso_concreto" if modo == "arena" else "paso_metal", randf_range(0.9, 1.1))
	else:
		_distancia_paso = 0.0
	if modo == "sala":
		var paquete: Object = jugador.get("paquete_cargado")
		var identificador := paquete.get_instance_id() if is_instance_valid(paquete) else 0
		if identificador != 0 and identificador != _paquete_anterior:
			reproducir("recoger")
		_paquete_anterior = identificador
	_suelo_anterior = suelo
	_dash_anterior = dash
	_desliz_anterior = desliz

func _vida_cambiada(actual: int, _maxima: int) -> void:
	if actual < _vida_anterior and actual > 0:
		reproducir("impacto", randf_range(0.92, 1.05))
	_vida_anterior = actual

func _morir() -> void:
	if _fallecido:
		return
	_fallecido = true
	ambiente.stop()
	voz_deposito.stop()
	for voz in voces:
		voz.stop()
	for aviso: AudioStreamPlayer in avisos.values():
		aviso.stop()
	for voz in _espaciales:
		if is_instance_valid(voz):
			voz.stop()
	voz_muerte.stream = clips["muerte"]
	voz_muerte.volume_db = CLIPS["muerte"]
	voz_muerte.play()
	reproducciones["muerte"] = int(reproducciones.get("muerte", 0)) + 1

func _nodo_agregado(nodo: Node) -> void:
	if nodo.is_node_ready():
		_registrar.call_deferred(nodo)
	else:
		nodo.ready.connect(_registrar.bind(nodo), CONNECT_ONE_SHOT)

func _conectar_escena() -> void:
	var escena: Node = self
	while escena.get_parent() != get_tree().root:
		escena = escena.get_parent()
	_recorrer(escena)

func _recorrer(nodo: Node) -> void:
	_registrar(nodo)
	for hijo in nodo.get_children():
		_recorrer(hijo)

func _registrar(nodo: Node) -> void:
	if not is_instance_valid(nodo) or _registrados.has(nodo.get_instance_id()):
		return
	_registrados[nodo.get_instance_id()] = true
	if nodo is BaseButton:
		nodo.mouse_entered.connect(_ui_hover.bind(nodo))
		nodo.focus_entered.connect(_ui_hover.bind(nodo))
		nodo.pressed.connect(func(): reproducir("confirmar"))
	if nodo.is_in_group("enemigos") and nodo.has_signal("murio"):
		nodo.connect("murio", _enemigo_murio)
		if modo == "arena" and APARICIONES.has(nodo.scene_file_path):
			reproducir(APARICIONES[nodo.scene_file_path])
	if modo == "sala" and nodo.has_signal("paquete_entregado"):
		nodo.connect("paquete_entregado", _paquete_depositado)
	if nodo.has_signal("estado_paquete"):
		nodo.connect("estado_paquete", _estado_paquete)
	if nodo.has_signal("oleada_empezo"):
		nodo.connect("oleada_empezo", func(_numero: int): reproducir("oleada"))
	if nodo.has_signal("arena_superada"):
		nodo.connect("arena_superada", func(): reproducir("entrega"))
	if nodo.has_signal("golpe_confirmado"):
		nodo.connect("golpe_confirmado", _tic_impacto)

func _ui_hover(boton: BaseButton) -> void:
	if boton.is_visible_in_tree() and not boton.disabled:
		var ahora := Time.get_ticks_msec()
		if ahora - _ultimo_ui > 65:
			reproducir("seleccion")
			_ultimo_ui = ahora

func _enemigo_murio(enemigo: Node3D) -> void:
	if is_instance_valid(enemigo):
		_sonido_posicional("robot_apagado", enemigo.global_position)

func _paquete_depositado(_compuerta: Node3D, _paquete: Node, _correcto: bool, _creditos_base: int) -> void:
	reproducir("depositar_paquete")

func _estado_paquete(mensaje: String, _color: Color) -> void:
	if "INCORRECTA" in mensaje or "PERDIDO" in mensaje:
		reproducir("error")
	elif mensaje.begins_with("NIVEL "):
		reproducir("oleada", 1.2, -4.0)