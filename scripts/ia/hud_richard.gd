extends CanvasLayer
## Presentacion del modulo FPS: mejoras, estado de navegacion y jefe por senales.
var mejoras: Node
var director: Node
var instrucciones: Label
var mensaje: Label
var jefe_texto: Label
var jefe_barra: ProgressBar
var mensaje_restante := 0.0
var fase := 1


func _ready() -> void:
	layer = 3
	var contenedor := Control.new()
	contenedor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenedor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenedor)
	instrucciones = _etiqueta(contenedor, Vector2(360, 805), Vector2(880, 60))
	mensaje = _etiqueta(contenedor, Vector2(400, 100), Vector2(800, 60))
	jefe_texto = _etiqueta(contenedor, Vector2(450, 35), Vector2(700, 30))
	jefe_barra = ProgressBar.new()
	jefe_barra.position = Vector2(500, 70)
	jefe_barra.size = Vector2(600, 16)
	jefe_barra.show_percentage = false
	jefe_barra.visible = false
	contenedor.add_child(jefe_barra)
	director = get_parent().get_node("Oleadas")
	director.oleada_empezo.connect(func(numero: int): _mensaje("OLEADA %d / %d" % [numero, director.oleadas]))
	director.jefe_aparecio.connect(_on_jefe)
	director.combate_terminado.connect(func(): _mensaje("MALWARE NEUTRALIZADO - combate completado", 60.0))
	var nav := get_parent().get_node("NavegacionPruebas")
	nav.navegacion_preparada.connect(func(poligonos: int):
		_mensaje("Navegacion preparada" if poligonos > 0 else "Sin NavMesh: navegacion local"))
	await get_tree().process_frame
	var arsenal := get_parent().get_node("Jugador/Cabeza/Camara/Arsenal")
	mejoras = preload("res://scripts/armas/mejoras_arsenal.gd").new()
	mejoras.name = "MejorasArsenal"
	arsenal.add_child(mejoras)
	mejoras.mensaje.connect(_mensaje)
	mejoras.vincular(arsenal)


func _etiqueta(padre: Node, sitio: Vector2, tamano: Vector2) -> Label:
	var etiqueta := Label.new()
	etiqueta.position = sitio
	etiqueta.size = tamano
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 20)
	etiqueta.add_theme_constant_override("outline_size", 5)
	etiqueta.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05))
	padre.add_child(etiqueta)
	return etiqueta


func _process(delta: float) -> void:
	mensaje_restante = maxf(0, mensaje_restante - delta)
	mensaje.visible = mensaje_restante > 0
	if mejoras == null:
		return
	if mejoras.arsenal.armas[mejoras.arsenal.actual].defensa != &"":
		instrucciones.text = "FILTRO ANTIPHISHING · Identifica el destino y bloquea el mensaje fraudulento\nNo requiere mejoras de daño ni sobrecarga"
		return
	var nivel: int = mejoras.niveles[mejoras.arsenal.actual]
	var compra := "MAX" if nivel == 3 else "%d creditos" % mejoras.precio_actual()
	var estado := "25 creditos / 5 s"
	if mejoras.sobrecarga > 0:
		estado = "ACTIVA %.1f s" % mejoras.sobrecarga
	elif mejoras.enfriamiento > 0:
		estado = "enfriando %.1f s" % mejoras.enfriamiento
	instrucciones.text = "U: mejorar arma N%d (%s)  |  F: sobrecarga (%s)\nMejoras validas durante este intento" % [nivel, compra, estado]


func _mensaje(texto: String, segundos := 3.0) -> void:
	mensaje.text = texto
	mensaje_restante = segundos


func _on_jefe(jefe: Node3D) -> void:
	jefe_barra.visible = true
	jefe_barra.max_value = jefe.vida_maxima
	jefe_barra.value = jefe.vida
	jefe_texto.text = "JEFE MALWARE / FASE 1"
	jefe.vida_jefe_cambiada.connect(func(actual: int, maxima: int):
		jefe_barra.max_value = maxima
		jefe_barra.value = actual)
	jefe.fase_cambiada.connect(func(nueva: int):
		fase = nueva
		jefe_texto.text = "JEFE MALWARE / FASE %d" % fase)
	jefe.ataque_anunciado.connect(_mensaje)
	jefe.murio.connect(func(_enemigo: Node3D):
		jefe_barra.visible = false
		jefe_texto.text = "JEFE NEUTRALIZADO")
