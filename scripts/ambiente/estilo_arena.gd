@tool
extends Node
## Apariencia industrial de la arena. Solo modifica copias locales de materiales
## y luces de Escenario; conserva el GLB compartido, las colisiones y el combate.
const PALETA := {
	"ArenaPiso": Color(0.29, 0.30, 0.31),
	"ArenaPlaca": Color(0.36, 0.37, 0.38),
	"ArenaPared": Color(0.40, 0.45, 0.49),
	"ArenaMetal": Color(0.43, 0.45, 0.47),
	"ArenaOscuro": Color(0.15, 0.17, 0.19),
	"ArenaJunta": Color(0.07, 0.08, 0.09),
	"ArenaAmar": Color(0.72, 0.55, 0.22),
	"Escombro": Color(0.32, 0.31, 0.29),
	"NeonCian": Color(0.48, 0.55, 0.58),
	"NeonRojo": Color(0.48, 0.22, 0.16),
	"DiscoCentral": Color(0.30, 0.34, 0.37),
	"Energia": Color(0.55, 0.32, 0.10),
}


func _ready() -> void:
	# El nodo tambien se ejecuta en el editor para previsualizar los overrides.
	call_deferred("aplicar")


func aplicar() -> void:
	var nivel := get_parent()
	var escenario := nivel.get_node_or_null("Escenario")
	if escenario == null:
		return
	var materiales := {}
	for malla in escenario.find_children("*", "MeshInstance3D", true, false):
		if malla.mesh == null:
			continue
		for superficie in range(malla.mesh.get_surface_count()):
			# Leer siempre el original: aplicar varias veces no acumula ajustes.
			var original := malla.mesh.surface_get_material(superficie) as StandardMaterial3D
			if original == null:
				continue
			var lampara: bool = str(malla.name).begins_with("Foco_lente") \
				or str(malla.name).begins_with("Foco_Pared")
			var clave := "%d/%s" % [original.get_instance_id(), lampara]
			if not materiales.has(clave):
				materiales[clave] = _crear_material(original, lampara)
			malla.set_surface_override_material(superficie, materiales[clave])
	for luz in escenario.find_children("*", "Light3D", true, false):
		var foso: bool = str(luz.name).begins_with("Luz_Foso")
		var puerta: bool = str(luz.name).begins_with("Luz_Puerta")
		luz.light_color = Color(1.0, 0.73, 0.40) if foso else Color(1.0, 0.95, 0.88)
		luz.light_energy = 0.3 if foso else (0.45 if puerta else 0.75)
		if luz is OmniLight3D:
			luz.omni_range = 3.0 if foso else (5.0 if puerta else 12.0)
			luz.omni_attenuation = 1.5
	var entorno := nivel.get_node_or_null("Entorno") as WorldEnvironment
	if entorno != null and entorno.environment != null:
		var ambiente := entorno.environment.duplicate() as Environment
		ambiente.background_color = Color(0.20, 0.23, 0.26)
		ambiente.ambient_light_color = Color(0.85, 0.89, 0.93)
		ambiente.ambient_light_energy = 0.65
		ambiente.glow_enabled = false
		ambiente.fog_enabled = false
		ambiente.adjustment_saturation = 1.0
		ambiente.adjustment_contrast = 1.02
		ambiente.adjustment_brightness = 1.0
		ambiente.ssao_intensity = 1.1
		entorno.environment = ambiente
	var relleno := nivel.get_node_or_null("LuzRelleno") as DirectionalLight3D
	if relleno != null:
		relleno.light_color = Color(1.0, 0.96, 0.90)
		relleno.light_energy = 0.8


func _crear_material(original: StandardMaterial3D, lampara: bool) -> StandardMaterial3D:
	var material := original.duplicate() as StandardMaterial3D
	material.resource_local_to_scene = true
	material.albedo_color = PALETA.get(original.resource_name, original.albedo_color)
	material.emission_enabled = false
	material.emission_energy_multiplier = 0.0
	material.roughness = 0.78
	material.metallic = minf(material.metallic, 0.25)
	if lampara:
		material.albedo_color = Color(0.90, 0.88, 0.81)
		material.emission_enabled = true
		material.emission = Color(1.0, 0.94, 0.82)
		material.emission_energy_multiplier = 0.8
	elif original.resource_name == "Energia":
		material.emission_enabled = true
		material.emission = Color(0.70, 0.38, 0.10)
		material.emission_energy_multiplier = 0.22
	return material
