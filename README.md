# ICEX Atlas

[![CI](https://github.com/sergiopuertas/icex-atlas/actions/workflows/ci.yml/badge.svg)](https://github.com/sergiopuertas/icex-atlas/actions/workflows/ci.yml)
![Flutter 3.47.9](https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter)
![Plataformas](https://img.shields.io/badge/plataformas-iOS%20%7C%20Android-lightgrey)
[![Licencia: todos los derechos reservados](https://img.shields.io/badge/licencia-todos%20los%20derechos%20reservados-red)](LICENSE)

Red social profesional privada de **ICEX Alumni** para iOS y Android. Solo entran socios verificados con su cuenta
de la web de la asociación.

> **Código visible, no open source.** Este repositorio es público solo para consulta. No se permite modificar,
> redistribuir, desplegar ni vender el código. Ver [Licencia](#licencia).

## Qué ofrece

- **Feed** con pestañas General y Siguiendo, publicaciones y recomendaciones.
- **Directorio y mapa** de socios por ciudad, país, sector y promoción, con filtro «Mi red».
- **Mensajes** en tiempo real con notificaciones push.
- **Eventos, ofertas y clubes** con inscripción, solicitudes de entrada y administradores.
- **Pasatiempos** diarios con ranking de tu red.
- **Orientador**: dices lo que necesitas y te recomienda publicaciones de la comunidad, que puedes ir afinando.
- **Panel de administración** web, RGPD (exportar y borrar la cuenta) y moderación.

- **App:** Flutter 3.47.9 (N-1, FVM) · Riverpod · go_router · Drift · FCM · Sentry
- **Backend:** Supabase (PostgreSQL 17 con RLS, Auth OIDC, Realtime, Storage, Edge Functions, pgmq, pg_cron, PostGIS, pg_trgm, pgvector)
- **Panel admin:** Flutter web (`admin/`)

| Documento | Para qué |
|---|---|
| [`docs/desarrollo-local.md`](docs/desarrollo-local.md) | Guía para arrancar y probar en local con VS Code |
| [`docs/arquitectura.md`](docs/arquitectura.md) | Arquitectura, módulos, flujos y rendimiento medido |
| [`docs/decisiones.md`](docs/decisiones.md) | Decisiones técnicas (D-001…) y su justificación |
| [`docs/runbook.md`](docs/runbook.md) | Despliegue a producción, rotación de claves, restauración de copias |
| [`docs/beta-invitados.md`](docs/beta-invitados.md) | Beta sin autenticación (entrar solo con un nombre) y cómo publicarla en TestFlight y Google Play / Firebase |
| [`docs/PARADAS_HUMANAS.md`](docs/PARADAS_HUMANAS.md) | Lo que debe hacer una persona: cuentas, contratos, WordPress, tiendas |
| [`docs/migracion-claude.md`](docs/migracion-claude.md) | Seguir el desarrollo desde otra cuenta de Claude: qué mover, qué no y cómo comprobarlo |
| [`CLAUDE.md`](CLAUDE.md) | Reglas y comandos que lee Claude al empezar cada sesión |
| [`wordpress/README.md`](wordpress/README.md) | WordPress como proveedor OpenID Connect y endpoint de membresías |
| [`CHANGELOG.md`](CHANGELOG.md) | Historial de versiones |
| [`SECURITY.md`](SECURITY.md) | Cómo avisar de una vulnerabilidad |

## Arranque en local

Requisitos: Docker, [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started),
Flutter 3.47.9 (`fvm install`), Deno 2 y Node 22 (solo para los E2E).
Una sola vez, añade el IdP de pruebas a tu `/etc/hosts`:
`echo "127.0.0.1 idp.icex-atlas.test" | sudo tee -a /etc/hosts`.

```bash
supabase start                      # Postgres, Auth, Realtime, Storage, Edge Functions (aplica migraciones + seed)
./scripts/setup-local.sh            # IdP OIDC de pruebas, proveedor custom:icex-alumni, Vault, app/env/local.json
cd app && flutter pub get
flutter run --dart-define-from-file=env/local.json
```

Usuarios de prueba (se eligen con un botón en la pantalla del IdP simulado, sin contraseña): `ana` y `javier` (socios), `laura` (admin), `nueva` (alta nueva)
y `pedro` (**no socio**: ve la pantalla de acceso denegado). Los datos semilla son ficticios: 640 perfiles,
publicaciones, clubs y conversaciones.

> **Simulador, emulador y VS Code:** sigue [`docs/desarrollo-local.md`](docs/desarrollo-local.md). Explica cómo confiar en
> la CA de desarrollo, preparar el emulador de Android (`scripts/android-dev.sh`) y lanzar todo con F5.

Panel admin: `cd admin && flutter run -d chrome --web-port 3000 --dart-define-from-file=../app/env/local.json` (entra como `laura`).
Supabase Studio: http://127.0.0.1:54323.

## Tests

```bash
supabase test db                                    # pgTAP: RLS (positivo y negativo), API, hooks, colas
(cd supabase/functions && deno lint && deno check --no-lock */index.ts tests/*.ts && deno test --no-lock --allow-env --allow-net --allow-read=. tests/)
(cd app && flutter analyze --fatal-infos && flutter test --coverage && python3 ../scripts/coverage_layers.py coverage/lcov.info 80)
(cd scripts/e2e && npm ci && node --test)          # E2E: login OIDC → feed → publicar → seguir → mensaje en tiempo real
./scripts/perf.sh                                   # p95 de get_feed y search_directory (< 200 ms) + EXPLAIN ANALYZE
```

La CI (`.github/workflows/ci.yml`) ejecuta todo lo anterior, además de: comprobar que el esquema no difiere de las
migraciones, comprobar el código generado y el formato, y buscar secretos con gitleaks.

## Estructura

```
app/        App Flutter (lib/core, lib/features/<feature>/{domain,data,application,presentation}, lib/shared)
admin/      Panel de administración (Flutter web)
supabase/   config.toml, migrations/, functions/ (Edge Functions Deno), tests/ (pgTAP), seed.sql
docker/     IdP OIDC de pruebas (simula WordPress + endpoint de membresías)
wordpress/  Snippet de claims OIDC y endpoint de membresías para la web real
scripts/    setup local, E2E, rendimiento, cobertura por capas
docs/       arquitectura, decisiones, runbook, paradas humanas
```

## Seguridad

- La clave `service_role` **nunca** está en la app ni en el panel. Solo en secretos de Edge Functions y CI.
- No hay secretos en el repositorio. Las plantillas están en `app/env/example.json`,
  `app/env/staging.example.json` y `supabase/functions/.env.local.example`; la lista de secretos, en `docs/beta.md`.
- RLS en todas las tablas (un test lo comprueba) y solo el esquema `api` expuesto.
- Dependabot vigila las dependencias de Flutter, npm, Fastlane, Docker y GitHub Actions.
- **¿Has encontrado una vulnerabilidad?** No abras una issue: sigue [`SECURITY.md`](SECURITY.md).

## Contribuir

Los cambios entran por pull request a `main`, con la CI en verde y la revisión de quien figura en
[`CODEOWNERS`](.github/CODEOWNERS). Usa las plantillas de issue y de PR, y anota los cambios visibles en
[`CHANGELOG.md`](CHANGELOG.md). Al contribuir aceptas las condiciones del punto 4 de la [licencia](LICENSE).

## Licencia

Copyright © 2026. **Todos los derechos reservados.** El código es visible pero no libre: solo se permite verlo en
GitHub (y el fork que exigen sus términos de servicio). Modificarlo, crear obras derivadas, redistribuirlo,
desplegarlo, venderlo o explotarlo de cualquier forma requiere permiso previo por escrito. Las marcas ICEX Atlas e
ICEX Alumni no se licencian. Texto completo en [`LICENSE`](LICENSE).
