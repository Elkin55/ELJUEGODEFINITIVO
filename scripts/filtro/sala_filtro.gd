extends Node3D

## Lo que se mueve en el escenario del Filtro: la cinta corre, el horno
## respira y la boca elegida se enciende cuando le llega un paquete.

const LUCES := ["LuzCuarentena", "LuzRed", "LuzCifrado", "LuzHorno"]
const VELOCIDAD_MENU := 1.6
const PASO_LISTONES := 0.5   ## separacion entre listones en el modelo

@export var energia_base := 0.9
@export var energia_pico := 6.0

var gestor: GestorFiltro
var luces: Array[OmniLight3D] = []
var listones: Node3D
var _origen := Vector3.ZERO
var _avance := 0.0
var _reloj := 0.0
var _guia := -1


func _ready() -> void:
	for nombre: String in LUCES:
		luces.append(get_node(nombre) as OmniLight3D)
	for i in range(luces.size()):
		luces[i].light_color = PaqueteFiltro.COLOR_DESTINO[i]
		luces[i].light_energy = energia_base
	listones = find_child("Cinta_Listones", true, false)
	_origen = listones.position
	gestor = get_tree().get_first_node_in_group("gestor_filtro") as GestorFiltro
	if gestor == null:
		return     # en el menu la sala va suelta, solo de fondo
	gestor.veredicto_resuelto.connect(_on_veredicto)
	gestor.guia_cambiada.connect(func(destino: int) -> void: _guia = destino)


func _process(delta: float) -> void:
	_reloj += delta
	if gestor == null or not gestor.finalizado:
		var velocidad := gestor.velocidad_actual if gestor != null else VELOCIDAD_MENU
		_avance = fmod(_avance + velocidad * delta, PASO_LISTONES)
		listones.position = _origen + Vector3.BACK * _avance
	for i in range(luces.size()):
		var meta := energia_base
		if i == _guia:
			meta = 2.6 + sin(_reloj * 7.0) * 1.6
		elif i == PaqueteFiltro.Destino.INCINERADOR:
			meta += sin(_reloj * 9.0) * 0.15 + sin(_reloj * 5.3) * 0.2
		luces[i].light_energy = lerpf(luces[i].light_energy, meta, clampf(delta * 5.0, 0.0, 1.0))


func _on_veredicto(_correcto: bool, destino: int, _p: PaqueteFiltro) -> void:
	encender(destino)


func encender(destino: int) -> void:
	# El paquete tarda en llegar a la boca: la luz lo espera.
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_callback(func() -> void: luces[destino].light_energy = energia_pico)
