extends CanvasLayer

## Pantalla de fin de intento del modo Filtro.
##
## Reutiliza VistaResultado.tscn, el mismo componente visual que usan los
## otros dos modos, para que los tres terminen igual: mismo titulo, mismo
## panel de balance, mismos botones y las mismas teclas.
##
## Lo INSTANCIA, no modifica pantalla_resultado.gd. Aquel esta escrito
## alrededor de dos modos concretos (busca al jugador en el grupo para
## saber cuando se muere, y al gestor de paquetes o a las oleadas para el
## balance) y este modo no tiene ninguna de las tres cosas: no hay
## personaje, el final lo anuncia el gestor con firewall_caido y las
## cifras son otras. Meterle un tercer caso seria tocar el archivo de otro
## integrante para anadir ramas que solo valen aqui. Si mas adelante el
## equipo quiere unificarlos, el sitio por donde hacerlo es _filas().

const VISTA := preload("res://escenas/VistaResultado.tscn")

## El balance espera a que acabe la animacion de la caida.
@export var caida: CaidaFiltro

var gestor: GestorFiltro
var caja: Control
var mostrada := false
var transicion := false
var tiempo := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	caja = VISTA.instantiate()
	add_child(caja)
	caja.hide()
	caja.reintentar.connect(_reintentar)
	caja.salir.connect(_salir)
	await get_tree().process_frame
	var lista := get_tree().get_nodes_in_group("gestor_filtro")
	if lista.is_empty():
		push_warning("[filtro] no hay gestor: el resultado no se mostrara")
		return
	gestor = lista[0]
	caida.terminada.connect(mostrar)


func _process(paso: float) -> void:
	if gestor != null and not gestor.finalizado and not get_tree().paused:
		tiempo += paso


func mostrar() -> void:
	if mostrada or gestor == null:
		return
	if get_tree().get_first_node_in_group("resultado_partida") != null:
		return
	mostrada = true
	add_to_group("resultado_partida")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for nodo in get_tree().get_nodes_in_group("hud"):
		if nodo is CanvasLayer:
			nodo.hide()
	caja.configurar(false, "Zona 01, filtro perimetral", _filas(),
		"El firewall ha caído por errores y archivos sin revisar. Si dudas con la regla, pulsa T y repasa el tutorial.",
		Creditos.total)
	caja.show()
	caja.modulate.a = 0.0
	var entrada := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrada.tween_property(caja, "modulate:a", 1.0, 0.25)
	caja.enfocar()


func _filas() -> Array:
	## Errores y escapados van separados a proposito: no son el mismo
	## fallo. Uno es juzgar mal y el otro no llegar a juzgar, y el modo
	## los castiga distinto, asi que el balance tiene que distinguirlos.
	return [
		["Archivos bien enviados", "%02d" % gestor.aciertos],
		["Archivos mal enviados", "%02d" % gestor.errores],
		["Archivos sin revisar", "%02d" % gestor.escapados],
		["Precisión", "%d%%" % roundi(gestor.precision() * 100.0)],
		["Nivel alcanzado", "%02d" % gestor.nivel],
		["Tiempo en el puesto", _tiempo(tiempo)],
	]


func _tiempo(segundos: float) -> String:
	var total := maxi(0, int(segundos))
	return "%02d:%02d" % [int(total / 60.0), total % 60]


func _reintentar() -> void:
	if transicion:
		return
	transicion = true
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	# Visible, no capturado: este modo no captura el raton (ver
	# mirada_puesto.gd), solo lee donde esta el cursor.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await Fundido.recargar(self)


func _salir() -> void:
	if transicion:
		return
	transicion = true
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await Fundido.cambiar(self, "res://escenas/MenuInicio.tscn")


func _input(evento: InputEvent) -> void:
	if not mostrada or transicion:
		return
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_UP, KEY_W:
			caja.mover_foco(false)
		KEY_DOWN, KEY_S:
			caja.mover_foco(true)
		KEY_R:
			_reintentar()
		KEY_T:
			TutorialFiltro.repetir = true
			_reintentar()
		KEY_ESCAPE:
			_salir()
		_:
			return
	get_viewport().set_input_as_handled()
