# Migrar el proyecto a otra cuenta de Claude

Guía para seguir desarrollando ICEX Atlas desde otra cuenta de Claude sin perder nada. Revisada el **27/12/2026**.

**Lo importante:** la app no depende de la cuenta de Claude. El código, los despliegues, los secretos y los datos viven en
GitHub, Supabase y Firebase. Cambiar de cuenta no toca la beta ni a sus usuarios, y no hay que rotar claves ni volver a
desplegar. Lo que se queda atrás es el **contexto**: instrucciones, archivos, conversaciones y documentos del proyecto.

> Este repositorio es público. Los archivos privados del proyecto (presupuesto, propuesta, instrucciones) no están aquí:
> van en el paquete de traspaso del §2.

## 1. Elige tu caso

| De → a | Qué hacer |
|---|---|
| **Personal → otra personal** (otro correo) | No hay traspaso automático: Claude no permite mover chats entre correos ni importar una exportación en otra cuenta personal. Sigue los §2 a §5. |
| **Personal → Team o Enterprise, con el mismo correo** | Existe un traspaso oficial, pero **cierra la cuenta personal y no se puede deshacer**. Mueve la mayoría de chats, y las instrucciones, la memoria y casi todos los archivos de los proyectos. No mueve skills propias, conectores ni sesiones de Claude Code en la nube. Haz antes el §2 igualmente y lee la [guía oficial][mover]. |
| **Personal → Team o Enterprise, con otro correo** | Como el primer caso. |

