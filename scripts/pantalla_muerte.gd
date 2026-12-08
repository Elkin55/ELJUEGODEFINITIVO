extends CanvasLayer

## Pantalla de muerte de la zona de combate.
##
## Aparece con un fundido, congela el juego y muestra como fue la
## partida. Sustituye al texto suelto que antes pintaba el HUD.

const MENU := "res://escenas/MenuInicio.tscn"

@onready var velo: ColorRect = $Caja/Velo
@onready var marco: Panel = $Caja/Marco
@onready var titulo: Label = $Caja/Centro/Titulo
@onready var resumen: Label = $Caja/Centro/Resumen
@onready var reintentar: Button = $Caja/Centro/Reintentar
@onready var salir: Button = $Caja/Centro/Salir
@onready var caja: Control = $Caja

var oleadas: Node
var jugador: Node
var mostrada := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	caja.visible = false
	reintentar.pressed.connect(_reintentar)
	salir.pressed.connect(_salir)
	await get_tree().process_frame
	# Admite también una escena de demostración que compone el nivel oficial.
	oleadas = get_tree().current_scene.find_child("Oleadas", true, false)
	var lista := get_tree().get_nodes_in_group("jugador")
	if lista.is_empty():
		return
	jugador = lista[0]
	if jugador.has_signal("murio"):
		jugador.murio.connect(mostrar)


func mostrar() -> void:
	if mostrada:
		return
	mostrada = true
	resumen.text = _resumen()
	caja.visible = true
	velo.modulate.a = 0.0
	marco.modulate.a = 0.0
	titulo.modulate.a = 0.0

	# Entra con fundido: de golpe se siente como un error del juego,
	# no como el final de la partida.
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(velo, "modulate:a", 1.0, 0.45)
	t.parallel().tween_property(titulo, "modulate:a", 1.0, 0.7).set_delay(0.15)
	t.parallel().tween_property(marco, "modulate:a", 1.0, 0.5).set_delay(0.3)
	await t.finished

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	reintentar.grab_focus()


func _resumen() -> String:
	var oleada := 0
	var abatidos := 0
	if oleadas != null:
		oleada = oleadas.get("oleada_actual")
		# El director de Richard no lleva "abatidos": lleva su propio
		# diccionario "bajas" para no pagar dos veces por el mismo enemigo.
		# Se mira ese primero para que el resumen valga con los dos.
		var bajas = oleadas.get("bajas")
		if bajas is Dictionary:
			abatidos = (bajas as Dictionary).size()
		elif oleadas.get("abatidos") != null:
			abatidos = oleadas.get("abatidos")
	var creditos := 0
	var c := get_node_or_null("/root/Creditos")
	if c != null:
		creditos = c.total
	return "OLEADA ALCANZADA   %d\nINTRUSOS ABATIDOS   %d\nCREDITOS   %d" % [
		oleada, abatidos, creditos]


func _reintentar() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await Fundido.recargar(self)


func _salir() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await Fundido.cambiar(self, MENU)


func _unhandled_input(e: InputEvent) -> void:
	if not caja.visible:
		return
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_salir()
