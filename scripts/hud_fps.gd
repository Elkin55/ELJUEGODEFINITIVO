extends CanvasLayer

## HUD de la zona de combate.
##
## La parte visual la pinta hud_lienzo.gd, con el mismo lenguaje que el
## menu. Aqui queda solo la fontaneria: escuchar al jugador y al arsenal
## y pasarle los numeros al lienzo.
##
## Lo que sigue siendo nodo y no dibujo: la mira y el marcador de
## impacto, porque se escalan con un tween al disparar, y el velo rojo
## de dano, que es un ColorRect a pantalla completa.

@onready var lienzo: Control = $Lienzo
@onready var mira: Control = $Mira
@onready var marca: Label = $Mira/Marca
@onready var hitmarker: Control = $Mira/Hitmarker
@onready var sangre: ColorRect = $Sangre
@onready var panel: Control = $Arsenal/Silueta

var jugador: Node
var arsenal: Node
var marca_tiempo := 0.0
var rojo := 0.0


func _ready() -> void:
	# El menu de pausa oculta por este grupo todo lo que dibuje encima
	# del juego: si no, el HUD se transparenta bajo el velo y choca con
	# los textos de la pausa.
	add_to_group("hud")
	Creditos.cambiaron.connect(_on_creditos)
	_on_creditos(Creditos.total, 0)
	await get_tree().process_frame
	var l := get_tree().get_nodes_in_group("jugador")
	if l.is_empty():
		return
	jugador = l[0]
	jugador.vida_cambiada.connect(_on_vida)
	jugador.murio.connect(_on_muerte)
	jugador.salto_doble.connect(_on_salto_doble)
	lienzo.preparar_dash(int(jugador.dash_cargas_max))
	arsenal = jugador.find_child("Arsenal", true, false)
	if arsenal != null:
		arsenal.arma_cambiada.connect(_on_arma)
		arsenal.golpe_confirmado.connect(_on_golpe)
		arsenal.enemigo_abatido.connect(_on_abatido)
		_on_arma(arsenal.actual, arsenal.armas[arsenal.actual].nombre)
	_on_vida(jugador.vida, jugador.vida_maxima)


func _process(p: float) -> void:
	if jugador == null:
		return
	lienzo.poner_dash(jugador.dash_cargas)
	lienzo.poner_velocidad(roundi(jugador.velocidad_plana() * 10.0))
	if marca_tiempo > 0.0:
		marca_tiempo -= p
		if marca_tiempo <= 0.0:
			marca.text = ""
	if rojo > 0.0:
		rojo = maxf(0.0, rojo - p * 2.2)
		sangre.color = Color(0.8, 0.0, 0.1, rojo * 0.35)


func _on_vida(actual: int, maxima: int) -> void:
	lienzo.poner_vida(actual, maxima)
	if actual < maxima:
		rojo = maxf(rojo, 1.0 - float(actual) / float(maxima))


func _on_arma(i: int, nombre: String) -> void:
	var total: int = arsenal.armas.size() if arsenal != null else 5
	lienzo.poner_arma(i, nombre, total)
	if panel != null:
		panel.poner_arma(i)


func _on_golpe(critico: bool) -> void:
	## El marcador de impacto es lo que te dice "le diste" sin mirar la
	## vida del enemigo, y es lo que hace que disparar se sienta solido.
	if hitmarker != null:
		hitmarker.golpe(critico)
	if critico:
		marca.text = "CRITICO"
		marca.modulate = Color(1, 0.3, 0.75)
		marca_tiempo = 0.4
	var t := create_tween()
	t.tween_property(mira, "scale", Vector2(1.35, 1.35) if critico else Vector2(1.18, 1.18), 0.04)
	t.tween_property(mira, "scale", Vector2.ONE, 0.12)


func _on_abatido() -> void:
	if hitmarker != null:
		hitmarker.mato()
	marca.text = "ABATIDO"
	marca.modulate = Color(1, 0.5, 0.12)
	marca_tiempo = 0.5
	var t := create_tween()
	t.tween_property(mira, "scale", Vector2(1.9, 1.9), 0.05)
	t.tween_property(mira, "scale", Vector2.ONE, 0.18)


func _on_salto_doble() -> void:
	marca.text = ""
	var t := create_tween()
	t.tween_property(mira, "scale", Vector2(1.7, 1.7), 0.06)
	t.tween_property(mira, "scale", Vector2.ONE, 0.16)


func _on_muerte() -> void:
	# El aviso de muerte lo lleva PantallaMuerte.tscn; aqui solo se baja
	# el HUD para que no estorbe encima.
	var t := create_tween()
	t.tween_property(self, "offset", Vector2(0, 90), 0.5).set_trans(Tween.TRANS_CUBIC)


func _on_creditos(total: int, _delta: int) -> void:
	lienzo.poner_creditos(total)