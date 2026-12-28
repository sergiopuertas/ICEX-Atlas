# Registro de decisiones (ADR ligero)

Formato: **D-NNN · Título** — contexto → decisión → consecuencias.

## D-001 · Escala 1.000 → 5.000 socios
Contexto: el prompt pedía dimensionar para 10.000 y diseñar para 100.000. El 16/11/2026 producto lo reduce para controlar coste.
Decisión: dimensionar para **1.000** socios al arrancar con **tope de diseño de 5.000**.
Consecuencias: plan **Supabase Pro** (instancia Small/Medium) basta; no hace falta Team. Pro incluye 500 conexiones
Realtime concurrentes; con 5.000 socios y ~10 % de concurrencia en pico estamos en el límite, por eso se desactiva el
tope de gasto (spend cap) para poder ampliar cuota sin corte. El feed sigue en *fan-out on read* (D-010) y la tabla
`feed_items` queda preparada pero inactiva. Las particiones mensuales de mensajes se mantienen porque son baratas y
facilitan la retención.

## D-002 · Flutter 3.47.9 (N‑1) fijado con FVM
La estable más reciente el 16/11/2026 es 3.50.0 (11/11/2026); N‑1 = **3.47.9** (Dart 3.13.7). Fijado en `.fvmrc`.

## D-003 · Toda la Data API pasa por el esquema `api`
Solo se expone `api` en `config.toml`. Cada módulo vive en su esquema (no expuesto). Las funciones de `api` son
`security invoker` (RLS aplica) salvo las que necesitan escribir en filas de otros usuarios (notificaciones, colas),
que son `security definer` con `set search_path = ''` y comprobación explícita de membresía.
En la app, todos los repositorios dependen de una interfaz `ApiClient.rpc()` → fácil de simular en tests.

## D-004 · Modelos Dart escritos a mano, codegen solo donde aporta
Riverpod con `riverpod_generator` y Drift con `drift_dev` (obligatorios). Los modelos de dominio son clases inmutables
con `fromJson` manual: menos tiempo de build y sin dependencia de `freezed`.

## D-005 · Fuentes empaquetadas
DM Sans y Sora se incluyen como TTF (licencia OFL, obtenidas de Fontsource) en lugar de `google_fonts`, para no
enviar la IP del usuario a Google en tiempo de ejecución (RGPD) y funcionar offline.

## D-006 · Proveedor OIDC de pruebas propio (`oidc-provider` de panva) en Docker
El prompt sugiere mock-oauth2-server o Keycloak. Se usa un contenedor Node con `oidc-provider` (implementación OIDC
certificada) porque permite emitir exactamente el claim `icex_member_verified` igual que hará WordPress, con dos
usuarios semilla (verificado y no verificado) y sin configuración de reinos. Imagen base `node:22-alpine` (Docker Hub).

## D-007 · Proveedor `custom:icex-alumni` dado de alta por Admin API
Los proveedores OIDC personalizados de Supabase Auth (GA abril 2026) no se configuran en `config.toml`; se crean con la
Admin API (`POST /auth/v1/admin/custom-providers`). `scripts/setup-local-auth.sh` lo hace en local y el runbook explica
producción.

## D-008 · Verificación de socio en dos capas
1. **Before User Created hook** (SQL): rechaza el alta si el ID token no trae `icex_member_verified = true`.
2. **Custom Access Token hook** (SQL): en cada emisión/refresh de JWT comprueba `identity.members.status = 'active'`
   y añade `user_role`; si el socio está dado de baja, devuelve error → no hay sesión nueva.
3. **RLS**: todas las políticas exigen `identity.is_member()` (fila activa). Un usuario de Auth sin membresía activa
   no lee ni escribe nada aunque tenga un JWT válido.
El cron diario (`identity.sync_memberships`) marca bajas y revoca sesiones (`auth.sessions`/`auth.refresh_tokens`).

## D-009 · Mensajes particionados por mes **por rango de UUIDv7**
Una tabla particionada exige que la PK contenga la clave de partición. Como el id es UUIDv7 (ordenado por tiempo),
se particiona por `RANGE (id)` con límites calculados del primer UUIDv7 de cada mes. Así `id` sigue siendo PK única
→ idempotencia por id sin columnas extra. `pg_cron` crea las particiones de los 3 meses siguientes.

## D-010 · Feed fase 1 = fan-out on read
`api.get_feed(cursor)` une seguidos + clubs + novedades oficiales con índice `(autor_id, creado desc)` y keyset
`(creado, id)`. `feed.feed_items` existe sin uso para migrar a fan-out on write si algún día hace falta.

