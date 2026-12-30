extends Node3D
class_name SalaFiltro

## Lo que se mueve en el escenario del Filtro: la cinta corre, el horno
## respira y la boca elegida se enciende cuando le llega un paquete.

const LUCES := ["LuzCuarentena", "LuzRed", "LuzCifrado", "LuzHorno"]
const BLANCAS := ["LuzMesa", "LuzNaveA", "LuzNaveB", "LuzCabina"]
const ROJO_ALARMA := Color(1.0, 0.13, 0.1)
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
var _alarma := false
var _apagada := false
var _blancas: Array[OmniLight3D] = []
var _energias: Array[float] = []
var _lamparas: Array[StandardMaterial3D] = []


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
	if _alarma:
		_latir(delta)
		return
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


func alarma() -> void:
	## El firewall ha caido: la luz blanca pasa a roja y late despacio.
	_alarma = true
	_reloj = 0.0
	for nombre: String in BLANCAS:
		var luz := get_node(nombre) as OmniLight3D
		_blancas.append(luz)
		_energias.append(luz.light_energy)
	for pieza: String in ["Nave", "Cinta"]:
		var malla := find_child(pieza, true, false) as MeshInstance3D
		for i in range(malla.mesh.get_surface_count()):
			var original := malla.mesh.surface_get_material(i)
			if original.resource_name == "Lampara":
				var mat := original.duplicate() as StandardMaterial3D
				mat.albedo_color = ROJO_ALARMA
				mat.emission = ROJO_ALARMA
				malla.set_surface_override_material(i, mat)
				_lamparas.append(mat)


func _latir(delta: float) -> void:
	if _apagada:
		return
	var late := 0.55 + 0.45 * cos(_reloj * TAU * 1.1)
	var paso := clampf(delta * 7.0, 0.0, 1.0)
	for i in range(_blancas.size()):
		_blancas[i].light_color = _blancas[i].light_color.lerp(ROJO_ALARMA, paso)
		_blancas[i].light_energy = lerpf(_blancas[i].light_energy, _energias[i] * late, paso)
	for luz in luces:
		luz.light_energy = lerpf(luz.light_energy, 0.0, paso)
	for mat in _lamparas:
		mat.emission_energy_multiplier = 0.3 + 1.6 * late


func apagar() -> void:
	## Se va la corriente: solo quedan los fuegos y una luz de emergencia.
	_apagada = true
	for luz in _blancas + luces:
		luz.light_energy = 0.0
	for mat in _lamparas:
		mat.emission_energy_multiplier = 0.0
		mat.albedo_color = Color(0.1, 0.1, 0.1)
	var emergencia := get_node("LuzNaveA") as OmniLight3D
	emergencia.light_color = Color(1.0, 0.35, 0.12)
	emergencia.light_energy = 1.3


func _on_veredicto(_correcto: bool, destino: int, _p: PaqueteFiltro) -> void:
	encender(destino)


func encender(destino: int) -> void:
	# El paquete tarda en llegar a la boca: la luz lo espera.
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_callback(func() -> void: luces[destino].light_energy = energia_pico)
