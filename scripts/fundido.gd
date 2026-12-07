class_name Fundido
extends CanvasLayer

## Fundido a negro entre escenas.
##
## Cambiar de escena de golpe es lo que mas delata a un prototipo: la
## pantalla salta y pierdes el hilo. Medio segundo de negro basta para
## que se lea como una transicion y no como un corte.
##
## Esto no es un autoload a proposito. Un autoload va en project.godot, y
## ese archivo lo comparte el equipo: si lo toco, los demas tienen que
## cerrar Godot y hacer pull. En vez de eso, la capa se crea sola colgada
## de /root cuando hace falta, sobrevive al cambio de escena porque no
## pertenece a ninguna, y se borra al terminar.
##
## Uso:
##     await Fundido.cambiar(self, "res://escenas/MenuInicio.tscn")
##     await Fundido.recargar(self)

const DURACION := 0.32
const CAPA := 90


static func cambiar(origen: Node, ruta: String) -> void:
	var arbol := origen.get_tree()
	if arbol == null:
		return
	var f := _montar(arbol)
	await f.oscurecer()
	arbol.change_scene_to_file(ruta)
	# Dos cuadros: uno para que se libere la escena vieja y otro para que
	# la nueva termine su _ready. Con uno solo se ve el primer cuadro en
	# bruto, antes de que el nivel coloque nada.
	await arbol.process_frame
	await arbol.process_frame
	await f.aclarar()
	f.queue_free()


static func recargar(origen: Node) -> void:
	var arbol := origen.get_tree()
	if arbol == null:
		return
	var f := _montar(arbol)
	await f.oscurecer()
	arbol.reload_current_scene()
	await arbol.process_frame
	await arbol.process_frame
	await f.aclarar()
	f.queue_free()


static func _montar(arbol: SceneTree) -> Fundido:
	var f := Fundido.new()
	f.layer = CAPA
	# Siempre activo: si no, un fundido lanzado desde la pantalla de
	# muerte o desde la pausa se quedaria congelado con el arbol.
	f.process_mode = Node.PROCESS_MODE_ALWAYS
	var negro := ColorRect.new()
	negro.name = "Negro"
	negro.color = Color(0, 0, 0, 0)
	negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	negro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.add_child(negro)
	arbol.root.add_child(f)
	return f


func oscurecer() -> void:
	var negro: ColorRect = $Negro
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(negro, "color:a", 1.0, DURACION)
	await t.finished


func aclarar() -> void:
	var negro: ColorRect = $Negro
	var t := create_tween().set_trans(Tween.TRANS_CUBIC)
	t.tween_property(negro, "color:a", 0.0, DURACION)
	await t.finished
