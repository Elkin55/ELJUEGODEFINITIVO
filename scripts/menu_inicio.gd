extends Control

## Menu de inicio.
##
## El fondo es la zona elegida, en marcha: en la 01 la cinta trae archivos
## y cada uno se va a su salida, asi que el menu ya ensena de que va el
## juego. El texto y los paneles los pinta menu_lienzo.gd.

const SONIDO := preload("res://scripts/audio/sonido_juego.gd")
const PAQUETE := preload("res://escenas/PaqueteFiltro.tscn")

## Puntos de vista del fondo: la camara va saltando entre ellos y en cada
## uno deriva despacio, como un timelapse del escenario.
const VISTAS := [
	{"de": Vector3(-11.0, 5.5, 13.0), "a": Vector3(0.0, 1.2, 0.0)},
	{"de": Vector3(0.0, 9.5, -14.0), "a": Vector3(0.0, 0.5, 0.0)},
	{"de": Vector3(7.0, 3.0, 12.5), "a": Vector3(-3.0, 1.0, -2.0)},
]
const DURACION_VISTA := 6.5

## La zona 01 es el filtro perimetral. El nivel de la cinta de compuertas
## (Nivel_Sala.tscn) sigue en el repositorio sin tocar: si el equipo decide
## volver atras, basta con devolver esa ruta.
const OPCIONES: Array[Dictionary] = [
	{
		"texto": "Filtro perimetral", "escena": "res://escenas/Nivel_Filtro.tscn",
		"nota": "Revisa cada archivo y mándalo a su salida.",
		"controles": [
			[["IZQ", "ARR", "DER", "ABA"], "Mandar el archivo"],
			[["ESC"], "Pausa"],
		],
	},
	{
		"texto": "Zona de combate", "escena": "res://escenas/Nivel_Arena.tscn",
		"nota": "Limpia de malware el interior de la red.",
		"controles": [
			[["W", "A", "S", "D"], "Moverse"],
			[["CLIC"], "Atacar"],
			[["1", "…", "6"], "Cambiar de arma"],
			[["R"], "Recargar"],
			[["ESC"], "Pausa"],
		],
	},
	{"texto": "Ajustes"},
	{"texto": "Salir"},
]
const AJUSTES := 2
const SALIR := 3

@onready var lienzo: Control = $Lienzo
@onready var fondo: ColorRect = $Fondo
@onready var camara: Camera3D = $Fondo3D/Camara
@onready var filtro: Node3D = $Fondo3D/Filtro
@onready var arena: Node3D = $Fondo3D/Arena
@onready var entorno: WorldEnvironment = $Fondo3D/Entorno
@onready var ajustes: Control = $Ajustes

@export var ambiente_filtro: Environment
@export var ambiente_arena: Environment

var elegido := 0
var entrando := false
var vista := 0
var tiempo_vista := 0.0
var zona_vista := -1
var _reloj := 0.0
var _parada := 0.0
var _paquete: PaqueteFiltro
var _corte: Tween


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SONIDO.iniciar(self, "lobby")
	lienzo.poner(OPCIONES)
	ajustes.cerrado.connect(func() -> void: lienzo.show())
	_poner_zona(0)


# ------------------------------------------------------------------ fondo
func _poner_zona(zona: int) -> void:
	zona_vista = zona
	filtro.visible = zona == 0
	arena.visible = zona == 1
	entorno.environment = ambiente_filtro if zona == 0 else ambiente_arena
	tiempo_vista = 0.0
	_mover_camara()


func _cambiar_zona(zona: int) -> void:
	## Un parpadeo a negro muy corto entre las dos zonas.
	if zona == zona_vista:
		return
	zona_vista = zona
	if _corte != null:
		_corte.kill()
	_corte = create_tween()
	_corte.tween_property(fondo, "modulate:a", 1.0, 0.08)
	_corte.tween_callback(_poner_zona.bind(zona))
	_corte.tween_property(fondo, "modulate:a", 0.0, 0.14)


func _process(p: float) -> void:
	_reloj += p
	tiempo_vista += p
	_mover_camara()
	if filtro.visible:
		_cinta(p)


func _mover_camara() -> void:
	if filtro.visible:
		# Desplazada para que la mesa quede a la derecha del texto.
		camara.fov = 68.0
		camara.position = Vector3(0.12 * sin(_reloj * 0.25), 2.0, 1.5)
		camara.rotation_degrees = Vector3(-13.0, 17.0 + 1.2 * sin(_reloj * 0.19), 0.0)
		return
	if tiempo_vista >= DURACION_VISTA:
		tiempo_vista = 0.0
		vista = (vista + 1) % VISTAS.size()
	var avance := tiempo_vista / DURACION_VISTA
	var de: Vector3 = VISTAS[vista]["de"]
	var a: Vector3 = VISTAS[vista]["a"]
	var giro := deg_to_rad(lerpf(-6.0, 6.0, avance))
	camara.fov = 60.0
	camara.position = (de - a).rotated(Vector3.UP, giro) * lerpf(1.06, 0.94, avance) + a
	camara.look_at(a, Vector3.UP)


func _cinta(p: float) -> void:
	## Un archivo cada vez: llega, para un momento y se va a su salida.
	if is_instance_valid(_paquete):
		if not _paquete.en_mesa():
			_parada = 0.0
			return
		_parada += p
		if not _paquete.resuelto and _parada > 0.8:
			var destino := _paquete.destino_correcto()
			_paquete.resolver(destino, true)
			filtro.encender(destino)
		return
	_paquete = PAQUETE.instantiate()
	filtro.add_child(_paquete)
	_paquete.position = Vector3(0.0, 1.23, -11.3)
	_paquete.espera = true
	_paquete.componer(randi_range(0, 7), 3.2, -2.62)


# ----------------------------------------------------------------- mandos
func _marcar(i: int) -> void:
	if entrando or i < 0 or i == elegido:
		return
	SONIDO.emitir(self, "seleccion")
	elegido = i
	lienzo.elegir(i)
	if OPCIONES[i].has("escena"):
		_cambiar_zona(i)


func _aceptar() -> void:
	if entrando:
		return
	SONIDO.emitir(self, "confirmar")
	match elegido:
		AJUSTES:
			lienzo.hide()
			ajustes.abrir()
		SALIR:
			get_tree().quit()
		_:
			_entrar()


func _entrar() -> void:
	entrando = true
	set_process_unhandled_input(false)
	await Fundido.cambiar(self, OPCIONES[elegido]["escena"])


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion:
		_marcar(lienzo.banda_en(evento.position))
	elif evento is InputEventMouseButton and evento.pressed \
			and evento.button_index == MOUSE_BUTTON_LEFT:
		var i: int = lienzo.banda_en(evento.position)
		if i >= 0:
			_marcar(i)
			_aceptar()


func _unhandled_input(evento: InputEvent) -> void:
	if ajustes.visible or not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_UP, KEY_W:
			_marcar(maxi(0, elegido - 1))
		KEY_DOWN, KEY_S:
			_marcar(mini(OPCIONES.size() - 1, elegido + 1))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_aceptar()
		KEY_ESCAPE:
			# La primera vez solo se pone encima de Salir: cerrar el juego
			# por una pulsacion de mas no se puede deshacer.
			if elegido == SALIR:
				_aceptar()
			else:
				_marcar(SALIR)