## D-011 · IdP de pruebas en red Docker TEST-NET-3 con TLS de desarrollo
Supabase Auth exige issuer **HTTPS** y bloquea issuers que resuelvan a IPs privadas (protección SSRF, también en
tiempo de ejecución). En local: el IdP vive en la red `icex-atlas-idpnet` (203.0.113.0/24, rango de documentación
RFC 5737, no privado) como `idp.icex-atlas.test`, con certificado firmado por una CA de desarrollo
(`scripts/dev-certs.sh`). `scripts/setup-local.sh` conecta el contenedor de Auth a esa red y añade la CA a su almacén.
En el host, `idp.icex-atlas.test → 127.0.0.1`. Funciona en Linux, CI y Docker Desktop sin iptables.
En producción no aplica nada de esto: WordPress tiene un dominio público con certificado real.

## D-012 · `custom_claims_allowlist` obligatorio en el proveedor
Supabase Auth descarta los claims no estándar del ID token salvo los incluidos en `custom_claims_allowlist` del
proveedor. Sin `icex_member_verified` en esa lista **ningún socio nuevo podría entrar** (el hook lo rechazaría).
Los claims permitidos llegan a `raw_user_meta_data.custom_claims`. Se configura en local (setup-local.sh) y es un paso
explícito del runbook de producción y de PARADAS_HUMANAS.

## D-013 · Los hooks de Auth requieren reiniciar el stack
Cambios en `[auth.hook.*]` de `config.toml` no se aplican con `db reset`: hace falta `supabase stop && supabase start`.
Detectado al ver que un no socio entraba con los hooks recién configurados. El test de integración
`scripts/e2e/auth.test.mjs` cubre ahora el rechazo de no verificados contra el stack real.

## D-014 · Embeddings de 384 dimensiones (gte-small en el propio Edge Runtime)
`orientador.documents.embedding` es `vector(384)`. En producción el proveedor por defecto es `gte-small`, que
Supabase ejecuta dentro del Edge Runtime (`Supabase.ai.Session`): los textos de perfiles y publicaciones no salen
de la región de Supabase. En desarrollo/tests: `MockEmbeddings` (feature hashing determinista). Cambiar a otro
modelo con otra dimensión exige una migración del índice HNSW. El LLM que redacta los pasos es intercambiable
(`LLM_PROVIDER`: mock | openai-compatible | anthropic) y su elección es una parada humana. Los alumni sugeridos
salen siempre de la búsqueda vectorial (nunca del LLM), así no se inventan personas.

## D-015 · Linter estricto: very_good_analysis 11 con tres excepciones
`public_member_api_docs` (es una app, no un paquete), `lines_longer_than_80_chars` (usamos `dart format` con
`page_width: 100`) y `unnecessary_type_name_in_constructor`/`unnecessary_const_in_enum_constructor` (sintaxis
abreviada de constructores de Dart 3.13; mantenemos la clásica, que es la que usa el ecosistema Flutter).
Además: `strict-casts`, `strict-inference`, `strict-raw-types`. `flutter analyze` debe dar 0 avisos.

