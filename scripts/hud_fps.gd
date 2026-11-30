extends CanvasLayer

## HUD retro futurista: tipografia dura, cian y magenta sobre negro,
## marcador de impacto y aviso de critico.

@onready var barra: ColorRect = $Vida/Relleno
@onready var num_vida: Label = $Vida/Numero
@onready var nombre_arma: Label = $Arma
@onready var caja_dash: HBoxContainer = $Dash
@onready var mira: Control = $Mira
@onready var marca: Label = $Mira/Marca
@onready var vel: Label = $Velocidad
@onready var aviso: Label = $Aviso
@onready var sangre: ColorRect = $Sangre

var jugador: Node
var arsenal: Node
var marca_tiempo := 0.0
var rojo := 0.0


func _ready() -> void:
	await get_tree().process_frame
	var l := get_tree().get_nodes_in_group("jugador")
	if l.is_empty():
		return
	jugador = l[0]
	jugador.vida_cambiada.connect(_on_vida)
	jugador.murio.connect(_on_muerte)
	arsenal = jugador.find_child("Arsenal", true, false)
	if arsenal != null:
		arsenal.arma_cambiada.connect(_on_arma)
		arsenal.golpe_confirmado.connect(_on_golpe)
		_on_arma(arsenal.actual, arsenal.armas[arsenal.actual].nombre)
	_marcas_dash()
	_on_vida(jugador.vida, jugador.vida_maxima)


func _process(p: float) -> void:
	if jugador == null:
		return
	_pintar_dash()
	vel.text = "%d" % roundi(jugador.velocidad_plana() * 10.0)
	if marca_tiempo > 0.0:
		marca_tiempo -= p
		if marca_tiempo <= 0.0:
			marca.text = ""
	if rojo > 0.0:
		rojo = maxf(0.0, rojo - p * 2.2)
		sangre.color = Color(0.8, 0.0, 0.1, rojo * 0.35)


func _on_vida(actual: int, maxima: int) -> void:
	var r := float(actual) / float(maxima)
	barra.size.x = 360.0 * r
	barra.color = Color(0.0, 0.95, 0.85) if r > 0.35 else Color(1.0, 0.25, 0.45)
	num_vida.text = "%03d" % actual
	if actual < maxima:
		rojo = maxf(rojo, 1.0 - r)


func _on_arma(_i: int, nombre: String) -> void:
	nombre_arma.text = nombre


func _on_golpe(critico: bool) -> void:
	marca.text = "CRITICO" if critico else "+"
	marca.modulate = Color(1, 0.3, 0.75) if critico else Color(0, 1, 0.9)
	marca_tiempo = 0.45 if critico else 0.18


func _on_muerte() -> void:
	aviso.text = "SISTEMA CAIDO\nR PARA REINICIAR"
	aviso.visible = true


func _input(e: InputEvent) -> void:
	if aviso.visible and e is InputEventKey and e.pressed and e.keycode == KEY_R:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().reload_current_scene()


func _marcas_dash() -> void:
	for i in range(int(jugador.dash_cargas_max)):
		var m := ColorRect.new()
		m.custom_minimum_size = Vector2(52, 8)
		caja_dash.add_child(m)


func _pintar_dash() -> void:
	var c: float = jugador.dash_cargas
	for i in range(caja_dash.get_child_count()):
		var m: ColorRect = caja_dash.get_child(i)
		if c >= float(i + 1):
			m.color = Color(1.0, 0.25, 0.75)
		elif c > float(i):
			m.color = Color(0.45, 0.1, 0.35)
		else:
			m.color = Color(0.12, 0.1, 0.14)
