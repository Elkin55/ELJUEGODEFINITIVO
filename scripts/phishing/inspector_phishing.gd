extends Node
## El tiempo se administra aquí y se restaura al soltar, pausar, morir o salir.
## Los mensajes usan tiempo real para poder leerlos sin alterar su duración.
const FACTOR := 0.20
var encuentro: Node3D
var jugador: Node3D
var camara: Camera3D
var ralentizado := false
var escala_anterior := 1.0
var tiene_foco := true
var desactivado := false
var apuntada: Area3D
var capa: CanvasLayer
var encabezado: Label
var barra: ProgressBar
var estado: Label
var panel: PanelContainer
var asunto: Label
var direccion: Label
var remitente: Label
var resultado: Label
var controles: Label
var objetivo: Label
var vence_resultado := 0
var termina := 0
var ficha_visual: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	encuentro = get_parent()
	jugador = get_tree().get_first_node_in_group("jugador") as Node3D
	if jugador != null:
		camara = jugador.get_node_or_null("Cabeza/Camara") as Camera3D
	_crear_hud()
	encuentro.vida_cambiada.connect(_vida)
	encuentro.retroalimentacion.connect(_resultado)
	encuentro.murio.connect(_victoria)


func _process(_delta: float) -> void:
	var vivo: bool = is_instance_valid(jugador) and jugador.get("vida") > 0
	var disponible: bool = vivo and not desactivado and not get_tree().paused and tiene_foco and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	capa.visible = vivo and not get_tree().paused and not desactivado
	var quiere: bool = disponible and not encuentro.muerto and not encuentro.mezclando and Input.is_action_pressed("atacar_fuerte")
	actualizar_foco(quiere)
	panel.set("acento", Estilo.AMBAR if ralentizado else Estilo.CIAN)
	estado.add_theme_color_override("font_color", Estilo.AMBAR if ralentizado else Estilo.APAGADO)
	if encuentro.muerto:
		estado.text = "AMENAZA NEUTRALIZADA · El combate continúa"
	elif encuentro.mezclando:
		estado.text = "REORGANIZANDO COPIAS · Los mensajes también cambiarán"
	elif ralentizado:
		estado.text = "ANÁLISIS ×0.20 · Compara el destino con empresa.example"
	else:
		estado.text = "Mantén CLIC DERECHO: cámara lenta y lectura de enlaces"
	if vence_resultado > 0 and Time.get_ticks_msec() >= vence_resultado:
		resultado.text = ""
		ficha_visual.set("acento", Estilo.CIAN)
	if termina > 0 and Time.get_ticks_msec() >= termina:
		encuentro.queue_free()


func actualizar_foco(quiere: bool) -> void:
	if quiere and not ralentizado:
		escala_anterior = Engine.time_scale
		Engine.time_scale = escala_anterior * FACTOR
		ralentizado = true
	elif not quiere:
		_restaurar_tiempo()
	var copia := buscar_objetivo() if quiere else null
	if is_instance_valid(apuntada):
		apuntada.resaltar(false)
	apuntada = copia
	panel.visible = is_instance_valid(apuntada)
	if panel.visible:
		apuntada.resaltar(true)
		var ficha: Dictionary = apuntada.ficha
		asunto.text = "MENSAJE %02d\n%s" % [apuntada.indice + 1, ficha.asunto]
		remitente.text = "Nombre mostrado: %s" % ficha.remitente
		direccion.text = ficha.url


func buscar_objetivo() -> Area3D:
	if not is_instance_valid(camara) or not is_instance_valid(jugador):
		return null
	var origen := camara.global_position
	var consulta := PhysicsRayQueryParameters3D.create(origen, origen - camara.global_basis.z * 120, 3)
	consulta.collide_with_areas = true
	consulta.exclude = [jugador.get_rid()]
	# Incluye mundo: jamás permite inspeccionar un objetivo detrás de una pared.
	var golpe := camara.get_world_3d().direct_space_state.intersect_ray(consulta)
	if not golpe.is_empty() and golpe.collider.is_in_group("copia_phishing") and golpe.collider.encuentro == encuentro:
		return golpe.collider as Area3D
	return null


func _vida(actual: int, maxima: int) -> void:
	barra.max_value = maxima
	barra.value = actual
	encabezado.text = "EL SUPLANTADOR  /  PHISHING      %d / %d" % [actual, maxima]
	# Un acierto termina la inspección; la mezcla sucede a velocidad normal.
	if encuentro.mezclando:
		actualizar_foco(false)


func _resultado(texto: String, acierto: bool) -> void:
	resultado.text = texto
	resultado.add_theme_color_override("font_color", Estilo.CIAN if acierto else Estilo.MAGENTA)
	ficha_visual.set("acento", Estilo.CIAN if acierto else Estilo.MAGENTA)
	vence_resultado = Time.get_ticks_msec() + 9000


