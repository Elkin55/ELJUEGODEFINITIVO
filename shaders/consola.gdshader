shader_type canvas_item;

// Capa de consola que se pone encima de todo el menu.
//
// No es un filtro "retro" porque toque: el juego va de un firewall que
// miras desde un puesto de control, asi que la pantalla del menu ES un
// monitor. Todo lo que hace este shader sale de esa idea.
//
//   aberracion  el rojo y el azul se separan hacia los bordes, como un
//               monitor mal calibrado. Solo en los bordes, para que el
//               texto del centro siga limpio y legible.
//   lineas      barrido horizontal fino
//   barrido     una banda clara que baja despacio, el refresco
//   grano       ruido que se mueve, para que nada quede muerto
//   vineta      oscurece las esquinas y empuja la vista al centro
//   fallo       sube con el teclado: desplaza filas enteras un instante

uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap;
uniform float aberracion : hint_range(0.0, 6.0) = 2.2;
uniform float lineas : hint_range(0.0, 1.0) = 0.55;
uniform float grano : hint_range(0.0, 0.3) = 0.045;
uniform float vineta : hint_range(0.0, 2.0) = 1.05;
uniform float fallo : hint_range(0.0, 1.0) = 0.0;

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centro = uv - vec2(0.5);
	float r = length(centro);

	// Fallo: parte la imagen en bandas horizontales y las corre. Se
	// dispara al cambiar de zona, un cuadro o dos, no de continuo.
	if (fallo > 0.001) {
		float banda = floor(uv.y * 22.0);
		float salto = (azar(vec2(banda, floor(TIME * 24.0))) - 0.5);
		uv.x += salto * 0.06 * fallo;
	}

	// La separacion de canales crece con la distancia al centro.
	vec2 desvio = centro * aberracion * 0.003 * (0.25 + r);
	vec3 col = vec3(
		texture(pantalla, uv + desvio).r,
		texture(pantalla, uv).g,
		texture(pantalla, uv - desvio).b);

	float linea = sin(uv.y * 1100.0) * 0.5 + 0.5;
	col *= 1.0 - linea * 0.13 * lineas;

	float barrido = fract(uv.y * 0.55 - TIME * 0.11);
	col += smoothstep(0.978, 1.0, barrido) * 0.05;

	col += (azar(uv * vec2(1600.0, 900.0) + vec2(TIME)) - 0.5) * grano;
	col *= 1.0 - clamp(r * r * vineta, 0.0, 0.85);

	COLOR = vec4(col, 1.0);
}
