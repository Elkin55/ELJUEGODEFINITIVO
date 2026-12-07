extends RefCounted
## Ejemplos ficticios: .example y .test son dominios reservados, sin enlaces activos.
## La respuesta se define en el caso, nunca por color, HTTPS o aspecto del dron.

const DOMINIO := "empresa.example"
const CASOS := [
	{
		"asunto": "Verifica tu acceso a la cuenta",
		"url": "https://empresa.example.validar-cuenta.test/acceso",
		"motivo": "El dominio real es validar-cuenta.test. Escribir empresa.example delante no lo convierte en un sitio de la empresa."
	},
	{
		"asunto": "Actualización de tu perfil",
		"url": "https://ernpresa.example/perfil",
		"motivo": "ernpresa usa las letras r y n para imitar la m de empresa. Revisa el nombre completo, aunque tenga HTTPS."
	},
	{
		"asunto": "Consulta tu notificación pendiente",
		"url": "https://empresa.example@revision.test/aviso",
		"motivo": "El destino está después de @: revision.test. La parte anterior es información de usuario, no el dominio de destino."
	},
	{
		"asunto": "Abre el documento compartido",
		"url": "https://documentos.test/empresa.example/informe",
		"motivo": "El sitio es documentos.test. empresa.example aparece en la ruta; una ruta no demuestra quién controla el sitio."
	}
]


static func ronda(caso: int, malicioso: int) -> Array[Dictionary]:
	var fichas: Array[Dictionary] = []
	var ejemplo: Dictionary = CASOS[caso % CASOS.size()]
	var destinos := ["acceso", "cuentas", "documentos", "soporte"]
	for i in range(4):
		var malo := i == malicioso
		fichas.append({
			"asunto": ejemplo.asunto,
			"remitente": "Soporte de Empresa",
			"url": ejemplo.url if malo else "https://%s.empresa.example/portal" % destinos[i],
			"malicioso": malo,
			"motivo": ejemplo.motivo if malo else "El destino pertenece a empresa.example o a uno de sus subdominios autorizados en este ejercicio. El nombre del remitente y HTTPS por sí solos no bastan."
		})
	return fichas