func _victoria(_jefe: Node3D) -> void:
	actualizar_foco(false)
	controles.text = "CONEXIÓN PROTEGIDA · +100 CRÉDITOS"
	objetivo.text = "Vuelves al combate con tu arma anterior. Comprueba siempre el destino de los enlaces."
	# El filtro no inflige daño convencional. Devuelve el arma de combate.
	if is_instance_valid(jugador):
		var arsenal := jugador.get_node_or_null("Cabeza/Camara/Arsenal")
		if arsenal != null and arsenal.actual == 5:
			arsenal._seleccionar(arsenal.arma_previa_filtro)
	termina = Time.get_ticks_msec() + 9000


func cancelar() -> void:
	desactivado = true
	actualizar_foco(false)
	if is_instance_valid(capa):
		capa.hide()


func _restaurar_tiempo() -> void:
	if ralentizado:
		Engine.time_scale = escala_anterior
		ralentizado = false


func _exit_tree() -> void:
	_restaurar_tiempo()


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		tiene_foco = false
		_restaurar_tiempo()
	elif que == NOTIFICATION_APPLICATION_FOCUS_IN:
		tiene_foco = true


func _crear_hud() -> void:
	capa = CanvasLayer.new()
	capa.layer = 4
	add_child(capa)
	var raiz := Control.new()
	raiz.name = "InterfazPhishing"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(raiz)
	var superior := _caja(raiz)
	superior.name = "EstadoEncuentro"
	superior.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	superior.offset_left = 54
	superior.offset_right = 850
	superior.offset_top = 126
	var fila := _contenido(superior)
	_texto(fila, "PUESTO DE CONTROL  //  AMENAZA DE SUPLANTACION", 12, Estilo.CIAN)
	encabezado = _texto(fila, "EL SUPLANTADOR / PHISHING", 20)
	encabezado.name = "Integridad"
	barra = ProgressBar.new()
	barra.custom_minimum_size.y = 5
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_theme_stylebox_override("background", _estilo(Estilo.TENUE))
	barra.add_theme_stylebox_override("fill", _estilo(Estilo.AMBAR))
	fila.add_child(barra)
	estado = _texto(fila, "Mantén CLIC DERECHO para inspeccionar", 14, Estilo.APAGADO)
	panel = _caja(raiz)
	panel.name = "AnalisisMensaje"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -636
	panel.offset_right = -54
	panel.offset_top = 174
	var contenido := _contenido(panel)
	var titulo := _texto(contenido, "ANÁLISIS DE MENSAJE", 21)
	titulo.add_theme_font_override("font", Estilo.fuerte())
	_regla(contenido, Estilo.CIAN)
	asunto = _texto(contenido, "", 17, Estilo.CIAN)
	asunto.name = "Asunto"
	remitente = _texto(contenido, "", 14, Estilo.APAGADO)
	_texto(contenido, "DESTINO REAL DEL ENLACE", 12, Estilo.AMBAR)
	direccion = _texto(contenido, "", 20)
	direccion.name = "DestinoReal"
	direccion.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_regla(contenido, Estilo.TENUE)
	_texto(contenido, "Dominio autorizado: empresa.example\nTambién sus subdominios, por ejemplo acceso.empresa.example.", 13, Estilo.APAGADO)
	_texto(contenido, "HTTPS cifra la conexión; no demuestra que el sitio sea legítimo. Revisa el destino completo.", 12, Estilo.APAGADO)
	panel.hide()
	ficha_visual = _caja(raiz)
	ficha_visual.name = "Respuesta"
	ficha_visual.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ficha_visual.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ficha_visual.offset_left = 54
	ficha_visual.offset_right = 904
	ficha_visual.offset_top = -246
	ficha_visual.offset_bottom = -116
	var instrucciones := _contenido(ficha_visual)
	controles = _texto(instrucciones, "6  FILTRO ANTIPHISHING     ·     CLIC IZQUIERDO  Bloquear impostor", 15)
	objetivo = _texto(instrucciones, "Hay 1 enlace malicioso y 3 legítimos. Solo bloquea el malicioso.", 14, Estilo.APAGADO)
	resultado = _texto(instrucciones, "", 15)


func _caja(padre: Control) -> PanelContainer:
	var caja := PanelContainer.new()
	caja.set_script(preload("res://scripts/phishing/panel_analisis.gd"))
	padre.add_child(caja)
	return caja


func _contenido(caja: PanelContainer) -> VBoxContainer:
	var margen := MarginContainer.new()
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 26)
	for lado in ["top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 20)
	margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(margen)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_child(columna)
	return columna


func _texto(padre: Node, texto: String, tamano: int, color := Estilo.HUESO) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_override("font", Estilo.media())
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(etiqueta)
	return etiqueta


func _regla(padre: Control, color: Color) -> void:
	var regla := ColorRect.new()
	regla.color = color
	regla.custom_minimum_size.y = 1
	regla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(regla)


func _estilo(color: Color) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = color
	return estilo
