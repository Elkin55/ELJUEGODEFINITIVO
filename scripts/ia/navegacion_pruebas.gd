extends Node3D
## Solo en Nivel_Richard_IA: reutiliza un NavMesh existente; si falta, hornea
## los cuerpos estaticos del escenario instanciado. No cambia el GLB de Elkin.
signal navegacion_preparada(poligonos: int)
var lista := false


func _ready() -> void:
	call_deferred("preparar")


func preparar() -> void:
	var escenario := get_parent().get_node("Escenario") as Node3D
	var regiones := get_parent().find_children("*", "NavigationRegion3D", true, false)
	for existente in regiones:
		if existente.navigation_mesh != null and existente.navigation_mesh.get_polygon_count() > 0:
			lista = true
			navegacion_preparada.emit(existente.navigation_mesh.get_polygon_count())
			return
	var malla := NavigationMesh.new()
	malla.agent_radius = 0.6
	malla.agent_height = 2.4
	malla.agent_max_climb = 0.3
	malla.agent_max_slope = 45.0
	malla.cell_size = 0.2
	malla.cell_height = 0.1
	malla.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malla.geometry_collision_mask = 1
	var datos := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(malla, datos, escenario)
	NavigationServer3D.bake_from_source_geometry_data(malla, datos)
	var region := NavigationRegion3D.new()
	region.name = "NavigationRegionPruebas"
	region.navigation_mesh = malla
	var mapa := get_world_3d().get_navigation_map()
	var revision := NavigationServer3D.map_get_iteration_id(mapa)
	escenario.add_child(region)
	# El servidor puede hornear/sincronizar en otro hilo: dos frames no garantizan
	# un mapa util. Consultar antes devolvia Vector3.ZERO para todos los enlaces.
	while NavigationServer3D.map_get_iteration_id(mapa) == revision:
		await get_tree().physics_frame
	# Esperar geometria consultable, no solo el registro inicial de una region.
	while not NavigationServer3D.map_get_closest_point_owner(mapa, Vector3.ZERO).is_valid():
		await get_tree().physics_frame
	# El mapa actual deja la plataforma central desconectada. El salto es una
	# capacidad real del bot, representada por enlaces en este nivel de prueba.
	# El NavMesh oficial de Elkin se reutiliza arriba y no recibe estos enlaces.
	if escenario.find_child("Plataforma_Central", true, false) != null:
		for direccion in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var lateral: Vector3 = Vector3(-direccion.z, 0, direccion.x) * 2.4
			var enlace := NavigationLink3D.new()
			enlace.name = "SaltoPlataforma" + str(get_child_count())
			enlace.start_position = NavigationServer3D.map_get_closest_point(mapa, direccion * 5.8 + lateral)
			enlace.end_position = NavigationServer3D.map_get_closest_point(mapa, direccion * 4.0 + lateral + Vector3.UP * 0.9)
			enlace.travel_cost = 2.0
			add_child(enlace)
		await get_tree().physics_frame
		await get_tree().physics_frame
	lista = malla.get_polygon_count() > 0
	navegacion_preparada.emit(malla.get_polygon_count())
