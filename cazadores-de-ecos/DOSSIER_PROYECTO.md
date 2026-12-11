### Dominio A: Economía de Sesión (Place Botín - `Expedicion.server.luau`)
* **Recurso:** Energía (no persistente en DataStore; se borra al salir del servidor).
* **Multiplicadores:** El "Bono Multiplicador" (×1.0, ×1.25, ×1.6, ×2.0) proviene del **mejor eco obtenido previamente** durante esa misma sesión.
* **Marca Solar:** Sube el valor esperado de energía en +42.4% y quintuplica la aparición de Aurora (5%).
* **Sumidero actual:** Costo del puente solar (50 de energía). Después de eso, la energía satura sin utilidad.
### Dominio B: Economía Persistente (`ProgresoDatos.luau` y `Progreso.server.luau`)
* **Modelo:** Basado en **flags booleanos** (`ProgresoDatos.Claves`) guardados en DataStore con reintentos y `BindToClose`.
* **Monedas y XP:** No se guardan directamente; se **derivan** calculando los flags activados (`ProgresoDatos.Calcular`).
* **Precios actuales:** Mejora de Pedernal (60 monedas), Planeador Avanzado (65 monedas).
* **Techo actual:** Ingreso máximo derivado = 215 monedas / 350 XP (Nivel 3). Techo de 90 monedas sobrantes sin sumidero.
---
## 4. ESTADO REAL DE LAS ZONAS Y SISTEMAS
### A. Isla del Viento (`/isla-del-viento`):
* `BastonResonancia.luau`: Construcción procedimental del bastón (madera, latón, geoda neón, trail de luz y soldaduras).
* `ControlesCombate.luau`, `Defensa.server.luau`: Habilidades de resonancia y defensa sónica.
* `Planeadores.luau`, `Movimiento.client.luau`, `Corriente.client.luau`: Vuelo y desplazamiento por corrientes de aire.
### B. Cueva de la Geoda (`/cueva-de-la-geoda`):
* `Guardian.server.luau` (35 KB): **Combate activo**. Incluye `VidaGuardian`, escudos, fases de combate y sistema de turnos por personaje.
* `GeodaPresentacion.client.luau`, `Cueva.client.luau`: Presentación ambiental y acústica.
### C. Molino del Viento (`/molino-del-viento`):
* `Molino.server.luau`, `Progreso.server.luau`, `ProgresoDatos.luau`: Núcleo de la persistencia de datos, guardado y cálculo de progreso.
* `LuceroCompaneros.luau`: Sistema de compañeros y habilidades de Lucero.
### D. Refugio del Viento y Ruinas del Faro (`/refugio-del-viento` y `/ruinas-del-faro`):
* `Refugio.client.luau` (43 KB), `Ecodex.luau`: Base de operaciones, interfaz del Ecodex y compañeros rescatados.
* `Faro.server.luau` (19 KB): Arco de rescate de Nimbo (`RescateNimbo`, `EclosionNimbo`, encendido del Faro).
### E. Archipiélago del Viento (`/archipielago-del-viento`):
* `BitacoraUI.luau`, `TrazadoArchipielago.luau`: Cartografía e interfaz de bitácora.
* `Puente.server.luau`, `Puente.client.luau`: Conexiones etéreas.
---
## 5. ESTÁNDARES Y CONVENCIONES DE CÓDIGO
1. **Lenguaje:** Luau moderno con tipado estricto.
2. **Nomenclatura:** Español claro y descriptivo (`conMarca`, `siguienteHuella`, `ProgresoDatos`).
3. **Estructura de archivos:**
   * `Nombre.luau`: ModuleScript.
   * `Nombre.server.luau`: Script del Servidor (Autoridad absoluta en recompensas, daño y datos).
   * `Nombre.client.luau`: LocalScript (Visuales, predicción de interfaz y cámara).
   * `Nombre.pruebas.luau`: Script de validación funcional.

