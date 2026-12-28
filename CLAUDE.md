# ICEX Atlas: guía para Claude

Red social profesional privada de ICEX Alumni para iOS y Android. Flutter + Supabase. Habla y documenta en español.
Este fichero lo lee Claude al empezar cada sesión en el repositorio, sea cual sea la cuenta. Es un índice: el detalle
está en `docs/`.

## Dónde mirar

| Necesitas… | Fichero |
|---|---|
| Arquitectura, módulos y flujos | `docs/arquitectura.md` |
| Por qué algo es como es (D-001…) | `docs/decisiones.md` (léelo antes de cambiar un diseño) |
| Arrancar en local, tests y problemas frecuentes | `docs/desarrollo-local.md` |
| Beta actual (invitados, sin cuenta) y cómo publicarla | `docs/beta-invitados.md` |
| Secretos, variables y entornos de GitHub | `docs/beta.md` y `docs/migracion-claude.md` §6 |
| Producción, claves, copias e incidencias | `docs/runbook.md` |
| Lo que solo puede hacer una persona | `docs/PARADAS_HUMANAS.md` |
| Mover el proyecto a otra cuenta de Claude | `docs/migracion-claude.md` |

## Reglas que no se negocian

- **Base de datos:** todo cambio es una migración nueva en `supabase/migrations/`. Nunca edites una ya fusionada ni toques
  el esquema en el panel. Las tablas nuevas llevan RLS y tests pgTAP positivos y negativos.
- **API:** la app solo usa el esquema `api`. `security definer` solo si es imprescindible y con `search_path = ''`.
- **Listas:** por cursor (keyset), nunca con `offset`.
- **Secretos:** el repositorio es **público**. Nada de claves, datos personales ni refs de proyectos en código, docs, logs o
  PR. La clave `service_role` nunca va en la app ni en el panel.
- **Entornos:** `guest_beta` nunca en producción. La carga y la demo van solo contra el entorno `carga`.
- **Dependencias:** estables y con soporte a largo plazo. Flutter está fijado en `.fvmrc` (3.47.9) y la CLI de Supabase en
  los flujos de GitHub (3.6.0).
- **Código generado** (`*.g.dart`): se regenera con `build_runner`, no se edita a mano.
- **Decisiones:** si cambias un diseño, añade una entrada D-0xx a `docs/decisiones.md`. Los cambios visibles van a
  `CHANGELOG.md`.

## Comprobaciones antes de dar algo por hecho

```bash
(cd app && flutter pub get && dart run build_runner build -d && flutter analyze --fatal-infos && flutter test)
(cd admin && flutter pub get && flutter analyze --fatal-infos && flutter test)      # si tocas admin/
(cd supabase/functions && deno lint && deno check --no-lock */index.ts tests/*.ts \
  && deno test --no-lock --allow-env --allow-net --allow-read=. tests/)
supabase start && supabase db reset && supabase test db                             # si tocas supabase/
```

La CI (`.github/workflows/ci.yml`) repite esto y añade E2E, rendimiento, concurrencia, APK de release y gitleaks. En una
sesión en la nube, Flutter, Deno y la CLI de Supabase pueden no estar instalados: instala las versiones fijadas o di
claramente qué no has podido ejecutar.

## Cómo se trabaja

- Una rama por tarea desde `main` y una pull request con la plantilla del repositorio. Fusiona el dueño del repositorio.
- Desplegar es manual, en GitHub Actions: *Deploy backend* (si cambian migraciones o funciones) y después *Release beta*.
- Pide permiso antes de borrar datos, desplegar, tocar producción o publicar en tiendas.
