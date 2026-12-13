extends CanvasLayer
## Presentacion del modulo FPS: mejoras, estado de navegacion y jefe por senales.
##
## Adaptado al reparto de pantalla del HUD principal. Antes las tres
## etiquetas iban a coordenadas fijas pensadas para la escena de pruebas
## y en la arena oficial se montaban encima de la vida: la linea de
## mejoras caia justo sobre el numero de integridad.
##
## Ahora respeta los sitios pactados en hud_lienzo.gd: arriba centro los
## avisos y el jefe, arriba derecha las mejoras. Abajo no se toca, que
## es del HUD principal. Y usa Estilo para que la tipografia y los
## colores sean los mismos que en el resto del juego.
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
	# Mismo grupo que el HUD principal: el menu de pausa oculta por ahi
	# todo lo que pinta encima del juego, y si no estas en el grupo tus
	# etiquetas se quedan flotando sobre la pantalla de pausa.
	add_to_group("hud")
	var contenedor := Control.new()
	contenedor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenedor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenedor)
	# Arriba derecha: referencia de mejoras. Es informacion que consultas,
	# no estado que vigilas, asi que va pequena y alineada a la derecha.
	# Ancha de verdad: con el espaciado de la tipografia del juego la
	# linea no cabia en 656 y se partia dejando un ") " suelto encima
	# del segundo renglon.
	instrucciones = _etiqueta(contenedor, Vector2(760, 44), Vector2(796, 62), 13,
		HORIZONTAL_ALIGNMENT_RIGHT, Estilo.APAGADO)
	instrucciones.autowrap_mode = TextServer.AUTOWRAP_WORD
	# Arriba centro: avisos de oleada y del jefe.
	mensaje = _etiqueta(contenedor, Vector2(400, 128), Vector2(800, 40), 24,
		HORIZONTAL_ALIGNMENT_CENTER, Estilo.HUESO)
	jefe_texto = _etiqueta(contenedor, Vector2(450, 74), Vector2(700, 26), 16,
		HORIZONTAL_ALIGNMENT_CENTER, Estilo.MAGENTA)
	jefe_barra = ProgressBar.new()
	jefe_barra.position = Vector2(500, 100)
	jefe_barra.size = Vector2(600, 10)
	jefe_barra.show_percentage = false
	jefe_barra.visible = false
	jefe_barra.add_theme_stylebox_override("background", _caja(Color(0.07, 0.03, 0.06, 0.9)))
	jefe_barra.add_theme_stylebox_override("fill", _caja(Estilo.MAGENTA))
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


func _etiqueta(padre: Node, sitio: Vector2, tamano: Vector2, tam: int,
		alineado: HorizontalAlignment, color: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.position = sitio
	etiqueta.size = tamano
	etiqueta.horizontal_alignment = alineado
	# Misma tipografia deformada que el resto de la interfaz, para que
	# estos avisos no canten como de otro juego.
	etiqueta.add_theme_font_override("font", Estilo.media())
	etiqueta.add_theme_font_size_override("font_size", tam)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_constant_override("outline_size", 6)
	etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	padre.add_child(etiqueta)
	return etiqueta


func _caja(color: Color) -> StyleBoxFlat:
	var caja := StyleBoxFlat.new()
	caja.bg_color = color
	return caja


func _process(delta: float) -> void:
	mensaje_restante = maxf(0, mensaje_restante - delta)
	mensaje.visible = mensaje_restante > 0
	if mejoras == null:
		return
	if mejoras.arsenal.armas[mejoras.arsenal.actual].defensa != &"":
		# En versalitas como el resto del HUD: en minusculas cantaba que
		# venia de otro sitio.
		instrucciones.text = "FILTRO ANTIPHISHING\nIDENTIFICA EL DESTINO Y BLOQUEA EL MENSAJE FRAUDULENTO"
		return
	var nivel: int = mejoras.niveles[mejoras.arsenal.actual]
	var compra := "MAX" if nivel == 3 else "%d CREDITOS" % mejoras.precio_actual()
	var estado := "25 CREDITOS / 5 S"
	if mejoras.sobrecarga > 0:
		estado = "ACTIVA %.1f S" % mejoras.sobrecarga
	elif mejoras.enfriamiento > 0:
		estado = "ENFRIANDO %.1f S" % mejoras.enfriamiento
	instrucciones.text = "U  MEJORAR ARMA N%d  %s        F  SOBRECARGA  %s\nSOLO DURANTE ESTE INTENTO" % [nivel, compra, estado]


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
