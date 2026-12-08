extends SceneTree
## Genera subescenas con la API de Godot; no reescribe niveles compartidos.
const RUTA := "res://escenas/phishing/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(RUTA)
	_generar_copia()
	var jefe := Node3D.new()
	jefe.name = "JefePhishing"
	jefe.set_script(load("res://scripts/phishing/jefe_phishing.gd"))
	var inspector := Node.new()
	inspector.name = "Inspector"
	inspector.set_script(load("res://scripts/phishing/inspector_phishing.gd"))
	jefe.add_child(inspector)
	_guardar(jefe, "JefePhishing")
	var demo := Node3D.new()
	demo.name = "DemoPhishing"
	demo.set_script(load("res://scripts/phishing/demo_phishing.gd"))
	_guardar(demo, "DemoPhishing")
	quit()


func _generar_copia() -> void:
	var copia := Area3D.new()
	copia.name = "CopiaPhishing"
	copia.collision_layer = 2
	copia.collision_mask = 0
	copia.monitoring = false
	copia.set_script(load("res://scripts/phishing/copia_phishing.gd"))
	var forma := CollisionShape3D.new()
	forma.name = "Colision"
	var esfera := SphereShape3D.new()
	esfera.radius = 0.95
	forma.shape = esfera
	copia.add_child(forma)
	var visual := Node3D.new()
	visual.name = "Visual"
	copia.add_child(visual)
	_caja(visual, "Carcasa", Vector3(1.4, 1.0, 0.65), Vector3.ZERO, Color("52616c"))
	_caja(visual, "Frente", Vector3(1.14, 0.72, 0.04), Vector3(0, 0, 0.35), Color("ddd4bf"))
	_caja(visual, "BordeSuperior", Vector3(1.4, 0.10, 0.71), Vector3(0, 0.5, 0), Color("b29a72"))
	# Sobre en relieve: el mismo icono en los cuatro mensajes.
	var izquierda := _caja(visual, "SolapaIzquierda", Vector3(0.68, 0.045, 0.025), Vector3(-0.25, 0.08, 0.38), Color("394650"))
	izquierda.rotation.z = -0.55
	var derecha := _caja(visual, "SolapaDerecha", Vector3(0.68, 0.045, 0.025), Vector3(0.25, 0.08, 0.38), Color("394650"))
	derecha.rotation.z = 0.55
	for x in [-0.88, 0.88]:
		_caja(visual, "Estabilizador", Vector3(0.22, 0.5, 0.48), Vector3(x, -0.15, 0), Color("303e48"))
		_caja(visual, "Propulsor", Vector3(0.14, 0.08, 0.32), Vector3(x, -0.43, 0), Color("86a9b8"))
	var aro := MeshInstance3D.new()
	aro.name = "Aro"
	var toro := TorusMesh.new()
	toro.inner_radius = 0.82
	toro.outer_radius = 0.87
	toro.rings = 24
	toro.ring_segments = 8
	aro.mesh = toro
	aro.material_override = _material(Color("78949f"))
	aro.position.y = -0.63
	visual.add_child(aro)
	var texto := Label3D.new()
	texto.name = "Etiqueta"
	texto.text = "MENSAJE"
	texto.position.y = 0.95
	texto.font_size = 42
	texto.pixel_size = 0.006
	texto.outline_size = 8
	texto.modulate = Color("cfdfeb")
	texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual.add_child(texto)
	_guardar(copia, "CopiaPhishing")


func _caja(padre: Node3D, nombre: String, medidas: Vector3, posicion: Vector3, color: Color) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.name = nombre
	var malla := BoxMesh.new()
	malla.size = medidas
	nodo.mesh = malla
	nodo.material_override = _material(color)
	nodo.position = posicion
	padre.add_child(nodo, true)
	return nodo


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.65
	material.metallic = 0.25
	return material


func _propietario(nodo: Node, raiz: Node) -> void:
	for hijo in nodo.get_children():
		hijo.owner = raiz
		_propietario(hijo, raiz)


func _guardar(raiz: Node, nombre: String) -> void:
	_propietario(raiz, raiz)
	var escena := PackedScene.new()
	assert(escena.pack(raiz) == OK)
	assert(ResourceSaver.save(escena, RUTA + nombre + ".tscn") == OK)
	raiz.free()
