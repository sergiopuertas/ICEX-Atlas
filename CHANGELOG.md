# Changelog

Cambios relevantes de ICEX Atlas. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/)
y las versiones, [Versionado Semántico](https://semver.org/lang/es/). La versión de la app es la de
`app/pubspec.yaml`.

## [Sin publicar]

### Añadido
- **Orientador:** recomienda publicaciones de la comunidad. Escribes lo que necesitas («ofertas de energía en México») y
  afinas con más palabras o con filtros de tipo, país, sector y fecha. No usa IA ni tiene límite diario.
- Flujo *Vaciar beta*: inventario y vaciado de un entorno de beta para empezar otra con usuarios nuevos.

### Corregido
- **Orientador:** respondía siempre con las mismas plantillas porque el servidor no tenía ninguna IA configurada. La
  orientación guiada y el chat con IA quedan apagados (`ORIENTADOR_IA`) hasta contratar un proveedor. Cuando se enciendan,
  si la IA falla lo dirán y la consulta no gastará el límite diario.
### Cambiado
- **Pasatiempos automáticos:** cada día se generan tableros nuevos en el servidor, con una semana de antelación.
  Ya no hay una lista cerrada de niveles que ampliar. «¿Qué mercado es?» y Memoria pasan a usar casi todos los
  países del mundo y el Crucigrama, unas 600 palabras.
- **Listas por lotes:** chats, comentarios, avisos, publicaciones de un perfil, clubs, miembros, solicitudes y
  apuntados se cargan de 30 en 30 (o menos) al bajar, como ya hacían el feed y la red.
- El resultado de un pasatiempo solo se difunde en directo a quien tiene la app abierta.

### Corregido
- Solo se podía llegar a los 30 primeros chats, los 30 comentarios más antiguos, los 30 últimos avisos y las 20
  últimas publicaciones de un perfil.
- Tras mucho tiempo sin abrir un chat con más de 50 mensajes nuevos, quedaba un hueco en la conversación.
- El historial de tareas programadas de la base de datos crecía sin límite: ahora se guardan 3 días.

## [1.2.1-beta] - 2026-12-16

### Añadido
- **Chat con el Orientador:** además de la orientación guiada, una conversación libre con la IA para casos
  concretos. Usa el contexto del perfil (fase, país y sector), sugiere alumni con quienes hablar y comparte el
  límite diario de consultas.
- **Compartir con enlace** (oculto en esta beta, ver «Cambiado»): publicaciones, clubes y perfiles se
  comparten como enlace con vista previa que abre la app si está instalada (Universal Links y App Links).
- **Menciones:** escribir `@` en una publicación sugiere socios y clubs; la persona mencionada recibe un aviso.
- **Guardados:** guardar publicaciones para leerlas después (menú ⋯, Ajustes y tu perfil).
- **Contacto en el perfil:** email, teléfono, LinkedIn y web, cada uno con su visibilidad.
- «Destacado de la comunidad» se puede quitar con una X o desde Ajustes.
- **Chat:** menú con «Silenciar avisos», ver perfil, denunciar y bloquear; los mensajes recibidos se pueden
  denunciar con una pulsación larga.
- **Comentarios:** pulsación larga para copiar, borrar los tuyos o denunciar los de otras personas.
- **Avisos nuevos:** publicaciones de quien sigues y de tus clubs, menciones en comentarios, respuestas en
  publicaciones que comentaste, eventos nuevos de tus clubs y recordatorio de los eventos a los que vas.
- **Responder a un mensaje** en el chat (mantener pulsado › Responder, o deslizarlo a la derecha).
- **Menciones en comentarios:** escribir `@` sugiere socios y clubs, como al publicar.
- Licencia de código visible con todos los derechos reservados (`LICENSE`).
- Política de seguridad (`SECURITY.md`) con aviso privado de vulnerabilidades.
- Dependabot para Flutter (pub), npm, Fastlane, Docker y GitHub Actions.
- `CODEOWNERS`, plantillas de issues y de pull request, y este `CHANGELOG.md`.

### Cambiado
- **Compartir fuera de la app, oculto** mientras el dominio de los enlaces no funcione: no salen «Compartir
  fuera de la app», «Copiar enlace» ni el botón de compartir de perfiles y clubs. Compartir en la red sigue
  igual. El código se mantiene y se enciende con `EXTERNAL_SHARE=true`.
- Quitado «Probar notificaciones» de Ajustes: los avisos ya funcionan. El diagnóstico sigue disponible para
  el equipo con `scripts/deploy/push_diagnostico.py`.
- Sonidos de la app más suaves (tono de marimba, menos volumen y agudos).

### Corregido
- **Avisos push que no salían:** las llamadas del servidor al repartidor de avisos se rechazaban (claves de
  servicio distintas). Ahora usan un secreto propio que el despliegue configura a ambos lados.
- El registro del móvil para recibir avisos se reintenta si falla al abrir la app (antes se perdía).
- El servidor apunta cada envío push con su resultado: los fallos de Firebase ya no pasan desapercibidos.
- Al cambiar tu foto de perfil, ya se ve la nueva en los mensajes y publicaciones anteriores.
- Pasatiempos que no se podían terminar: si la app llevaba abierta desde otro día, el servidor rechazaba el
  resultado y el tablero se quedaba sin salida. Ahora se cargan los de hoy y la partida sigue abierta.
- **Notificaciones push que no llegaban:** la app registraba un identificador con el que FCM no entrega en
  Android, y el servidor lo borraba al primer envío. Ahora usa el token de FCM y solo se borran los tokens
  caducados. Los mensajes avisan también si la app parecía abierta.
- Un doble toque en «Seguir» ya no deja el botón distinto de lo guardado.
- Juegos, conversaciones y chats se ponen al día solos al volver a la app (y los juegos, a medianoche), sin
  tener que tocar «actualizar».

## [1.0.0-beta] - 2026-12-14

Primera beta abierta para Android, con invitados y pasatiempos.

### Añadido
- **Beta de invitados:** probar la app entrando solo con un nombre, sin autenticación.
- **Pasatiempos:** seis juegos diarios, ranking de tu red en vivo y avisos de cada interacción.
- **Eventos y ofertas** con «Me apunto», fotos del después y novedades de la asociación.
- **Clubes:** lista, creación, solicitudes de entrada y administradores.
- **Mapa** con ubicación deducida de ciudad y país, y filtro entre toda la comunidad y «Mi red».
- **Inicio** con pestañas General y Siguiendo; seguidores y siguiendo sincronizados en toda la app.
- **Perfil:** editor de foto (encuadrar, zoom, girar y enderezar) y trayectoria editable.
- **Notificaciones push** de mensajes al momento, con límite de un aviso al repartidor cada 2 s.
- Sonidos de la app e icono «atlas».
- Despliegue del backend a Supabase y de la beta a Firebase App Distribution y TestFlight.
- Pruebas en móviles reales (Firebase Test Lab), prueba de carga y demo con comunidad ficticia.

### Corregido
- Interbloqueos cuando dos personas se siguen a la vez.
- Fotos de perfil que salían giradas y botones del sistema Android que tapaban la app.

## [0.1.0] - 2026-11-24

Primera versión probada de extremo a extremo.

### Añadido
- Esquema de Supabase por módulos con RLS, API en el esquema `api`, datos semilla y tests pgTAP.
- Autenticación OIDC contra la web de ICEX Alumni, con IdP de pruebas para desarrollo local.
- Edge Functions: subida de medios, sincronización de membresías, Orientador y repartidor de avisos.
- App Flutter (Riverpod, go_router, Drift) con feed, directorio, mensajes y perfiles.
- Panel de administración web y herramientas RGPD (exportar y borrar la cuenta).
- CI/CD con Fastlane, runbook de despliegue y guía de desarrollo local.

[Sin publicar]: https://github.com/sergiopuertas/icex-atlas/compare/feature/beta-con-juegos...HEAD
[1.0.0-beta]: https://github.com/sergiopuertas/icex-atlas/pull/7
[0.1.0]: https://github.com/sergiopuertas/icex-atlas/pull/1
