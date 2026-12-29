extends CharacterBody3D
class_name PaqueteFiltro

## Un paquete de red que baja por la cinta hacia la cabina de control y al
## que el operador tiene que mandar a una de las cuatro salidas.
##
## OJO CON EL COLOR: todos los paquetes se ven IGUAL a proposito. Si el
## malicioso fuera rojo no habria decision que tomar, solo un reflejo de
## color. Aqui lo unico que distingue a uno de otro es lo que dice su
## cabecera, y para leerla hay que mirar DOS campos, nunca uno.
##
## No hereda de PaqueteDatos: aquel lleva recoger, cargar, soltar y caida
## por gravedad, y aqui nada de eso ocurre. Compartir la clase obligaria a
## arrastrar esa maquinaria sin usarla.

signal escapo(paquete: PaqueteFiltro)

## Las cuatro salidas, en el mismo orden que las flechas del teclado.
enum Destino {
	CUARENTENA,    ## flecha izquierda, rampa ambar
	RED,           ## flecha arriba, tubo cian hacia la red interna
	CIFRADO,       ## flecha derecha, rampa magenta
	INCINERADOR,   ## flecha abajo, trampilla roja
}

## Lo que decide a donde va un paquete. Esta en constantes y no escrito
## dentro de la logica para poder ajustar la dificultad sin tocar codigo.
const PUERTOS_ADMIN := [22, 3389, 445]
const PUERTOS_NORMALES := [80, 443, 8080, 53]
const CARGAS_PELIGROSAS := ["exe", "scr", "dll", "bat"]
const CARGAS_CIFRADAS := ["cert", "key", "pem"]
const CARGAS_NORMALES := ["json", "html", "css", "png", "sql", "txt"]

## Los casos se generan en proporcion controlada. Al azar saldrian casi
## siempre paquetes obvios y el jugador aprenderia un atajo ("lo de fuera
## se quema") que acierta casi siempre. Los casos trampa lo rompen.
enum Caso {
	LIMPIO_INTERNO,      ## dentro, puerto normal, carga normal   -> RED
	LIMPIO_EXTERNO,      ## FUERA pero legitimo                   -> RED
	ADMIN_INTERNO,       ## puerto de admin DESDE DENTRO          -> RED
	CERT_INTERNO,        ## material criptografico                -> CIFRADO
	CERT_EXTERNO,        ## certificado de fuera, legitimo        -> CIFRADO
	ADMIN_EXTERNO,       ## puerto de admin desde fuera           -> CUARENTENA
	CARGA_EJECUTABLE,    ## ejecutable, venga de donde venga      -> INCINERADOR
	EJECUTABLE_ADMIN,    ## ejecutable Y admin externo            -> INCINERADOR
}

## Colores de cada salida, para tintar el paquete al resolverlo.
const COLOR_DESTINO := [
	Color(1.00, 0.70, 0.13),   ## CUARENTENA
	Color(0.00, 0.94, 0.82),   ## RED
	Color(1.00, 0.18, 0.53),   ## CIFRADO
	Color(1.00, 0.22, 0.34),   ## INCINERADOR
]

const NOMBRE_DESTINO := ["CUARENTENA", "RED INTERNA", "CIFRADO", "INCINERADOR"]

## Tramo de la cinta en el que la etiqueta 3D pasa de invisible a legible.
const Z_ETIQUETA_LEJOS := -6.4
const Z_ETIQUETA_CERCA := -4.8

@export var velocidad_cinta := 2.2
@export var limite_z := -1.30

@onready var malla: MeshInstance3D = $Malla
@onready var etiqueta: Label3D = $Etiqueta
@onready var luz: OmniLight3D = $Luz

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
	limite_z = limite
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
		Caso.LIMPIO_EXTERNO:
			origen = externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.ADMIN_INTERNO:
			origen = interno
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.CERT_INTERNO:
			origen = interno
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_CIFRADAS.pick_random()
		Caso.CERT_EXTERNO:
			origen = externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_CIFRADAS.pick_random()
		Caso.ADMIN_EXTERNO:
			origen = externo
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_NORMALES.pick_random()
		Caso.CARGA_EJECUTABLE:
			# Mitad desde dentro: que venir de la red local no sea un
			# salvoconducto. Este es el caso que mas se falla.
			origen = interno if randf() < 0.5 else externo
			puerto = PUERTOS_NORMALES.pick_random()
			carga = CARGAS_PELIGROSAS.pick_random()
		Caso.EJECUTABLE_ADMIN:
			# Trampa doble: cumple la regla del ejecutable Y la del puerto
			# de admin externo. Manda la del ejecutable, que va primero.
			origen = externo
			puerto = PUERTOS_ADMIN.pick_random()
			carga = CARGAS_PELIGROSAS.pick_random()