---
## 6. INFRAESTRUCTURA LOCAL Y FLUJO DE CONTEXTO (RAG)
* **Ubicación del proyecto:** `C:\Users\migue\Documents\learning_journey\cazadores-de-ecos`
* **Scripts de indexación (`scripts/`):**
  * `generate_summaries.py`: Genera resúmenes de los 43 archivos `.luau` en `.summaries/`.
  * `index_summaries.py`: Construye el índice vectorial FAISS en `.faiss/luau_index.faiss` (`metadata.json`).
  * `retrieve.py` y `build_prompt.ps1`: Recuperan los resúmenes más relevantes según la consulta para armar prompts ligeros (`final_prompt.txt`).
* **Actualización automática (`watch_updates.py`):** Watcher con `watchdog` que detecta creaciones o modificaciones en `.luau`/`.py` (con pausa de 3 s) y regenera `.summaries/` y `.faiss/` automáticamente.
* **Contexto completo para DeepSeek Web:** `contexto_completo.txt` reúne todos los `.luau` del proyecto en un solo archivo para carga inicial.
* **Roles y flujo del equipo:** Documentados en `ROLES_EQUIPO.md` (DeepSeek V4.1 Flash → Claude Sonnet 5.5 → Antigravity → ChatGPT 6.2 Astra).

---
## 7. HISTORIAL DE SPRINTS
* **Sprint 1 — Estabilización (12 bugs, 2026-11-26):** Implementado en disco (`S1-A` a `S1-D`):
  * `Hallazgos.luau`: `aurora`, `indiceAurora`, `porNombre`, `resolver`, tabla congelada (`S1-BUG02`).
  * `ConstantesCombate.luau`: módulo compartido congelado (`S1-BUG07`).
  * `ProgresoDatos.luau`: compras permanentes en `normalizar`, protección `compraValidada` en `Fusionar`, saldo negativo sin clamp con `warn` (`S1-BUG10`, `S1-BUG14`).
  * `Progreso.server.luau`: códigos de motivo estables (`PerfilIlegible` / `GuardadoNoDisponible`), presupuesto de `BindToClose` a 27 s y último intento único (`S1-BUG11`, `S1-BUG13`).
  * `Expedicion.server.luau`: fábrica `nuevoEstadoSesion`, `resetearSesion`, `ModoBotin` (`Titular`/`Observador`), promoción del observador, `calcularOrigen` con raycast y fallback, filtro `bono > 1`, consumidor `Hallazgos.aurora` (`S1-BUG01`, `S1-BUG02`, `S1-BUG03`, `S1-BUG04`, `S1-BUG08`).
  * `Puente.server.luau`: limpieza de conexiones en `PlayerRemoving`, `limite.Touched` con debounce y red de seguridad a 1 s (`S1-BUG05`, `S1-BUG06`).
  * `Cueva.client.luau`: lectura de `ReplicatedStorage/ConstantesCombate` sin fallback (`S1-BUG07`).
* **Sprint 1.5 — Hotfix post-revisión (4 fixes, 2026-11-27):** Implementado en disco (`S15-1` a `S15-3`):
  * `Expedicion.server.luau`: forward declaration `local resetearSesion` (`S15-FIX04`); registro unificado `tweensActivos` con `registrarAnimacion` y `cancelarAnimaciones` en `moverEco` y `aparecer`, ejecutado en orden estricto dentro de `resetearSesion` (`S15-FIX01`, `S15-FIX02`); atributo `QA_EscalaTiempo` (solo en `RunService:IsStudio()`, atributo de QA, no producción).
  * `ProgresoDatos.luau` y `Progreso.server.luau`: `MOTIVOS` congelado, `codigoDeFallo`, normalización en `actualizar` y barrera en `tramitar` manteniendo `PerfilIlegible` y `GuardadoNoDisponible` (`S15-FIX03`).
  * **Estado:** Verificado en Studio (2026-11-28) — `T1`, `T2`, `T3` y `T4` aprobadas 3/3 con `QA_EscalaTiempo = 10`; `T5` aprobada 3/3; `T6` unitario 3/3 (`PerfilIlegible` / `GuardadoNoDisponible`).

