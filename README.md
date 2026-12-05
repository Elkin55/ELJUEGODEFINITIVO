# Firewall Físico — Packet Sorter 3D

Videojuego 3D hecho en **Godot 4.7** con assets modelados y animados en **Blender**.

El juego tiene dos mecánicas, elegibles desde el menú de inicio:

- **Modo 01 — Sala de Servidores**: clasificar paquetes en la cinta antes de que se
  acumulen, al estilo *Overcooked*. Cuarentena, compuerta y mucha prisa.
- **Modo 02 — Zona de Combate**: shooter en **primera persona** por oleadas,
  estética retro-futurista.

## Armas

Sin munición: lo que limita es la cadencia, no las balas. Las cinco están
equilibradas alrededor de 120-130 DPS para que ninguna sobre.

| Tecla | Arma | Daño | DPS | Secundario (clic derecho) |
|---|---|---|---|---|
| 1 | Puño | 20 | 60 | Golpe fuerte de 45 con empujón |
| 2 | Cuchillo | 40 | 100 | Parry · **Q** lo lanza (70, o 175 a la cabeza) |
| 3 | Pistola | 28 | 127 | Ráfaga de 5 balas en cono de 9° |
| 4 | Escopeta | 11 × 10 postas | 129 | Bala única de 60 de daño, más precisa; pierde daño con la distancia |
| 5 | Ametralladora | 9 | 120 | Automática, 800 rpm |

Crítico ×2 al dar en la cabeza (×2.5 con el cuchillo).

## Enemigos de la arena

- **Killer:** persigue y ataca cuerpo a cuerpo; 100 de vida y 12 de daño.
- **Tirador:** mantiene distancia y lanza proyectiles; 70 de vida y 9 de daño.
- **Tanque:** aparece desde la tercera oleada; es más lento, tiene 220 de vida y
  golpea por 20 de daño. Resiste parte del empuje y los impactos pequeños no
  interrumpen la preparación de su golpe. Las oleadas aumentan la vida y la
  velocidad de los enemigos progresivamente.

## Controles

| Tecla | Acción |
|---|---|
| WASD | Moverse |
| Espacio | Saltar |
| Shift | Deslizarse |
| Ctrl | Dash (3 cargas) |
| 1-5 / rueda | Cambiar de arma |
| Clic izq. / der. | Atacar / secundario |
| Q | Lanzar el cuchillo |
| R | Recargar |
| T | Inspeccionar el arma |
| Espacio (en el aire) | Doble salto |
| ESC | Pausa, ajustes y salir al menú |

## Ajustes

Desde la pausa: sensibilidad del ratón, suavizado, campo de visión,
balanceo de cámara, sacudida, volumen e invertir el eje Y. Se guardan
solos en `user://ajustes.cfg`.

## Estructura

```
escenas/    escenas de Godot (menú, niveles, jugador, enemigos, HUD)
scripts/    lógica del juego
  armas/    arsenal, brazos en primera persona y proyectiles
modelos/    GLB y FBX con sus texturas
addons/     plugin godot_mcp (solo editor)
```

## Cómo abrirlo

1. Godot 4.7 o superior.
2. Importar la carpeta del proyecto.
3. Dejar que termine de importar los modelos (la primera vez tarda).
4. F5.

La escena principal es `escenas/MenuInicio.tscn`.

## Equipo

Castro Adolfo · Saltos Elkin · Burgos Richard
PUCE Manabí — Ingeniería de Software
