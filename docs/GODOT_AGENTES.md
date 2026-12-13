# Godot con Codex y Antigravity

Ambos agentes pueden trabajar por turnos sobre el mismo checkout y la misma rama.

## Proyecto local

- Ubuntu: `/home/a/.gemini/antigravity/scratch/ELJUEGODEFINITIVO`
- Windows: `\\wsl.localhost\Ubuntu\home\a\.gemini\antigravity\scratch\ELJUEGODEFINITIVO`
- Motor comprobado: `4.7.2.stable.official.ed1daf0bf`.
- Ejecutable: `C:\Users\a\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`.

La captura de Antigravity solo sirve como referencia: el estado actual se comprueba con Git y MCP.

## MCP de Codex

La configuracion global de Codex tiene dos servidores registrados:

- `godot`: el servidor Python original de `Downloads/godot-agent/godot-agent/godot_mcp_server.py`.
  Inspecciona proyectos, consulta la version y valida con el ejecutable real.
- `godot-editor`: `@shin2344234/godot-mcp` 0.1.2, instalado en
  `C:\Users\a\Downloads\godot-agent\godot-agent\runtime\node_modules`.
  Usa Node de Windows y apunta al checkout de Ubuntu por su ruta UNC.
  Permite editar nodos, recursos y AnimationTree mediante el complemento existente.

Se comprobo una conexion MCP real, incluyendo `godot_status`, `godot_project_info`,
lectura de escenas, cambios de nodos, guardado y ejecucion de Godot. El estado del editor
llego a indicar `editor_connected: true` y backend `editor (undoable, live)`.
El MCP original de Antigravity conserva su configuracion.

`codex mcp get godot` y `codex mcp get godot-editor` muestran la configuracion registrada.
Si una sesion que ya estaba abierta no muestra las herramientas nuevas, reiniciar Codex
y continuar el chat con esta carpeta de proyecto. Tambien pueden invocarse por un cliente MCP stdio.

## Cambio de agente

1. Terminar o detener la tarea del agente activo y guardar todas las escenas en Godot.
2. Revisar `git status --short --branch` y dejar un commit o explicar los cambios pendientes.
3. Dar al siguiente agente la misma ruta y el nombre de la rama. Pedirle leer `AGENTS.md`,
   consultar `godot_status` y revisar `git status` antes de tocar archivos.
4. Trabajar con un solo agente escribiendo escenas a la vez. No hace falta cambiar de rama
   para alternar agentes. El historial de los chats no se transfiere automaticamente.
5. Cerrar Godot antes de cambiar de rama o fusionar. Reabrirlo despues para refrescar recursos.

La rama `feat/adolfo-capitulo-1` parte de `main` local fusionado, commit `ddc6030`:
incluye `feat/sala-paquetes-v1` y `feat/bots-armas-fps-v1`.
Por decision del usuario, la fusion y el trabajo nuevo se mantienen solo locales;
no se ha publicado `main` ni la rama de Adolfo.

## Capitulo I de Adolfo

- `Zona1_SalaServidores.glb`: servidor principal con chasis, base, bahias e indicadores;
  rieles luminosos de la cinta. Se conservaron las mallas previas y el importador de colisiones.
- `PeligrosSala.tscn`: Areas3D independientes para cinta electrica y sobrecarga del servidor.
  La cinta avisa antes de descargar; ambos peligros se sobrecargan durante 4 s al perder un
  paquete o usar una compuerta incorrecta. Dano: 12 cada 0.8 s mientras el jugador esta dentro.
- `Enemigo.tscn`: AnimationTree con Idle, Correr, Atacar, Impacto y Muerte; transiciones
  suaves, bucles de locomocion y muerte terminal. Un impacto cancela el dano del ataque pendiente.
- `camara_tercera.gd`, conectado a `Jugador.tscn`: suavizado exponencial de giro y seguimiento,
  limites verticales, sensibilidad, inversion y FOV desde Opciones. SpringArm conserva sus colisiones.
- Autoload `Creditos`: saldo compartido durante la sesion entre ambos modos y reinicios de nivel.
  La sala recompensa clasificacion y rachas; la arena recompensa 20 por baja gestionada por Oleadas.
  Ambos HUD muestran el saldo. No es un guardado persistente al cerrar el juego.
  API: `sumar`, `gastar`, `penalizar`, `nueva_partida`; senal `cambiaron(total, delta)`.
- Correcciones: penalizaciones informan el descuento real, divisor de dificultad protegido,
  ataques interrumpidos sin dano pendiente y sincronizacion de inicializacion en la prueba FPS.

Las escenas se modificaron con las operaciones del MCP y las guardo Godot.
`project.godot` solo agrega el autoload `Creditos`.

## Verificacion

Con el ejecutable indicado y `--path` apuntando al proyecto:

```text
--headless --editor --import
--headless --script res://tests/probar_capitulo_uno.gd
--headless --script res://tests/probar_bots_fps.gd
--headless --script res://tests/probar_tanque_armas.gd
```

Capitulo I: 25 comprobaciones, cero fallos. Bots FPS: 12 comprobaciones, cero fallos.
Tanque y armas: 13 comprobaciones, cero fallos.
Tambien se ejecuto el menu fusionado y la sala mediante MCP sin errores de runtime.

Hallazgos anteriores fuera de este alcance: `node_3d.gd` contiene dos identificadores
inexistentes (`anim`, `comer_sandia`) y esta marcado como legacy por AGENTS.md.
La arena emite una advertencia de UID de la textura de `arms_rig.glb`; Godot resuelve
la textura por su ruta y las pruebas pasan. No se modificaron esos assets de Elkin.

## Argumentación técnica, informes e historial de cambios

Todos los agentes deben seguir las secciones 7 y 8 de [AGENTS.md](../AGENTS.md). Los informes deben explicar los nodos, jerarquías, parámetros, funciones de GDScript, mecanismos y comprobaciones reales de cada componente. Los mensajes de commits autorizados deben dejar un respaldo técnico del motivo, la implementación, la verificación y los pendientes relevantes, con un título breve y un cuerpo detallado según el alcance. No presentar una inspección del código como una prueba ejecutada ni inventar evidencia. Estas instrucciones no autorizan commits o push por sí mismas.
