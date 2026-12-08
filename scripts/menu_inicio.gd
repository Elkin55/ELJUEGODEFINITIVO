extends Control

## Menu de inicio. Dos mecanicas: la de clasificar paquetes (tipo Overcooked)
## y la de combate en primera persona. Navegable con raton y con teclado.

const ESCENA_SALA := "res://escenas/Nivel_Sala.tscn"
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

@onready var tarjetas: Array[Control] = [$Centro/Modos/Clasificar, $Centro/Modos/Combate]
@onready var fondo: ColorRect = $Fondo
@onready var camara: Camera3D = $Fondo3D/Camara

var elegido := 0
var entrando := false
var pulso := 0.0
var vista := 0
var tiempo_vista := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	preload("res://scripts/audio/sonido_juego.gd").iniciar(self, "lobby")
	for i in range(tarjetas.size()):
		var t := tarjetas[i]
		t.gui_input.connect(_on_tarjeta.bind(i))
		t.mouse_entered.connect(_marcar.bind(i))
	_marcar(0)


func _process(p: float) -> void:
	_mover_fondo(p)
	pulso += p * 2.6
	for i in range(tarjetas.size()):
		var objetivo := 1.0
		if i == elegido:
			objetivo = 1.04 + sin(pulso) * 0.012
		tarjetas[i].scale = tarjetas[i].scale.lerp(Vector2.ONE * objetivo, 12.0 * p)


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
	if entrando:
		return
	if i != elegido:
		preload("res://scripts/audio/sonido_juego.gd").emitir(self, "seleccion")
	elegido = i
	for j in range(tarjetas.size()):
		var marco: Panel = tarjetas[j].get_node("Marco")
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color(0.06, 0.03, 0.1, 0.92)
		estilo.border_width_left = 3
		estilo.border_width_top = 3
		estilo.border_width_right = 3
		estilo.border_width_bottom = 3
		estilo.corner_radius_top_left = 4
		estilo.corner_radius_top_right = 4
		estilo.corner_radius_bottom_left = 4
		estilo.corner_radius_bottom_right = 4
		if j == elegido:
			estilo.border_color = Color(0, 1, 0.88)
			estilo.bg_color = Color(0.09, 0.05, 0.16, 0.95)
			estilo.shadow_color = Color(0, 1, 0.88, 0.35)
			estilo.shadow_size = 18
		else:
			estilo.border_color = Color(0.35, 0.2, 0.5)
		marco.add_theme_stylebox_override("panel", estilo)


func _on_tarjeta(evento: InputEvent, i: int) -> void:
	if evento is InputEventMouseButton and evento.pressed \
			and evento.button_index == MOUSE_BUTTON_LEFT:
		_marcar(i)
		_entrar()


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_LEFT, KEY_A:
			_marcar(maxi(0, elegido - 1))
		KEY_RIGHT, KEY_D:
			_marcar(mini(tarjetas.size() - 1, elegido + 1))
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
	var t := create_tween()
	t.tween_property(fondo, "modulate:a", 1.0, 0.22)
	await t.finished
	get_tree().change_scene_to_file(destino)
