extends CharacterBody3D
class_name PaqueteFiltro

## Un paquete de red que avanza por la cinta del filtro y hay que
## dejar pasar o bloquear.
##
## OJO CON EL COLOR: todos los paquetes se ven IGUAL a proposito. Si el
## malicioso fuera rojo no habria decision que tomar, solo un reflejo de
## color, que es justo lo que hace plano al modo de clasificar por tipo.
## Aqui lo unico que distingue a uno de otro es lo que dice su cabecera,
## y para leerla hay que mirar DOS campos, nunca uno.
##
## No hereda de PaqueteDatos: aquel lleva recoger, cargar, soltar y
## caida por gravedad, y aqui nada de eso ocurre. Compartir la clase
## obligaria a arrastrar esa maquinaria sin usarla.

signal escapo(paquete: PaqueteFiltro)

## Lo que hace sospechoso a un paquete. Esta en constantes y no escrito
## dentro de la logica para poder ajustar la dificultad sin tocar codigo.
const PUERTOS_ADMIN := [22, 3389, 445]           ## solo desde dentro
const PUERTOS_NORMALES := [80, 443, 8080, 53]
const CARGAS_PELIGROSAS := ["exe", "scr", "dll", "bat"]
const CARGAS_NORMALES := ["json", "html", "cert", "css", "png", "sql"]

## Los cinco casos se generan a proposito y en proporcion controlada.
## Si se dejara al azar saldrian casi siempre paquetes obvios y el
## jugador aprenderia un atajo ("lo de fuera se bloquea") que acierta
## casi siempre. Los dos ultimos casos existen para romper ese atajo.
enum Caso {
	LIMPIO_INTERNO,     ## dentro, puerto normal, carga normal  -> PASA
	LIMPIO_EXTERNO,     ## FUERA pero legitimo                  -> PASA
	ADMIN_INTERNO,      ## puerto de admin DESDE DENTRO         -> PASA
	CARGA_EJECUTABLE,   ## ejecutable, venga de donde venga     -> BLOQUEA
	ADMIN_EXTERNO,      ## puerto de admin desde fuera          -> BLOQUEA
}

@export var velocidad_cinta := 2.2
@export var limite_x := 5.65

@onready var malla: MeshInstance3D = $Malla
@onready var etiqueta: Label3D = $Etiqueta
@onready var luz: OmniLight3D = $Luz

var malicioso := false
var origen := ""
var puerto := 443
var carga := "json"
var tamano := 12
var caso := Caso.LIMPIO_INTERNO
var resuelto := false
var _material: StandardMaterial3D
var _pulso := 0.0


func _ready() -> void:
	add_to_group("paquetes_filtro")
	_aplicar_estilo()


func componer(nuevo_caso: int, velocidad: float, limite: float) -> void:
	## La llama el gestor nada mas crear el paquete.
	caso = nuevo_caso as Caso
	velocidad_cinta = velocidad
	limite_x = limite
	_sortear_cabecera()
	if is_node_ready():
		_aplicar_estilo()


func _sortear_cabecera() -> void:
	var interno := "10.0.%d.%d" % [randi_range(0, 9), randi_range(2, 250)]
	var externo := "%d.%d.%d.%d" % [randi_range(11, 223), randi_range(0, 255),
		randi_range(0, 255), randi_range(2, 250)]
	tamano = randi_range(2, 980)
	match caso:
		Caso.LIMPIO_INTERNO:
			origen = interno
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_NORMALES.pick_random()
			malicioso = false
		Caso.LIMPIO_EXTERNO:
			origen = externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_NORMALES.pick_random()
			malicioso = false
		Caso.ADMIN_INTERNO:
			origen = interno
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
			malicioso = false
		Caso.CARGA_EJECUTABLE:
			# Mitad desde dentro: que venir de la red local no sea un
			# salvoconducto. Este es el caso que mas se falla.
			origen = interno if randf() < 0.5 else externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_PELIGROSAS.pick_random()
			malicioso = true
		Caso.ADMIN_EXTERNO:
			origen = externo
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
			malicioso = true


func es_interno() -> bool:
	return origen.begins_with("10.")


func texto_cabecera() -> String:
	return "%s:%d\n%s  %d KB" % [origen, puerto, carga.to_upper(), tamano]


func _aplicar_estilo() -> void:
	## Gris para todos. El unico canal de informacion es el texto.
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.17, 0.19, 0.24)
	_material.emission_enabled = true
	_material.emission = Color(0.35, 0.42, 0.55)
	_material.emission_energy_multiplier = 0.7
	_material.roughness = 0.4
	_material.metallic = 0.3
	if malla != null:
		malla.material_override = _material
	if etiqueta != null:
		etiqueta.text = texto_cabecera()
		etiqueta.modulate = Color(0.88, 0.93, 1.0)
	if luz != null:
		luz.light_color = Color(0.5, 0.6, 0.8)


func _physics_process(delta: float) -> void:
	if resuelto:
		return
	_pulso += delta
	if _material != null:
		_material.emission_energy_multiplier = 0.6 + sin(_pulso * 4.0) * 0.12
	move_and_collide(Vector3.RIGHT * velocidad_cinta * delta)
	if global_position.x >= limite_x:
		resuelto = true
		escapo.emit(self)
		_desvanecer(Color(1.0, 0.70, 0.13))


func resolver(correcto: bool, bloqueado: bool) -> void:
	## Lo llama el gestor cuando el operador pulsa. `bloqueado` dice que
	## accion se tomo; `correcto` si esa accion era la buena.
	if resuelto:
		return
	resuelto = true
	var color := Color(0.0, 0.94, 0.82) if correcto else Color(1.0, 0.22, 0.34)
	if bloqueado:
		_incinerar(color)
	else:
		_desvanecer(color)


func _incinerar(color: Color) -> void:
	## Cae a la incineradora: baja y se encoge.
	_tintar(color)
	var t := create_tween().set_parallel()
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(self, "position:y", position.y - 1.6, 0.3)
	t.tween_property(malla, "scale", Vector3.ONE * 0.1, 0.3)
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.14)
	t.tween_property(luz, "light_energy", 0.0, 0.3)
	t.chain().tween_callback(queue_free)


func _desvanecer(color: Color) -> void:
	## Sigue de largo por la cinta y se apaga.
	_tintar(color)
	var t := create_tween().set_parallel()
	t.tween_property(self, "position:x", position.x + 2.2, 0.45)
	t.tween_property(malla, "scale", Vector3.ONE * 0.6, 0.45)
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.3)
	t.tween_property(luz, "light_energy", 0.0, 0.45)
	t.chain().tween_callback(queue_free)


func _tintar(color: Color) -> void:
	if _material != null:
		_material.emission = color
		_material.emission_energy_multiplier = 2.4
		_material.albedo_color = color.darkened(0.6)
	if luz != null:
		luz.light_color = color
