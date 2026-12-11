extends Node3D

signal navegacion_preparada
var lista := false
var _mapa: RID
var _celda_anterior := 0.25
var _altura_anterior := 0.25

func _ready() -> void:
	add_to_group("navegacion_sala")
	preparar.call_deferred()

func preparar() -> void:
	var malla := NavigationMesh.new()
	malla.agent_radius = 0.45
	malla.agent_height = 1.85
	malla.agent_max_climb = 0.3
	malla.cell_size = 0.05
	malla.cell_height = 0.05
	malla.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malla.geometry_collision_mask = 1
	var datos := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(malla, datos, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(malla, datos)
	var region := NavigationRegion3D.new()
	region.name = "SueloTransitable"
	region.navigation_mesh = malla
	var mapa := get_world_3d().get_navigation_map()
	_mapa = mapa
	_celda_anterior = NavigationServer3D.map_get_cell_size(mapa)
	_altura_anterior = NavigationServer3D.map_get_cell_height(mapa)
	NavigationServer3D.map_set_cell_size(mapa, malla.cell_size)
	NavigationServer3D.map_set_cell_height(mapa, malla.cell_height)
	var revision := NavigationServer3D.map_get_iteration_id(mapa)
	add_child(region)
	for i in range(180):
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(mapa) > revision and NavigationServer3D.map_get_closest_point_owner(mapa, Vector3.ZERO).is_valid():
			lista = malla.get_polygon_count() > 0
			break
	navegacion_preparada.emit()

func _exit_tree() -> void:
	if _mapa.is_valid():
		NavigationServer3D.map_set_cell_size(_mapa, _celda_anterior)
		NavigationServer3D.map_set_cell_height(_mapa, _altura_anterior)

func punto_transitable(posicion: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_world_3d().get_navigation_map(), posicion)
