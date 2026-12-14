extends Control

## Menu de inicio: el puesto de control del firewall.
##
## Toda la parte visual la pinta menu_lienzo.gd. Aqui queda lo que pasa:
## que zona esta elegida, el registro que se escribe solo, el timelapse
## del fondo y el salto a la escena.

## La zona 01 pasa a ser el filtro perimetral. El nivel de la cinta de
## compuertas (Nivel_Sala.tscn) sigue en el repositorio sin tocar: si el
## equipo decide volver atras, basta con devolver esta ruta.
const ESCENA_SALA := "res://escenas/Nivel_Filtro.tscn"
const ESCENA_ARENA := "res://escenas/Nivel_Arena.tscn"

## Puntos de vista del fondo: la camara va saltando entre ellos y en cada
## uno deriva despacio, como un timelapse del escenario.
const VISTAS := [
	{"de": Vector3(-11.0, 5.5, 13.0), "a": Vector3(0.0, 1.2, 0.0)},
	{"de": Vector3(13.5, 2.2, -6.0), "a": Vector3(-2.0, 2.0, 2.0)},
	{"de": Vector3(0.0, 9.5, -14.0), "a": Vector3(0.0, 0.5, 0.0)},
	{"de": Vector3(-13.0, 1.6, -11.0), "a": Vector3(3.0, 2.5, 3.0)},
	{"de": Vector3(7.0, 3.0, 12.5), "a": Vector3(-3.0, 1.0, -2.0)},
]
const DURACION_VISTA := 6.5

const ZONAS := [
	{
		"num": "01", "nombre": "FILTRO PERIMETRAL",
		"texto": "Lee la cabecera. Deja pasar lo limpio, quema lo demas.",
		"modo": "3RA PERSONA", "amenaza": "MEDIA",
		"color": Color(0.0, 0.94, 0.82),
	},
	{
		"num": "02", "nombre": "ZONA DE COMBATE",
		"texto": "Cinco armas contra el malware. Ya esta dentro.",
		"modo": "1RA PERSONA", "amenaza": "CRITICA",
		"color": Color(1.0, 0.18, 0.53),
	},
]

## Lineas que se escriben solas al arrancar. Es ambientacion, pero
## tambien dice de que va el juego sin un tutorial.
const ARRANQUE := [
	"> montando nodo local ... ok",
	"> leyendo tabla de paquetes ... 1482 entradas",
	"> zona_01 cinta de clasificacion ... en linea",
	"> zona_02 perimetro ... INTRUSION DETECTADA",
	"> esperando operador",
]

@onready var lienzo: Control = $Lienzo
@onready var fondo: ColorRect = $Fondo
@onready var consola: ColorRect = $Consola
@onready var camara: Camera3D = $Fondo3D/Camara

var elegido := 0
var entrando := false
var vista := 0
var tiempo_vista := 0.0
var escritas: Array[String] = []
var linea := 0
var letra := 0
var espera_letra := 0.0
var fallo := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	preload("res://scripts/audio/sonido_juego.gd").iniciar(self, "lobby")
	var lista: Array[Dictionary] = []
	for z in ZONAS:
		lista.append(z)
	lienzo.zonas = lista
	lienzo.elegir(0)


func _process(p: float) -> void:
	_mover_fondo(p)
	_escribir(p)
	if fallo > 0.0:
		fallo = maxf(0.0, fallo - p * 5.0)
		_poner_fallo(fallo)


func _escribir(p: float) -> void:
	## El registro se escribe letra a letra. Un bloque de texto que
	## aparece entero no se lee; uno que se escribe, si.
	if linea >= ARRANQUE.size():
		return
	espera_letra -= p
	if espera_letra > 0.0:
		return
	espera_letra = 0.018
	letra += 1
	var actual: String = ARRANQUE[linea]
	if letra >= actual.length():
		escritas.append(actual)
		if escritas.size() > 4:
			escritas.pop_front()
		linea += 1
		letra = 0
		espera_letra = 0.35
		lienzo.poner_registro(escritas, "")
		return
	lienzo.poner_registro(escritas, actual.substr(0, letra))


func _mover_fondo(p: float) -> void:
	if camara == null:
		return
	tiempo_vista += p
	if tiempo_vista >= DURACION_VISTA:
		tiempo_vista = 0.0
		vista = (vista + 1) % VISTAS.size()
	var v: Dictionary = VISTAS[vista]
	var avance := tiempo_vista / DURACION_VISTA
	# Deriva lenta: la camara gira un poco y se acerca mientras dura la toma.
	var de: Vector3 = v["de"]
	var a: Vector3 = v["a"]
	var giro := deg_to_rad(lerpf(-6.0, 6.0, avance))
	var pos := (de - a).rotated(Vector3.UP, giro) * lerpf(1.06, 0.94, avance) + a
	# Al cambiar de toma se desliza en vez de cortar en seco.
	var mezcla: float = 2.5 * p if tiempo_vista > 0.25 else 1.0
	camara.position = camara.position.lerp(pos, minf(mezcla, 1.0))
	camara.look_at(a, Vector3.UP)


func _marcar(i: int) -> void:
	if entrando or i == elegido:
		return
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "seleccion")
	elegido = i
	lienzo.elegir(i)
	# Cambiar de zona sacude la pantalla un instante: el monitor acusa el
	# cambio de canal. Es el unico sitio donde se usa el fallo.
	fallo = 1.0


func _poner_fallo(valor: float) -> void:
	var mat := consola.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("fallo", valor * 0.8)


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion:
		var i: int = lienzo.banda_en(evento.position)
		if i >= 0:
			_marcar(i)
	elif evento is InputEventMouseButton and evento.pressed \
			and evento.button_index == MOUSE_BUTTON_LEFT:
		var i: int = lienzo.banda_en(evento.position)
		if i >= 0:
			_marcar(i)
			_entrar()


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_UP, KEY_W, KEY_LEFT, KEY_A:
			_marcar(maxi(0, elegido - 1))
		KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D:
			_marcar(mini(ZONAS.size() - 1, elegido + 1))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_entrar()
		KEY_ESCAPE:
			get_tree().quit()


func _entrar() -> void:
	if entrando:
		return
	entrando = true
	preload("res://scripts/audio/sonido_juego.gd").emitir(self, "confirmar")
	var destino := ESCENA_SALA if elegido == 0 else ESCENA_ARENA
	set_process_unhandled_input(false)
	fallo = 1.0
	var t := create_tween()
	t.tween_property(fondo, "modulate:a", 1.0, 0.22)
	await t.finished
	await Fundido.cambiar(self, destino)