La cuenta nueva necesita un plan con **Projects** (Pro, Max, Ultra, Team o Enterprise). En Pro, Max y Ultra se está
activando poco a poco: comprueba que ves *Projects → New project* en [claude.ai/code](https://claude.ai/code) **antes** de
dejar la cuenta antigua.

## 2. Antes de salir de la cuenta antigua

- [ ] **Cierra el trabajo abierto.** Fusiona o cierra las [pull requests](https://github.com/sergiopuertas/icex-atlas/pulls)
      y comprueba que ningún hilo sigue trabajando. Lo que no se haya subido a GitHub ni a los archivos del proyecto se pierde.
- [ ] **Descarga el paquete de traspaso** `icex-atlas-traspaso.zip` (proyecto → pestaña *Context* → carpeta `migracion`).
      Lleva las instrucciones del proyecto, los archivos, la propuesta de arquitectura y un resumen de lo hablado.
      Si has añadido archivos después de la fecha de su `LEEME.md`, descárgalos aparte.
- [ ] **Exporta tus datos** como archivo histórico: *Settings → Privacy → Export data*, desde la web o el escritorio.
      El enlace llega por correo, **caduca a las 24 horas** y exige tener iniciada esa misma sesión. No incluye los
      archivos que subiste ni el contenido de los artefactos. [Detalles][exportar].
- [ ] **Exporta la memoria**, si la usas: *Settings → Your Claude → Export memory*. [Detalles][memoria].
- [ ] **Documentos de Claude:** exporta desde su menú ⋯ los que hayas creado o editado después del paquete.
- [ ] **Skills propias:** descárgalas. Apunta los plugins y conectores que uses: se activan de nuevo en la otra cuenta.
- [ ] **Tareas programadas:** copia sus instrucciones si hay alguna. El *Keepalive* de Supabase **no** es una de ellas:
      corre en GitHub y no se ve afectado.

No borres nada todavía.

## 3. Montar la cuenta nueva

1. **GitHub.** Entra en [claude.ai/code](https://claude.ai/code) con la cuenta nueva y conecta la cuenta de GitHub que tiene
   permiso de escritura en `sergiopuertas/icex-atlas`. Comprueba en
   [github.com/settings/installations](https://github.com/settings/installations) que la app **Claude** tiene acceso al
   repositorio. Si vas a usar **otra** cuenta de GitHub, haz antes el §7.
2. **Proyecto.** *Projects → New project*:
   - *Name*: `ICEX Atlas`.
   - *Context*: el repositorio `sergiopuertas/icex-atlas` y los archivos descomprimidos del paquete.
   - Deja activado *Project coordinator* si aparece.
3. **Instrucciones.** *Project settings → General → Project instructions*: pega `instrucciones-proyecto.md` del paquete.
   Las reglas técnicas no hace falta copiarlas: están en [`CLAUDE.md`](../CLAUDE.md) y se cargan solas.
4. **Entorno.** *Project settings → Environment*: basta con el entorno por defecto. El actual no tiene variables, secretos
   ni script de instalación, así que no hay nada que copiar. **No pongas ahí los secretos de la app**: van en GitHub (§6).
5. **Memoria** (opcional). Actívala en los ajustes de Claude si quieres que recuerde decisiones entre hilos.

## 4. Primer mensaje

Pégalo en el proyecto nuevo. Sirve para ponerse al día y para comprobar los accesos sin cambiar nada:

```text
Este proyecto viene de otra cuenta de Claude. Lee CLAUDE.md, docs/migracion-claude.md, docs/arquitectura.md,
docs/decisiones.md y docs/beta-invitados.md, y el archivo resumen-del-proyecto.md de los archivos del proyecto.
No cambies nada todavía. Dime:
1. Qué es la app, en qué versión está y qué modo de acceso usa la beta.
2. Si puedes leer el repositorio, y qué pull requests y ejecuciones de Actions recientes ves.
3. Si la CI de main está en verde y, si no, qué falla.
4. Qué está pendiente según docs/PARADAS_HUMANAS.md y las pull requests abiertas.
```

## 5. Comprobar y cerrar la antigua

- [ ] Claude responde bien a las cuatro preguntas.
- [ ] Una tarea pequeña (por ejemplo, corregir una frase de la documentación) llega a pull request con la CI en marcha.
- [ ] Los archivos del paquete se abren en el proyecto nuevo.
- [ ] *Actions → Keepalive Supabase* sigue en verde: confirma que GitHub y Supabase no han notado el cambio.

Después, en la cuenta antigua, **archiva** el proyecto en vez de borrarlo: se puede recuperar. Espera un par de semanas
antes de borrarlo o de cerrar la cuenta, porque borrar un proyecto elimina sus hilos, su memoria y sus archivos para
siempre. No trabajes desde las dos cuentas a la vez sobre las mismas ramas.

**Volver atrás:** desarchiva el proyecto antiguo y sigue. El código es el mismo en las dos cuentas.

## 6. Dónde vive cada cosa

| Qué | Dónde | ¿Hay que moverlo? |
|---|---|---|
| Código, migraciones, documentación | GitHub `sergiopuertas/icex-atlas` | No |
| Secretos y variables de despliegue | GitHub → *Settings → Environments* (`staging`, `carga`, `production`) | No |
| Base de datos, usuarios, fotos, funciones | Supabase (`icex-atlas-staging`; `icex-atlas-carga` para pruebas) | No |
| Avisos push y reparto de la beta | Firebase | No |
| Clave de firma de Android (`.jks`) | La copia que guardaste al crearla y, en base64, los secretos de GitHub | No, pero **comprueba que tienes la copia**: GitHub no deja volver a leer un secreto y sin ella no se puede actualizar la app instalada |
| Desarrollo local | Tu ordenador (`docs/desarrollo-local.md`) | No |
| Instrucciones, archivos, hilos, memoria | Cuenta de Claude | **Sí** (§2 y §3) |
| Documentos y artefactos | Cuenta de Claude | **Sí**, exportados |
| Conexión con GitHub, conectores, skills, plugins | Cuenta de Claude | **Sí**, se conectan de nuevo |

### Configuración de la beta

Estado de `staging` según los últimos despliegues correctos (16/12/2026). Los valores solo se ven en GitHub; qué es cada
uno está en [`beta.md`](beta.md), paso 4.

| Nombre | Estado |
|---|---|
| `SUPABASE_ACCESS_TOKEN`, `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD` | Configurados |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Configurados |
| `FIREBASE_ANDROID_APP_ID`, `FIREBASE_SERVICE_ACCOUNT_JSON`, `GOOGLE_SERVICES_JSON_BASE64` | Configurados |
| `PUSH_PROVIDER`, `FCM_SERVICE_ACCOUNT_JSON` | Configurados |
| `ACCESS_MODE` (variable) | `guest_beta` |
| `LLM_PROVIDER`, `LLM_BASE_URL`, `LLM_API_KEY`, `LLM_MODEL` | **Vacíos**: el Orientador busca publicaciones sin IA (D-049). Para encender la IA, estos secretos y la variable `ORIENTADOR_IA=true`: [`beta.md`](beta.md), «IA del Orientador» |
| `EMBEDDINGS_PROVIDER` | Vacío: los alumni sugeridos salen de una búsqueda simple por palabras (`mock`) |
| `SMTP_*` | Vacíos (la beta de invitados no envía correos) |
| `PRIVACY_URL`, `FEEDBACK_URL`, `SENTRY_DSN` | Vacíos; `PRIVACY_URL` es necesaria para las tiendas |
| `WP_BASE_URL`, `WP_SYNC_TOKEN`, `ADMIN_ALLOWED_ORIGINS` | Vacíos hasta conectar WordPress y el panel |
| iOS (`APP_STORE_CONNECT_API_*`, `MATCH_*`, `APPLE_TEAM_ID`, `IOS_BETA_ENABLED`) | iOS no se ha publicado nunca desde GitHub |

La clave de IA del Orientador (`LLM_API_KEY`) es de la API de un proveedor, no de tu suscripción a Claude: cambiar de cuenta
de Claude no la afecta. Si algún día usas `LLM_PROVIDER=anthropic`, esa clave pertenece a una organización de la
[consola de Anthropic](https://platform.claude.com), que es independiente de claude.ai.

## 7. Si también cambia la cuenta de GitHub

No hace falta para cambiar de Claude. Si quieres hacerlo, de menos a más trabajo:

- **Dar acceso a otra persona o cuenta:** *Settings → Collaborators*. Es suficiente para que su Claude suba ramas y abra pull
  requests. Instalar o ampliar la app de Claude en el repositorio le corresponde a su dueño.
- **Transferir el repositorio** (por ejemplo, a una organización de la asociación): *Settings → General → Transfer
  ownership*. Antes, ten a mano los valores de todos los secretos por si hubiera que volver a crearlos. Después, revisa los
  entornos, reinstala la app de Claude y cambia `sergiopuertas` en `.github/CODEOWNERS`, `README.md`, `SECURITY.md`,
  `CHANGELOG.md` y `docs/` (`git grep sergiopuertas`).

## 8. Si algo falla

| Síntoma | Solución |
|---|---|
| No aparece *Projects* o *New project* | El plan no lo incluye o aún no está activado en tu cuenta. En Team o Enterprise lo activa un *Owner* |
| El repositorio no sale en la lista | La app de Claude no tiene acceso: [github.com/settings/installations](https://github.com/settings/installations) → *Repository access* |
| Claude lee el repositorio, pero no puede subir ramas | La cuenta de GitHub conectada no tiene permiso de escritura (§7) |
| Claude no conoce las reglas del proyecto | El repositorio no está añadido al proyecto (*Project settings → Environment*). Los cambios solo llegan a hilos nuevos |
| Claude pide secretos de Supabase o Firebase | No se los des en el chat. Los despliegues se lanzan desde GitHub Actions, que ya los tiene |
| Un enlace `claude.ai/artifact/…` antiguo no abre | Es privado de la cuenta anterior: usa la copia del paquete |

## Fuentes

Documentación oficial consultada el 27/12/2026. Si algo no coincide con lo que ves, manda la web de Claude:
[mover una cuenta a Team o Enterprise][mover] · [exportar tus datos][exportar] · [memoria][memoria] ·
[Projects](https://code.claude.com/docs/en/claude-projects) ·
[Claude Code en la nube](https://code.claude.com/docs/en/claude-code-on-the-web)

[mover]: https://support.claude.com/en/articles/9267400-move-your-personal-claude-account-to-a-team-or-enterprise-organization
[exportar]: https://support.claude.com/en/articles/9450526-export-your-claude-data
[memoria]: https://support.claude.com/en/articles/12123587-import-and-export-your-memory-from-claude