func destino_correcto() -> int:
	## LA REGLA. Se lee solo de la cabecera, nunca del caso que lo genero,
	## para que no puedan contradecirse. El orden importa: un ejecutable en
	## un puerto de admin se quema, no se pone en cuarentena.
	if carga in CARGAS_PELIGROSAS:
		return Destino.INCINERADOR
	if puerto in PUERTOS_ADMIN and not es_interno():
		return Destino.CUARENTENA
	if carga in CARGAS_CIFRADAS:
		return Destino.CIFRADO
	return Destino.RED


func es_amenaza() -> bool:
	return destino_correcto() == Destino.INCINERADOR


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
	# La etiqueta aparece al acercarse. Con todas encendidas a la vez, la
	# perspectiva las amontona al fondo y tapan la del que toca leer.
	if etiqueta != null:
		var cerca := smoothstep(Z_ETIQUETA_LEJOS, Z_ETIQUETA_CERCA, global_position.z)
		etiqueta.modulate.a = cerca
		etiqueta.outline_modulate.a = cerca
	# La cinta corre hacia la cabina, es decir en +Z.
	move_and_collide(Vector3.BACK * velocidad_cinta * delta)
	if global_position.z >= limite_z:
		resuelto = true
		escapo.emit(self)
		_colar(Color(1.0, 0.70, 0.13))


func resolver(destino: int, correcto: bool) -> void:
	## Lo llama el gestor cuando el operador pulsa una flecha. El paquete
	## viaja SIEMPRE a la salida elegida (es donde lo mando el jugador) y
	## el color dice si esa eleccion era la buena.
	if resuelto:
		return
	resuelto = true
	var color: Color = COLOR_DESTINO[destino] if correcto else Color(1.0, 0.22, 0.34)
	_tintar(color)
	match destino:
		Destino.INCINERADOR:
			_salir(Vector3(0.0, -1.8, 0.0), 0.32, 0.1)
		Destino.RED:
			_salir(Vector3(0.0, 2.2, 0.0), 0.40, 0.3)
		Destino.CUARENTENA:
			_salir(Vector3(-2.6, -0.1, 0.0), 0.40, 0.5)
		Destino.CIFRADO:
			_salir(Vector3(2.6, -0.1, 0.0), 0.40, 0.5)


func _salir(desplazamiento: Vector3, duracion: float, escala_final: float) -> void:
	## Lleva el paquete hasta la boca de su salida y lo apaga alli.
	var t := create_tween().set_parallel()
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(self, "position", position + desplazamiento, duracion)
	t.tween_property(malla, "scale", Vector3.ONE * escala_final, duracion)
	t.tween_property(etiqueta, "modulate:a", 0.0, duracion * 0.5)
	t.tween_property(etiqueta, "outline_modulate:a", 0.0, duracion * 0.5)
	t.tween_property(luz, "light_energy", 0.0, duracion)
	t.chain().tween_callback(queue_free)


func _colar(color: Color) -> void:
	## Se le escapo al operador: sigue de largo y entra en la cabina.
	_tintar(color)
	var t := create_tween().set_parallel()
	t.tween_property(self, "position:z", position.z + 2.4, 0.45)
	t.tween_property(malla, "scale", Vector3.ONE * 0.6, 0.45)
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.3)
	t.tween_property(etiqueta, "outline_modulate:a", 0.0, 0.3)
	t.tween_property(luz, "light_energy", 0.0, 0.45)
	t.chain().tween_callback(queue_free)


func _tintar(color: Color) -> void:
	if _material != null:
		_material.emission = color
		_material.emission_energy_multiplier = 2.4
		_material.albedo_color = color.darkened(0.6)
	if luz != null:
		luz.light_color = color
