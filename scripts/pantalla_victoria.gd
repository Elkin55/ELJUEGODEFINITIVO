extends CanvasLayer

## Pantalla de victoria de la zona de combate.
##
## Hermana de PantallaMuerte: misma caja, mismos botones, mismo fundido.
## Cambia el color de acento, de magenta a cian, y el texto. Que las dos
## sean iguales de estructura no es pereza: es lo que hace que el jugador
## no tenga que volver a aprender donde esta cada boton segun como acabe
## la partida.
##
## Hasta ahora, al superar las cinco oleadas solo salia un texto encima
## del HUD y el juego seguia corriendo con la arena vacia.

const MENU := "res://escenas/MenuInicio.tscn"

@onready var velo: ColorRect = $Caja/Velo
@onready var marco: Panel = $Caja/Marco
@onready var titulo: Label = $Caja/Centro/Titulo
@onready var resumen: Label = $Caja/Centro/Resumen
@onready var otra: Button = $Caja/Centro/Otra
@onready var salir: Button = $Caja/Centro/Salir
@onready var caja: Control = $Caja

var oleadas: Node
var mostrada := false
var inicio := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	caja.visible = false
	otra.pressed.connect(_otra)
	salir.pressed.connect(_salir)
	inicio = Time.get_ticks_msec() / 1000.0
	await get_tree().process_frame
	oleadas = get_tree().current_scene.get_node_or_null("Oleadas")
	if oleadas == null:
		return
	if oleadas.has_signal("arena_superada"):
		oleadas.arena_superada.connect(mostrar)
	# El director de Richard emite ademas la suya al morir el jefe.
	if oleadas.has_signal("combate_terminado"):
		oleadas.combate_terminado.connect(mostrar)


func mostrar() -> void:
	if mostrada:
		return
	mostrada = true
	resumen.text = _resumen()
	caja.visible = true
	velo.modulate.a = 0.0
	marco.modulate.a = 0.0
	titulo.modulate.a = 0.0

	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(velo, "modulate:a", 1.0, 0.45)
	t.parallel().tween_property(titulo, "modulate:a", 1.0, 0.7).set_delay(0.15)
	t.parallel().tween_property(marco, "modulate:a", 1.0, 0.5).set_delay(0.3)
	await t.finished

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	otra.grab_focus()


func _resumen() -> String:
	var superadas := 0
	var abatidos := 0
	if oleadas != null:
		superadas = oleadas.get("oleada_actual")
		# El director de Richard no lleva "abatidos": lleva "bajas".
		var bajas = oleadas.get("bajas")
		if bajas is Dictionary:
			abatidos = (bajas as Dictionary).size()
		elif oleadas.get("abatidos") != null:
			abatidos = oleadas.get("abatidos")
	var creditos := 0
	var c := get_node_or_null("/root/Creditos")
	if c != null:
		creditos = c.total
	var segundos := int(Time.get_ticks_msec() / 1000.0 - inicio)
	var minutos := int(floor(float(segundos) / 60.0))
	return "OLEADAS SUPERADAS   %d\nINTRUSOS ABATIDOS   %d\nCREDITOS   %d\nTIEMPO   %02d:%02d" % [
		superadas, abatidos, creditos, minutos, segundos % 60]


func _otra() -> void:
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
