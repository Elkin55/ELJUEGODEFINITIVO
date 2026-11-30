@tool
extends EditorScenePostImport

## Prepara el escenario al importarlo:
##  1. genera colision de malla, saltandose la decoracion pequena
##  2. baja la energia de las luces, que glTF exporta en candelas y llegan
##     a Godot con valores de miles
##  3. limita la emision de los materiales para que el bloom no queme la pantalla

const TAM_MINIMO := 0.28
const NOMBRES_SIN_COLISION := [
	"led", "neon", "luminaria", "franja", "junta", "linea", "marca",
	"senal", "foco_lente", "cable", "anillo", "umbral", "losa", "rejilla",
]

const ENERGIA_LUZ := 1.8
const ENERGIA_LUZ_ROJA := 1.1
const ALCANCE_LUZ := 15.0
const EMISION_MAXIMA := 1.6


func _post_import(escena: Node) -> Object:
	var mallas: Array[MeshInstance3D] = []
	var luces: Array[Light3D] = []
	_recoger(escena, mallas, luces)

	var con_colision := 0
	for m in mallas:
		if not _saltar(m):
			m.create_trimesh_collision()
			con_colision += 1

	for l in luces:
		_domar_luz(l)

	var materiales := {}
	for m in mallas:
		_domar_materiales(m, materiales)

	_adoptar(escena, escena)
	print("[post_import] colisiones %d/%d | luces %d | materiales emisivos %d"
		% [con_colision, mallas.size(), luces.size(), materiales.size()])
	return escena


func _recoger(nodo: Node, mallas: Array[MeshInstance3D], luces: Array[Light3D]) -> void:
	if nodo is MeshInstance3D:
		mallas.append(nodo)
	elif nodo is Light3D:
		luces.append(nodo)
	for hijo in nodo.get_children():
		_recoger(hijo, mallas, luces)


func _saltar(m: MeshInstance3D) -> bool:
	var nombre := m.name.to_lower()
	for clave in NOMBRES_SIN_COLISION:
		if nombre.contains(clave):
			return true
	if m.mesh == null:
		return true
	var caja := m.mesh.get_aabb().size
	return maxf(caja.x, maxf(caja.y, caja.z)) < TAM_MINIMO


func _domar_luz(l: Light3D) -> void:
	var c := l.light_color
	var roja := c.r > 0.6 and c.g < 0.4
	l.light_energy = ENERGIA_LUZ_ROJA if roja else ENERGIA_LUZ
	l.shadow_enabled = false
	if l is OmniLight3D:
		l.omni_range = ALCANCE_LUZ
		l.omni_attenuation = 1.4
	elif l is SpotLight3D:
		l.spot_range = ALCANCE_LUZ


func _domar_materiales(m: MeshInstance3D, vistos: Dictionary) -> void:
	if m.mesh == null:
		return
	for i in range(m.mesh.get_surface_count()):
		var mat := m.mesh.surface_get_material(i)
		if mat == null or not (mat is StandardMaterial3D):
			continue
		var id := mat.get_instance_id()
		if vistos.has(id):
			continue
		if mat.emission_enabled:
			vistos[id] = true
			mat.emission_energy_multiplier = minf(mat.emission_energy_multiplier, EMISION_MAXIMA)


func _adoptar(nodo: Node, raiz: Node) -> void:
	for hijo in nodo.get_children():
		if hijo.owner == null:
			hijo.owner = raiz
		_adoptar(hijo, raiz)
