extends CanvasLayer

## HUD del modo Filtro: recoge datos del gestor y se los pasa al lienzo.
## Todo lo visual esta en hud_filtro_lienzo.gd.

const EN_COLA := 5

@onready var lienzo: Control = $Lienzo

var gestor: GestorFiltro
var aviso_restante := 0.0
var muerto := false


func _ready() -> void:
	# Mismo grupo que los demas HUD: la pausa oculta por aqui todo lo
	# que pinta encima del juego.
	add_to_group("hud")
	await get_tree().process_frame
	var lista := get_tree().get_nodes_in_group("gestor_filtro")
	if lista.is_empty():
		return
	gestor = lista[0]
	gestor.integridad_cambiada.connect(_on_integridad)
	gestor.nivel_cambiado.connect(_on_nivel)
	gestor.veredicto_resuelto.connect(_on_veredicto)
	gestor.paquete_escapado.connect(_on_escapado)
	gestor.bloqueo_iniciado.connect(_on_bloqueo)
	gestor.firewall_caido.connect(_on_caido)
	Creditos.cambiaron.connect(_on_creditos)
	_on_creditos(Creditos.total, 0)
	_on_integridad(gestor.integridad, gestor.integridad_maxima)
	_on_nivel(gestor.nivel, gestor.velocidad_actual)


func _process(paso: float) -> void:
	if aviso_restante > 0.0:
		aviso_restante -= paso
		if aviso_restante <= 0.0:
			lienzo.aviso = ""
	if gestor == null or not is_instance_valid(gestor):
		return
	lienzo.precision = gestor.precision()
	lienzo.cola = _leer_cola()
	lienzo.actual = _leer_actual()


func _leer_cola() -> Array[Dictionary]:
	var salida: Array[Dictionary] = []
	var en_puesto := gestor.en_puesto()
	var lista := gestor.cola_visible()
	for i in range(mini(lista.size(), EN_COLA)):
		var p: PaqueteFiltro = lista[i]
		salida.append({
			"corta": "%s:%d" % [p.origen, p.puerto],
			"avance": clampf(inverse_lerp(gestor.inicio_cinta.z, gestor.limite_z,
				p.global_position.z), 0.0, 1.0),
			"en_puesto": p == en_puesto,
		})
	return salida


func _leer_actual() -> Dictionary:
	var p := gestor.en_puesto()
	if p == null:
		return {}
	return {
		"origen": p.origen, "puerto": p.puerto,
		"carga": p.carga, "tamano": p.tamano,
	}


# ------------------------------------------------------------------ avisos
func _on_creditos(total: int, _delta: int) -> void:
	lienzo.creditos = total


func _on_integridad(actual: int, maxima: int) -> void:
	lienzo.poner_integridad(actual, maxima)


func _on_nivel(n: int, v: float) -> void:
	lienzo.nivel = n
	lienzo.velocidad = v
	_mensaje("NIVEL %d" % n, Estilo.CIAN, 1.6)


func _on_veredicto(correcto: bool, destino: int, p: PaqueteFiltro) -> void:
	if correcto:
		var color: Color = PaqueteFiltro.COLOR_DESTINO[destino]
		_mensaje(PaqueteFiltro.NOMBRE_DESTINO[destino], color, 0.7)
	else:
		# Decir cual ERA la salida buena, no solo que se fallo: con cuatro
		# destinos, "has fallado" no ensena nada; el nombre del destino
		# correcto es lo unico que deja aprender la regla.
		var bueno: String = PaqueteFiltro.NOMBRE_DESTINO[p.destino_correcto()]
		_mensaje("ERA %s" % bueno, Estilo.ROJO, 1.3)


func _on_escapado(_p: PaqueteFiltro) -> void:
	_mensaje("SIN REVISAR", Estilo.AMBAR, 0.9)


func _on_bloqueo(segundos: float) -> void:
	lienzo.bloquear(segundos)


func _on_caido() -> void:
	muerto = true
	lienzo.caido = true
	set_process_input(true)


func _mensaje(texto: String, color: Color, segundos: float) -> void:
	lienzo.aviso = texto
	lienzo.color_aviso = color
	aviso_restante = segundos


func _input(evento: InputEvent) -> void:
	if not muerto:
		return
	if evento is InputEventKey and evento.pressed and evento.keycode == KEY_R:
		get_tree().reload_current_scene()
