extends SceneTree
## Ejecutar tras exportar_poses.py: Godot --headless --path . --script herramientas/poses/generar_biblioteca.gd

func vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

func quaternion(v: Array) -> Quaternion:
	return Quaternion(v[0], v[1], v[2], v[3]).normalized()

func transformacion(m: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(m[0][0], m[1][0], m[2][0]),
		Vector3(m[0][1], m[1][1], m[2][1]), Vector3(m[0][2], m[1][2], m[2][2])),
		Vector3(m[0][3], m[1][3], m[2][3]))

func _initialize() -> void:
	var ruta := "res://arte/poses_armas/agarres.json"
	var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	var biblioteca := AnimationLibrary.new()
	for pose: Dictionary in datos.poses:
		var animacion := Animation.new()
		animacion.length = 0.1
		for hueso: String in pose.rotations:
			var pista := animacion.add_track(Animation.TYPE_ROTATION_3D)
			animacion.track_set_path(pista, NodePath("Skeleton3D:" + hueso))
			animacion.rotation_track_insert_key(pista, 0.0, quaternion(pose.rotations[hueso]))
		animacion.set_meta("mano_derecha", quaternion(pose.right_hand_model))
		animacion.set_meta("mano_izquierda", quaternion(pose.left_hand_model))
		animacion.set_meta("hombro_izquierdo", vector(pose.left_shoulder_position))
		animacion.set_meta("anclaje_arma", transformacion(pose.weapon_socket))
		if pose.left_socket != null:
			animacion.set_meta("anclaje_apoyo", transformacion(pose.left_socket))
		biblioteca.add_animation(pose.name, animacion)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://animaciones"))
	var error := ResourceSaver.save(biblioteca, "res://animaciones/agarres_fps.tres")
	print("BIBLIOTECA_AGARRES: ", biblioteca.get_animation_list(), " error=", error)
	quit(error)
