# Beta de invitados (sin autenticación)

Versión para **probar la app sin cuentas**: no hay registro, ni correo, ni contraseña, ni acceso de socios. La
persona abre la app, escribe su nombre y entra. No hace falta Mailrelay (SMTP) ni el IdP de WordPress.
Es **el mismo código para iOS y Android**; el modo se elige al compilar y en el backend.

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| App (`AUTH_MODE=guest`) | La portada solo pide el nombre y llama a `signInAnonymously` de Supabase Auth. `AppEnv.guestAuth` **lo ignora en un build de producción** (`APP_ENV=production`), aunque se pase el define. |
| Backend (`access.mode = guest_beta`) | El hook `identity.before_user_created` solo deja pasar sesiones anónimas en este modo, y el trigger las da de alta como socio de origen `beta` (migración `20261212000400_guest_beta_access.sql`). En `alumni` y `open_beta` se rechazan (`guest_access_closed`). |
| Despliegue | `configure_supabase.py` activa la sesión anónima solo con `ACCESS_MODE=guest_beta` y **se niega a aplicarlo en producción**. *Release beta* y *Device test* compilan con `AUTH_MODE=guest` cuando el entorno tiene `ACCESS_MODE=guest_beta`: una sola variable gobierna app y backend. |

Qué sigue igual: cada invitado es un usuario `authenticated` con su propio token, así que RLS, bloqueos, denuncias,
exportación y borrado de cuenta funcionan como para cualquier socio.

Aislamiento y datos:
- La beta va **solo contra el proyecto `icex-atlas-staging`**, nunca contra producción. Allí no hay datos de socios
  reales: solo lo que publiquen los probadores (y, si las hubo, las cuentas de la beta con email, que siguen
  pudiendo entrar).
- Cualquiera con la app instalada puede entrar. Por eso: distribución solo por invitación (TestFlight / Firebase /
  Play interno), límite de 30 sesiones anónimas por hora e IP (`ANONYMOUS_RATE_LIMIT_PER_HOUR`) y un aviso en la
  portada para no publicar datos personales ni confidenciales.
- El perfil vive en el móvil: si el probador cierra sesión (la app avisa antes) o desinstala, no puede volver a él.
- Al terminar la beta: `ACCESS_MODE=open_beta` o `alumni` y *Deploy backend → staging*. Las entradas nuevas quedan
  cerradas. Los invitados se distinguen en `auth.users.is_anonymous = true` por si se quieren borrar.

## Probarlo en local

```bash
AUTH_MODE=guest ./scripts/start-local.sh
```
`setup-local.sh` pone `access.mode = guest_beta` en la base local y `config.toml` ya permite sesiones anónimas
(solo en local; el hook las sigue filtrando).

Sin la comunidad de demostración (base vacía, como la beta recién publicada):

```bash
VACIA=1 ./scripts/start-local.sh
```
Borra los datos locales, aplica las migraciones sin `seed.sql`, entra como invitado y quita el aviso de «datos
ficticios». Para volver a la demo: `supabase db reset && ./scripts/start-local.sh`.

En un **móvil Android enchufado por USB** (depuración USB activada, sin emulador abierto) el script usa el móvil:
redirige los puertos con `adb reverse` y lanza la app en él. El login de ICEX Alumni de pruebas no funciona en un
móvil real (necesita root); los modos invitado (`AUTH_MODE=guest` o `VACIA=1`) y email sí. Con varios dispositivos,
elige uno con `FLUTTER_DEVICE=<id de adb devices>`.

## Publicarla, paso a paso

Se reutiliza todo lo de `docs/beta.md` (proyecto de staging, firma, Firebase, flujos de GitHub). Lo que cambia está
marcado con **(nuevo)**. Lo que se puede saltar está marcado con *(no hace falta)*.

### 1. Backend (una vez, ≈ 15 min)
1. Proyecto gratuito de Supabase `icex-atlas-staging` en la UE y entorno `staging` en GitHub con
   `SUPABASE_ACCESS_TOKEN`, `SUPABASE_PROJECT_REF` y `SUPABASE_DB_PASSWORD` (`docs/beta.md`, pasos 1 y 4).
2. **(nuevo)** En *Settings → Environments → staging → Variables*, crea `ACCESS_MODE = guest_beta`.
3. *(no hace falta)* Secretos `SMTP_*` de Mailrelay.
4. Recomendado: `PRIVACY_URL` (las tiendas la piden) y `FEEDBACK_URL` (formulario de comentarios).
5. *Actions → Deploy backend → staging*. La prueba de humo entra como invitado, publica, comprueba permisos y se borra.
   Debe acabar en verde con «Auth: entrada sin cuenta (sesión anónima) activa».