## D-016 · Accesibilidad: dos colores de fase oscurecidos un 5-10 %
Los badges de fase llevan texto blanco de 11 px en negrita (no cuenta como «texto grande» en WCAG). Con los colores
exactos del mockup, Fase 0 (#8A7E75, 3,95:1) y Fase II (#DA4620, 4,31:1) no llegaban al 4,5:1 de WCAG 2.2 AA. Se usan
#7C7169 (4,75:1) y #CF431E (4,69:1): visualmente casi idénticos. Un test (`test/core/core_test.dart`) comprueba el
contraste de todas las combinaciones de texto/fondo del tema.

## D-017 · Panel de administración en Flutter web, autorización solo en el servidor
`/admin` es una app Flutter web mínima (Resumen, Novedades, Denuncias, Clubs, Socios) que usa el mismo login
OIDC y el esquema `api`. La comprobación de rol en el cliente es solo de experiencia de usuario: cada `api.admin_*`
valida `identity.is_admin()`/`is_moderator()` en PostgreSQL (cubierto por pgTAP). Moderación ve Resumen y Denuncias;
solo administración publica novedades, gestiona clubs, cambia roles y suspende socios.

## D-018 · Firebase opcional en compilación
El plugin Gradle `com.google.gms.google-services` (4.5.0) solo se aplica si existe `android/app/google-services.json`,
y `Firebase.initializeApp()` está protegido. Así la app compila y se prueba en local y en CI sin proyecto Firebase,
que es una parada humana. Con la configuración presente (inyectada por CI desde secretos) el push se activa sin
cambiar código. En iOS, `Runner.entitlements` declara `aps-environment`.

## D-019 · Release: Fastlane y CI sin publicar en tiendas
Los flujos `release-mobile.yml` suben solo a **TestFlight** y a la **pista interna** de Play como borrador
(`skip_submission`, `release_status: draft`). Pasar a producción en las tiendas es siempre una acción humana en cada
consola. El despliegue del backend (`deploy-backend.yml`) es manual (`workflow_dispatch`) y producción exige
aprobación del *environment* de GitHub. El seed nunca se aplica fuera de local.

## D-020 · Navegación con `StatefulShellRoute.indexedStack`
Las cinco pestañas (Inicio, Red, Mapa, Mensajes, Orientador) son ramas de un `StatefulShellRoute.indexedStack`
de go_router en lugar de un `ShellRoute`. Cada pestaña conserva su `Navigator`, su scroll y sus datos al cambiar
de pestaña, como en Instagram o LinkedIn; antes cada cambio destruía la página (el feed se recargaba y el
Orientador perdía sus respuestas). Volver a tocar la pestaña activa la lleva arriba (`tabReselectedProvider`).
Las hojas inferiores que se abren desde una pestaña usan `useRootNavigator: true` para cubrir la barra inferior.

## D-021 · Estado compartido de publicaciones (`PostOverrides`)
Recomendar, comentar y borrar se aplican sobre un único estado (`postOverridesProvider`, keepAlive por usuario)
que leen todas las tarjetas (`ConnectedPostCard`), en lugar de que cada lista tenga su copia. Así una publicación
se ve igual en Inicio, en el perfil y en el detalle. El estado se limpia al refrescar el feed y al cambiar de
usuario. Las peticiones de Recomendar en curso bloquean toques repetidos sobre la misma publicación.

## D-022 · Servicios de sesión dependen de `sessionUserIdProvider`
Push, presencia, no leídos y las suscripciones de Realtime dependen del id del usuario (`sessionUserIdProvider`,
un `select` sobre la sesión) y no del estado de sesión completo. El estado cambia cada vez que se recarga el perfil
(editar, cambiar foto, privacidad) y antes eso reiniciaba esos servicios; el de push, al pararse, daba de baja el
token del dispositivo. `refreshMe()` ya no cierra la sesión ante un fallo de red.

## D-023 · Diálogos con campo de texto como `StatefulWidget`
Todo diálogo con `TextField` crea y libera su `TextEditingController` en su propio `State`
(`lib/shared/widgets/dialogs.dart`). Liberarlo tras `await showDialog(...)` provocaba
«A TextEditingController was used after being disposed» durante la animación de cierre. Publicar y compartir
en la red usan ahora una pantalla de composición completa (`/publicar`) en lugar de un diálogo.

## D-024 · Cambio de cuenta con `prompt=login` y enlace a «Hazte socio»
El proveedor de identidad (WordPress en producción, el IdP simulado en local) recuerda la sesión. Tras un
«acceso solo para socios», volver a entrar reutilizaba en silencio la misma cuenta no socia. Ahora, tras un acceso
denegado o un cierre de sesión, y en «Entrar con otra cuenta», la app pide `prompt=login` y `max_age=0` (OIDC
estándar; Supabase Auth reenvía estos parámetros al proveedor). El IdP de pruebas (`oidc-provider`) los respeta;
**hay que comprobar en la copia de pruebas de WordPress (C2) que el plugin OpenID Connect Server también lo hace**.
Si no, el usuario tendría que cerrar sesión en la web para cambiar de cuenta.
La web de la asociación es `icex-alumni.com` (antes la app apuntaba a `icex-alumni.es`, que no existe), y a quien
no es socio se le envía a `MEMBERSHIP_URL` (`/hazte-alumni/`). Si el usuario vuelve a la app sin completar el acceso,
el botón se reactiva a los pocos segundos.

## D-025 · Acceso rápido de desarrollo
En local, la portada muestra «Modo desarrollo» con cuentas de prueba (ana, javier, laura y pedro sin membresía) que
entran con email y contraseña, sin navegador. Las cuentas están en `supabase/seed_dev_accounts.sql`, aplicado por
`setup-local.sh` y por `supabase db reset`. El proveedor Email está activo solo en `config.toml` (local), y
`identity.before_user_created` sigue rechazando cualquier alta que no venga de OIDC. La app solo muestra el panel con
`DEV_LOGIN=true` y `AppEnv.devLogin` lo ignora en producción (lo comprueba un test). Ver `docs/autenticacion.md`.

## D-026 · Estilo de marca en toda la app
La estética de la portada se lleva a todas las pantallas (`shared/widgets/brand.dart`): barra superior roja, logo
sobre una pastilla blanca, cabecera `HeroHeader` con degradado rojo, globo de puntos, barra amarilla, título en
blanco y borde de «hoja» donde empieza el contenido. Los contadores sobre rojo son amarillos y la fase sobre rojo
va en una pastilla blanca. El gris secundario se oscurece a `#57504D` (7,9:1 sobre blanco).

## D-027 · Feed para leer y Orientador sencillo
En el feed solo se intercala, una vez, el carrusel de sugerencias de personas. Se quitan el anuncio del Orientador y
«La comunidad en cifras». Los textos largos se recortan a 6 líneas con un botón «Leer más» / «Mostrar menos», y el
detalle de la publicación muestra el texto completo. El Orientador queda en una pregunta, el contexto (fase, país y
sector, rellenado con el perfil) y un botón, sin sugerencias prefabricadas ni iconos «mágicos».

## D-028 · Rendimiento: medir con presupuestos, no con relojes
Los tests de latencia cuentan peticiones y reconstrucciones (`test/performance`), que es lo que determina la
latencia percibida y es estable en CI. Cambios que derivan de ellos: el total de no leídos ya no se pide dos veces
(la lista de conversaciones reutiliza `unreadProvider`); las ráfagas de Realtime se agrupan en una consulta
(`Debouncer`, 400 ms) para contadores, conversaciones y «marcar leído»; las URL firmadas se piden una vez aunque
varios avatares iguales las soliciten a la vez; las imágenes se decodifican al tamaño en pantalla; el
desvanecido de «Leer más» es un degradado en lugar de un `ShaderMask`. La fluidez real se mide en un móvil en modo
profile (`scripts/perf-app.sh`, `integration_test/`).

## D-029 · Concurrencia: lo que no puede depender del orden de llegada
Pruebas con decenas de conexiones reales (`supabase/stress/concurrency.py`). Reglas que salen de ellas:
- **Id de mensaje = UUID v7 con fecha no futura** (±5 min de reloj). Ordena la conversación y los no leídos; un id
  aleatorio o del futuro quedaba «siempre el último». Se admiten ids antiguos: reintentos de mensajes escritos sin
  cobertura.
- **Lo que avanza no retrocede:** el «último mensaje» de la conversación y el puntero de leído del remitente solo
  avanzan. Un mensaje que llega tarde cuenta como no leído para el destinatario (para él es nuevo).
- **`mark_read` bloquea su fila antes de contar.** Antes, un envío simultáneo podía sumar +1 y el recuento lo pisaba
  (un mensaje sin aviso).
- **Objetos que desaparecen:** seguir, escribir, recomendar, comentar, compartir o unirse a algo que otro borra en
  ese instante devolvía la violación de clave ajena en crudo. Ahora se bloquea (`FOR KEY SHARE`) y responde
  «no encontrado» (P0002). La app también traduce 23503 a «no encontrado».
- **Orden de bloqueo único** (socio → conversación → mensajes) en `send_message` y `delete_my_account`.
- **Notificaciones agrupadas con `INSERT … ON CONFLICT`**: atómico, sin depender de bloqueos indirectos.

## D-030 · Mantenimiento de particiones sin cortar envíos
`ensure_partitions` crea las particiones fuera de línea, mueve las filas que hubieran caído en la partición por
defecto y las adjunta. Pide todos los bloqueos al principio con `lock_timeout` de 100 ms (menor que
`deadlock_timeout`): si choca con envíos en curso, cede el mantenimiento y reintenta; nunca aborta un mensaje.

## D-031 · RLS y funciones `SECURITY DEFINER` por rendimiento
Con RLS activo, Postgres no usa índices con operadores no «leakproof» (PostGIS `&&`/`<->`, `LIKE` de trigramas).
`alumni_near`, `map_clusters` y `search_directory` pasan a `SECURITY DEFINER`: exigen socio activo
(`require_member`) y aplican ellas mismas los filtros (socio activo, visibilidad, bloqueos). Tests en
`080_concurrency_rules`. La política de lectura de posts se reescribe como expresión con subconsultas iniciales
(misma regla que `feed.can_view`, evaluada una vez por consulta en vez de por fila).

## D-032 · Agregados en caché para vistas globales
Mapa a zoom ≤ 6 y cifras de la comunidad salen de agregados que refresca pg_cron cada 10 min. Si la caché no
existe o tiene más de 15 min, se calcula en vivo (también tras un `db reset`). Una celda con una sola persona se
comprueba en vivo antes de mostrarla. Coste: un socio nuevo tarda hasta 10 min en aparecer en la vista mundial.
Las sugerencias puntúan solo candidatos sacados por índice (amigos de amigos y los 300 más seguidos de cada grupo).

## D-033 · Directorio: solo se busca por lo que todos pueden ver
La columna de búsqueda incluía empresa, cargo y ciudad aunque el socio los ocultara: se le encontraba por el dato
oculto. Ahora solo indexa los campos visibles para todos los socios. Las bajas ya no aparecen en el directorio,
el mapa ni «cerca de ti».

## D-034 · Avisos push: vaciar la cola, en paralelo y sin reenvíos
`push-dispatcher` procesaba como mucho 200 eventos por minuto, de uno en uno, y un fallo en un lote hacía reenviar
todo el lote. Ahora vacía la cola por lotes dentro de 45 s (el cron es cada minuto y la visibilidad en cola es de
120 s: no se solapan), envía con 16 conexiones a FCM, aísla los fallos por token, descarta tras 5 lecturas un
mensaje que falla siempre y pide el token OAuth de FCM una sola vez aunque haya envíos simultáneos.

## D-035 · Promoción en curso calculada
La promoción en curso es `año − 1975` (2026 → 51ª) en la base de datos (`profiles.current_promocion()`) y en la
app (`currentPromocion()`); la app usa el valor que envía el servidor en `community_stats`. Si cambia el
calendario se fija sin desplegar con la clave `promociones.actual` de `config.app_config`. Quien se da de alta en
la promoción en curso sin fase en el IdP empieza en Fase 0. El logotipo ya no lleva el sello del 50 aniversario.

## D-036 · Orientador sin texto libre
El Orientador solo pide fase, país y sector (rellenos con el perfil). La Edge Function ya admitía la consulta
vacía y genera la pregunta a partir del contexto.

## D-037 · Beta abierta con email y contraseña
Para tener más probadores, la beta (entorno staging) permite crear cuenta con correo y contraseña sin ser socio.
- **Backend.** `config.app_config['access.mode']` = `open_beta` admite el proveedor `email` en el hook de alta. El
  alta crea un socio con `identity.members.origen = 'beta'`; con `alumni` el registro se cierra. El flujo OIDC de
  socios no cambia.
- **App.** `AUTH_MODE=password` muestra la portada beta, el registro, el acceso, la recuperación y la contraseña
  nueva.
- **Promoción.** 0 = sin promoción. Las cuentas beta la declaran; los socios la traen del IdP.
- **Despliegue.** `scripts/deploy/configure_supabase.py` deja el proyecto configurado por la Management API (Auth,
  API, Vault, modo, secretos) y `smoke_test.py` lo comprueba.
- **Distribución.** Android por Firebase App Distribution e iOS por TestFlight (`release-beta.yml`).

Guía: `docs/beta.md`.

## D-038 · Beta inicial: solo Android, planes gratuitos y prueba de carga por la API pública
- **Alcance.** La primera beta es solo Android (Firebase App Distribution). El job de iOS de `release-beta.yml`
  queda preparado pero solo se ejecuta con la variable de repositorio `IOS_BETA_ENABLED=true`.
- **Coste cero.** Supabase en plan gratuito (las funciones que usamos, incluidos los hooks de Auth y el SMTP
  propio, están incluidas). Riesgos asumidos: pausa tras 7 días sin actividad (lo evita `keepalive.yml`) y sin
  copias automáticas. Se pasa a Pro cuando la beta tenga uso real o al abrirla a socios.
- **Correo.** SMTP de Mailrelay, que ICEX Alumni ya paga: mismo dominio remitente que los boletines.
- **Prueba de carga.** `scripts/load/carga.py` (Python + aiohttp, sin binarios externos) entra por Auth, PostgREST y
  Realtime como la app, en escalones de usuarios simultáneos, contra un proyecto aparte («carga»), nunca contra el
  de la beta. Complementa a `supabase/stress/`, que mide la base de datos directamente. Lo previsible es que el
  primer límite del plan gratuito sean las 200 conexiones simultáneas de Realtime.
- **Borrado de cuenta.** La prueba de carga destapó que, si los dos participantes borraban su cuenta, quedaba la
  conversación vacía. `20261126000100` la borra al irse el último miembro.

## D-039 · Arranque en frío, pruebas en móviles reales y demo
- **Arranque en frío.** En la beta, quien llega no sigue a nadie y suele tener el perfil vacío. `api.suggestions`
  completa con las personas más seguidas cuando no hay coincidencias (antes devolvía 0), y la promoción 0 ya no
  cuenta como coincidencia. `api.community_highlights` rellena un feed vacío o corto con lo más interesante de los
  últimos 30 días, solo de autores que aceptan aparecer en sugerencias y con posts para todos los socios. Su coste
  está acotado: puntúa los 300 posts más recientes. Con mucho volumen, «destacado» significa «de las últimas
  horas», y se acepta. «Completa tu perfil» se calcula en la app con los datos de `me()`, sin tocar el backend.
- **Móviles reales.** El CI compila el APK de release en cada PR. Firebase Test Lab (cupo gratuito) ejecuta
  `integration_test` contra staging antes de cada envío a los probadores, más un Robo test sobre el APK de
  release. No se usa un emulador en el CI: es más lento, menos fiel y no detecta problemas de fabricante.
- **Demo.** Comunidad ficticia (`scripts/demo/seed_demo.py`) creada a través de las funciones `api.*` con la
  identidad de cada usuario (como la app, sin inicios de sesión ni límites de Auth), en el proyecto de pruebas y
  con aviso de «perfiles ficticios» en la app.

## D-040 · Pasatiempos diarios y avisos de toda interacción
- **Juegos propios.** Sedes (lógica de colocación por regiones), Crucigrama, Sudoku, ¿Qué mercado es? (adivinar el
  país con pistas), Memoria (bandera y país con su capital) y Serpiente. Sedes, Mercado y Memoria, y parte de los
  crucigramas, tienen temática de internacionalización. Nombres, reglas visibles y diseño son propios.
- **Un puzzle al día para todos**, decidido en el servidor (día de Madrid). El banco se genera con un script
  determinista y se transforma cada día (simetrías, permutaciones) para durar meses sin repetirse. Sudoku y Sedes
  tienen solución única comprobada al generarlos.
- **Sin trampas fáciles.** La solución no se envía a la app hasta haber jugado. El servidor valida el resultado y
  calcula la puntuación; la app la calcula igual solo para mostrarla al instante o sin conexión.
- **Social sin molestar.** Ranking solo con la gente que sigues (se puede salir de él), retos (con límite diario)
  y compartir el resultado en el feed sin desvelar la solución. Las misiones semanales (dos de red y una de juegos)
  son opcionales, se pueden ocultar y nunca envían avisos. En Inicio hay una tira de una fila tras la primera
  publicación, que se oculta con un toque. No hay comentarios por puzzle: no tendrían moderación.
- **Avisos de toda interacción.** Nuevos tipos de notificación (compartido, reto, resultado del reto, inscripción
  en tu evento, plaza en lista de espera, nuevo miembro de tu club) y aviso dentro de la app, que se puede apagar
  en Ajustes. Push de retos con su propia preferencia (`push_juegos`).
- **Operación.** `games.enabled` en `config.app_config` oculta un juego sin publicar versión. El número del
  pasatiempo cuenta desde el 1/12/2026.

## D-041 · Menciones, enlaces para compartir, guardados y contacto
- **Push de mensajes siempre.** Antes no se enviaba push a quien tenía el heartbeat de presencia reciente (< 90 s).
  En iOS la app pasa a segundo plano sin avisar de que se va, así que el aviso se perdía. Ahora se envía siempre,
  agrupado por conversación (`collapse_key`). Con la app en primer plano, iOS y Android no muestran el aviso
  (no se activan las opciones de presentación en primer plano), así que no se duplica con lo que llega por Realtime.
- **Marcado de menciones en el texto.** `@[Nombre](u:<uuid>)` y `@[Club](c:<uuid>)`. El nombre queda fijado al
  publicar y el id sirve para abrir el perfil o el club. Un trigger guarda las menciones en `feed.post_mentions`
  (máximo 20, solo socios y clubs activos) y avisa solo a quien puede ver la publicación.
- **Enlaces públicos sin datos privados.** `https://atlas.icex-alumni.com/p|c|u/...` lo sirve la Edge Function
  `share` detrás de un proxy en el dominio propio (Supabase no sirve HTML en su dominio y Universal Links necesita
  `/.well-known` en la raíz). La vista previa solo muestra lo que cualquier socio podría ver: de una publicación de
  un club, oculta o de un socio inactivo, solo el tipo. Las páginas llevan `noindex`.
- **Contacto con visibilidad por campo.** `profiles.contacts` es privada (RLS del dueño) y se sirve con
  `profiles.contact_json`, que aplica la visibilidad de `privacy`. Por defecto email y teléfono solo para seguidores.
- **Guardados privados.** `feed.saved_posts` solo la ve su dueño; si la publicación deja de ser visible, desaparece
  de la lista.

## D-042 · Push con el token de registro de FCM, no con el ID de instalación
- firebase_messaging 17 recomienda `register()` y `onRegistered`, que entregan el ID de instalación (FID). Enviar
  a un FID con `message.token` de la API HTTP v1 responde `UNREGISTERED` en Android (flutterfire#19017), y el
  repartidor lo daba por caducado y lo borraba: no llegaba ningún aviso. La app registra el token de FCM
  (`getToken` y `onTokenRefresh`, marcados como obsoletos pero soportados), el destino que FCM documenta para
  `message.token`. Se revisará cuando FCM documente el envío a FID en la API HTTP v1.
- Solo se borran tokens con 404 / `UNREGISTERED`, o `INVALID_ARGUMENT` que se refiera al token. Antes cualquier
  `INVALID_ARGUMENT` (p. ej. un dato mal formado) borraba los tokens de todo el lote.
- Los mensajes privados avisan aunque el destinatario figure «en línea» (ver D-041):
  en iOS el aviso de salida de la app se perdía.


## D-043 · Rework de avisos: red, hilos, eventos, diagnóstico y respuestas en el chat
- Avisos nuevos, al estilo de LinkedIn: publicaciones de quien sigues (`publicacion_red`) y de tus clubs
  (`club_publicacion`), menciones en comentarios, respuestas en hilos donde comentaste (`respuesta`), eventos
  nuevos de tus clubs y recordatorio de los eventos a los que vas (`evento_recordatorio`, cada hora, una vez).
  Preferencia nueva `push_red` para silenciar el push de publicaciones sin perderlas en la campana.
- Reparto de publicaciones fuera de la transacción de publicar: el trigger encola `{broadcast: 'post'}` y el
  repartidor llama a `api.svc_expand_post`, como las novedades oficiales. Se agrupa por autor mientras no se lea
  (un autor que publica tres veces seguidas avisa una), y quien ya recibió una mención no recibe además el aviso.
- Diagnóstico de verdad: cada envío queda en `notifications.push_deliveries` (7 días) con el error exacto del
  proveedor. «Probar notificaciones» (Ajustes › Notificaciones) comprueba permiso y token, manda un aviso de
  prueba y dice qué pasó: llegó al móvil, FCM lo aceptó, FCM lo rechazó y por qué, el servidor está en modo
  simulación, o el repartidor no corre (cola atascada o 401 al llamarlo). `deploy-backend` imprime el mismo
  diagnóstico de todo el entorno (`scripts/deploy/push_diagnostico.py`).
- Prueba de punta a punta (`supabase/functions/tests_db/`) en CI: socios reales hacen cada acción contra la base
  de datos y el repartidor real entrega a un emisor que graba; comprueba a quién llega cada aviso, texto y ruta.
- Respuestas en el chat: el mensaje guarda una copia de lo citado (`respuesta_a`, `respuesta_cuerpo`,
  `respuesta_remitente_id`), porque la tabla está particionada por id y así la cita se pinta sin otra consulta.
  `send_message` solo acepta citar mensajes de la misma conversación. La base local de la app pasa a la
  versión 2 (columna `respuesta` en la cola y en la caché).

## D-044 · Secreto propio para las llamadas del cron a las Edge Functions
- En staging, las 418 llamadas por hora del cron a las funciones recibían 401: la clave de servicio que el
  despliegue guarda en Vault (la clásica, de `/api-keys`) no era la que Supabase inyecta en las funciones como
  `SUPABASE_SERVICE_ROLE_KEY`. El repartidor de push no llegó a correr nunca y la cola acumulaba días.
- Ahora cada despliegue genera `SERVICE_CALL_SECRET`, lo guarda en los secretos de las funciones y en Vault
  (`service_call_secret`), y `util.invoke_edge_function` lo manda en `x-service-secret`. `isServiceCall` lo
  acepta (comparación en tiempo constante) y sigue aceptando la clave clásica y las nuevas `sb_secret_…`.
- El repartidor descarta sin enviar los avisos con más de 6 h en la cola: tras una avería no se mandan de golpe
  avisos de hace días.

## D-045 · Beta 1.2.1: chat del Orientador y compartir fuera, apagado
- El Orientador guiado (fase, país y sector) se queda corto para casos concretos. Se añade un chat libre en la
  misma Edge Function (`modo: "chat"`): comparte la cuota diaria, el contexto de alumni por embeddings y el
  respaldo al proveedor `mock` si el LLM falla. La app manda las 12 últimas intervenciones (máx. 2000
  caracteres cada una) y el servidor no guarda la conversación, solo la consulta, como hasta ahora.
- Compartir fuera de la app depende del dominio de los enlaces, que aún no responde. Se apaga con
  `AppEnv.externalShare` (`EXTERNAL_SHARE`, falso por defecto) en vez de borrar el código: se ocultan las
  opciones y botones, y los enlaces entrantes se siguen abriendo. Compartir el resultado de un pasatiempo
  (texto, sin enlace) y exportar tus datos no cambian.
- «Probar notificaciones» se quita de la app una vez confirmado que los avisos llegan. Las funciones
  `api.send_test_push` y `api.push_status` se quedan en el servidor para el diagnóstico.

## D-046 · El Orientador no se hace pasar por IA
- En staging nunca se configuraron los secretos `LLM_*`. El valor por defecto era `mock`, así que el Orientador (guiado
  y chat) contestaba con unas pocas plantillas, con el aviso «generada con IA», y nada lo delataba.
- `mock` hay que pedirlo explícitamente (desarrollo y tests). Sin proveedor, o si falla, la función responde 503
  `ai_unavailable`, la app enseña el mensaje y la consulta no gasta cupo (`api.svc_orientador_release`, solo servicio).
  Sustituye al respaldo a `mock` de D-045.
- Las llamadas admiten los modelos actuales: Claude rechaza `temperature`, y los modelos que razonan devuelven el
  contenido en bloques y gastan `max_tokens` en razonar (de 600-700 a 4.000).
- El despliegue avisa si no hay IA, para si la configuración está a medias y prueba el Orientador con dos preguntas.

## D-049 · Orientador sin IA: buscar en el feed y afinar
- El socio necesita encontrar publicaciones de la comunidad, no respuestas generales. El Orientador de esta beta busca en
  el feed y ayuda a afinar con más palabras o con filtros (tipo, país, sector y fecha). Sin IA de pago, sin clave, sin
  límite diario, y nada de lo escrito se guarda ni sale de Supabase.
- La app interpreta frases sencillas con reglas (`PostSearch.parse`): «ofertas de energía en México de este mes» son cuatro
  filtros. Cada criterio se ve como una etiqueta que se puede quitar, así se corrige si entiende algo mal.
- `api.search_posts` usa la búsqueda de texto de Postgres en español, sin tildes, sobre una columna generada con índice GIN
  (`feed.posts.busqueda`). Ordena por cuánto coincide y por fecha, con cursor. Devuelve cuántas publicaciones quedarían con
  cada filtro, y la app solo propone los que reducen la lista.
- La función es `security definer` porque RLS impide usar el índice con `@@`: repite dentro las reglas de visibilidad
  (ocultas, bloqueos, solo seguidores), con tests negativos en `200_orientador_buscador`.
- Límite conocido: encuentra palabras y sus formas («oferta», «ofertas»), no significados («energía» no encuentra
  «energética»). Lo siguiente es la búsqueda por significado y, encima, la IA de pago.
- El Orientador guiado y el chat con IA (D-045, D-046) se conservan apagados tras `AppEnv.orientadorIa` (`ORIENTADOR_IA`,
  falso por defecto), como `EXTERNAL_SHARE`.
## D-047 · Todas las listas por lotes, para 1.000 socios
- El servidor ya paginaba casi todo, pero la app pedía solo la primera página de chats, comentarios, avisos y
  publicaciones de un perfil: lo demás era inalcanzable. Clubs, miembros, solicitudes y apuntados se enviaban
  enteros (un club de 1.500 miembros, 522 KB por apertura).
- **App:** `PagedNotifier` (una petición a la vez, sin repetidos, pausa de 5 s tras un fallo) y `LoadMoreOnScroll`.
  Al llegar un mensaje, la lista de chats se refresca sin perder lo ya cargado.
- **Servidor:** `list_clubs_page`, `list_club_members_page`, `list_club_requests_page` y `get_post_signups_page`, con
  cursor opaco. Las funciones antiguas siguen, con un tope de 100, para las betas ya instaladas: se pueden quitar
  cuando nadie use la 1.2.1. `get_comments` comprueba el permiso una vez y no por fila (de 512 a 8 ms con 2.000
  comentarios).
- `mention_suggestions` se llama en cada letra tras «@»: elige primero y monta solo las 8 tarjetas que salen, y mira el
  nombre en `busqueda` sin volver a normalizarlo (entre 2 y 8 veces más rápido, con los mismos resultados).
- `games.notify_result` avisa solo a quien está conectado (latido de menos de 90 s): antes, un mensaje de Realtime por
  cada persona de la red, conectada o no.
- **Medido en local** (4 núcleos, cliente y servidor en la misma máquina, así que no equivale a una instancia de
  Supabase): 1.000 usuarios a la vez, 236 peticiones/s, p95 30 ms, 0 errores y los 1.000 con tiempo real, con los
  límites de Realtime subidos a los de Pro. Con 6.000 socios en la base, todos los endpoints por debajo de 200 ms.
- **Límite conocido:** el plan gratuito corta el tiempo real en 200 conexiones. Con 30.000 socios (30 veces el
  objetivo), las sugerencias de personas pasan de 200 ms; no se optimizan hasta que haga falta.

## D-048 · Pasatiempos generados automáticamente
- Hasta ahora los pasatiempos salían de un banco cerrado (`games.bank`): 40 crucigramas y unos 50 países que
  volvían a salir iguales al acabarse, salvo que se añadieran más con una migración. Ahora se generan solos.
- **Dentro de Postgres**, en PL/pgSQL, y no en una Edge Function ni con un LLM: no depende de secretos, de la red
  ni de cuotas, y el resultado se puede demostrar correcto (solución única, cruces válidos). Un día completo
  tarda alrededor de un segundo.
- **Siete días por delante.** `games.prepare_next()` (cron `games-daily`, cada hora) crea como mucho un día por
  llamada. Si el cron se para, hay una semana de margen; si un generador falla, ese juego sale del banco antiguo,
  y `api.games_today` sigue asegurando el día de hoy. `daily_puzzles.bank_ref` no nulo indica que se usó el banco.
- **Qué puede repetirse.** Sudoku, Sedes y Serpiente son nuevos cada día. En el Crucigrama el tablero es siempre
  distinto; una palabra tarda más de un mes en volver y, si tiene varias pistas, vuelve con otra. En «¿Qué mercado
  es?» un país tarda unos seis meses y suele volver con otra combinación de pistas.
- **Ampliar es opcional.** Añadir filas a `games.palabras` o pistas a `games.paises` da más variedad, pero no hace
  falta para que siga habiendo pasatiempos. Kosovo, Israel y Palestina no se preguntan (estatus o capital en
  disputa), aunque siguen en el autocompletado.
- La dificultad sube a lo largo de la semana: Sudoku de 27 a 24 pistas, Sedes de 8×8 a 9×9 y países menos conocidos
  el fin de semana.