* **S6-3 (Audio y Cámara) — COMPLETADO Y VERIFICADO en la copia de escucha, 2026-12-08.** Se integraron M1, M3, M4, M5, S1 y S3. Se verificaron las transiciones con fundidos cruzados y se corrigió el corte de M5 al volver a Isla. Miguel aprobó la mezcla y las transiciones de oído en Play Solo. El Play Solo automatizado de la calibración final dio OK, incluida la reproducción de M5 mientras baja su volumen y sube M1.
* **S6-4 (Evidencia y respaldo) — COMPLETADO Y VERIFICADO, 2026-12-08.** El paquete conserva la regresión 19/19 de la revisión anterior de S6-3 y el Play Solo automatizado de la versión aprobada. La copia de escucha y Bitácora principal se archivan por separado. El mapa principal todavía está pendiente de sincronizar con los scripts de S6-3.


## Deudas cerradas en Sprint 3

- **TurnosFaroQA — cerrado.** El Faro conserva el puesto durante una pérdida breve de apoyo y espera el contacto antes de admitir al jugador. TurnosFaroColaQA protege el relevo.
- **BUG-REF-01 — cerrado.** GestorConexiones desconecta las señales de Consumibles y de los retratos de Planeadores al ocultar su pestaña o cerrar la mochila. Refugio.client conserva sus conexiones de vida completa.

## Deudas Sprint 6

- S6-2: si Furia agota su tiempo justo al preparar la segunda embestida, las chispas pueden terminar su animación de hasta 0.28s. Cosmético. No afecta a lógica de combate.
- S6-2: el test `FeedbackDos` puede marcar `INCONCLUSO` si el entorno de test no renderiza frames durante la ventana de shake (0.30s desde impacto). Esto ocurre en Studio CLI con carga alta. El código del juego NO se modifica: la sacudida sigue anclada al impacto. En dispositivos lentos, el jugador pierde el shake pero recibe borde + sonido + barra de vida. Verificado en 19 tests de regresión.
- S6-3 (M2 y S2): música de Cueva y crujido de cristal pendientes. Las generaciones elegibles con créditos gratis pueden aparecer en el catálogo público de ForgeGUI según su configuración.
- S6-3 (audio): tras el bloqueo del piloto en ForgeGUI, se prepararon seis audios localmente y se validaron sus IDs en Studio. Los permisos se deben comprobar para cualquier experiencia que se publique.

## Assets de audio

| Asset | Duración registrada | ID | Reproducción |
| --- | ---: | --- | --- |
| M1 · Isla del Viento | 82,96 s | `139257794372820` | Bucle |
| M3 · Combate Guardián | 114,03 s | `133840348176589` | Bucle |
| M4 · Combate Furia | 88,23 s | `84305833307828` | Bucle |
| M5 · Victoria de Furia | 16,35 s | `103164465623261` | Una vez |
| S1 · Viento ambiental | 18,50 s | `79144687301350` | Bucle |
| S3 · Pulso de Furia | 0,76 s | `82354756309137` | Un pulso cada 2 s |

Para subir futuros audios con permiso de uso, abrir [Creator Dashboard](https://create.roblox.com/dashboard/creations), elegir **Development Items → Audio → Upload** y subir los archivos. Tras la moderación, copiar el ID de cada pista. Para una experiencia existente, abrir **Permissions → Experiences → Add experiences**, ingresar su **Universe ID**, pulsar **Add** y **Done**. Si Bitácora se mantiene solo como archivo local, este paso se aplica cuando exista la experiencia de Roblox a la que pertenece. Ver [requisitos de audio](https://create.roblox.com/docs/audio/assets) y [permisos por experiencia](https://create.roblox.com/docs/projects/assets/privacy#to-games).