### 2. Android
Opción A, **Firebase App Distribution** (lo más rápido, gratis, sin revisión):
1. Firma: `./scripts/release/android-keystore.sh` y los cuatro secretos `ANDROID_KEY*` (guarda el `.jks`).
2. Proyecto Firebase con la app Android `es.icexalumni.atlas`, grupo de probadores `beta` y cuenta de servicio con
   el rol *Firebase App Distribution Admin* → `FIREBASE_ANDROID_APP_ID` y `FIREBASE_SERVICE_ACCOUNT_JSON`.
3. *Actions → Release beta → android* (o `both`). Los probadores reciben un correo con el enlace. Tienen que
   permitir «instalar apps de origen desconocido».

Opción B, **Google Play, prueba interna** (se instala desde Play, sin «origen desconocido»):
1. Cuenta de Google Play Console (25 USD, una vez) y la app con el paquete `es.icexalumni.atlas`.
2. *Pruebas → Prueba interna*: crea la lista de probadores (hasta 100 correos de Google) y copia el enlace de
   participación.
3. La primera subida es a mano: compila el AAB (`cd app && flutter build appbundle --release
   --dart-define-from-file=env/staging.json`, tras generar `env/staging.json` con
   `AUTH_MODE=guest python3 ../scripts/deploy/app_env.py staging`) y súbelo en *Prueba interna → Crear versión*.
   Activa *Play App Signing*.
4. Rellena lo mínimo que pide Play para la pista interna: *Seguridad de los datos*, política de privacidad y
   *Acceso a la app* → «Toda la funcionalidad está disponible sin acceso especial» (ya no hace falta cuenta de prueba).
5. Las siguientes versiones: `APP_ENV=staging bundle exec fastlane android internal` (con `PLAY_JSON_KEY_BASE64`
   y la firma configuradas; **sin** `APP_ENV=staging` compilaría la de producción), o súbelas a mano.
   Ojo: con una cuenta **personal** nueva, para salir a producción Google exige antes 14 días de prueba cerrada con
   al menos 12 probadores; con cuenta de **organización** no.

### 3. iPhone (TestFlight)
1. Apple Developer Program (99 USD al año) y la app `es.icexalumni.atlas` en App Store Connect.
2. Secretos `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`,
   `APP_STORE_CONNECT_API_KEY_CONTENT` (el `.p8` en base64) y `APPLE_TEAM_ID`. Repositorio privado para
   `match` (`MATCH_GIT_URL`), y una vez desde un Mac `cd app && bundle exec fastlane match appstore`
   (`MATCH_PASSWORD`).
3. Variable de repositorio `IOS_BETA_ENABLED = true`.
4. *Actions → Release beta → ios* (o `both`). El build llega a TestFlight en 10–30 min.
5. Probadores:
   - **Internos** (hasta 100 personas que sean usuarios de vuestro App Store Connect): sin revisión, en cuanto
     se procesa el build.
   - **Externos** (hasta 10.000, por correo o con **enlace público**): crea el grupo «Beta», pon su nombre en
     la variable `TESTFLIGHT_GROUPS` y el correo de comentarios en `BETA_FEEDBACK_EMAIL`. La primera versión pasa
     la *Beta App Review* de Apple (normalmente 24–48 h). En *Test Information* indica que **no hace falta
     iniciar sesión**: basta con escribir un nombre.
6. Los probadores instalan la app **TestFlight**, abren la invitación o el enlace, y reciben las versiones nuevas
   automáticamente.

### 4. Cada versión nueva
Fusiona en la rama → *Deploy backend → staging* (solo si hay migraciones o funciones nuevas) → *Release beta* con
las notas. Antes de enviarla, *Release beta* la prueba en móviles reales (Firebase Test Lab) entrando como
invitado y borrando el perfil de prueba al terminar.

## Cuenta de la asociación (novedades)

Las novedades de la asociación las publica una cuenta con rol `admin`. Desde esa cuenta, el
botón de publicar abre directamente «Comunicado de la asociación» (título + texto + foto): la
publicación sale en el Inicio de todo el mundo y en Novedades.

1. En el móvil que vaya a usar la asociación, entra en la beta con el nombre `ICEX Alumni`.
2. En Supabase → SQL Editor, ejecuta:

   ```sql
   update identity.members set role = 'admin'
    where user_id = (select user_id from profiles.profiles
                      where nombre = 'ICEX Alumni' order by created_at desc limit 1);
   ```
3. Cierra la app del todo y vuelve a abrirla (el rol se lee al arrancar).

Ojo: en la beta de invitados la cuenta vive en ese móvil; si se cierra sesión no se puede
recuperar y habría que repetir el paso 2 con la nueva.

## Qué queda fuera
- **Captcha** en la entrada de invitados. Supabase recomienda Turnstile o hCaptcha con sesiones anónimas. Con
  distribución solo por invitación el límite por IP basta; si se abriera el enlace públicamente, conviene activarlo.
- **Convertir un invitado en cuenta** (vincular un email o la cuenta de socio a la sesión anónima). Supabase lo
  permite (`linkIdentity` / `updateUser`), pero no hace falta para la beta.
