## Qué cambia y por qué

<!-- Resume el cambio y enlaza la issue si la hay (p. ej. «Cierra #12»). -->

## Tipo de cambio

- [ ] Corrección de un fallo
- [ ] Nueva función
- [ ] Cambio de esquema o de RLS (migración en `supabase/migrations/`)
- [ ] Edge Function
- [ ] CI, despliegue o configuración
- [ ] Documentación

## Cómo se ha probado

<!-- Qué has ejecutado y en qué dispositivo o emulador. Añade capturas si cambia la interfaz. -->

## Comprobaciones

- [ ] `flutter analyze --fatal-infos` y `flutter test` pasan en `app/` (y en `admin/` si se toca)
- [ ] Si cambia la base de datos: hay migración nueva (no se editan las ya aplicadas) y `supabase test db` pasa
- [ ] Las tablas nuevas tienen RLS y tests pgTAP positivos y negativos
- [ ] Si cambia el código generado (`*.g.dart`, Drift, Riverpod), se ha regenerado con `build_runner`
- [ ] No hay secretos, claves ni datos personales reales en el código, los logs ni las capturas
- [ ] Textos nuevos traducidos en los `.arb` y accesibles (contraste, tamaño, lector de pantalla)
- [ ] `CHANGELOG.md` y la documentación de `docs/` están al día si hacía falta
