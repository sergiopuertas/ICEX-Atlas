# Política de seguridad

ICEX Atlas guarda datos personales de socios de ICEX Alumni, así que nos tomamos en serio cualquier fallo de
seguridad. Gracias por avisarnos de forma responsable.

## Versiones con soporte

| Versión | Soporte |
|---|---|
| Última versión publicada en las tiendas y la beta en curso | ✅ |
| Versiones anteriores de la app | ❌ (hay que actualizar) |

El backend (Supabase y Edge Functions) solo tiene una versión en producción: la que hay desplegada.

## Cómo avisar de una vulnerabilidad

**No abras una issue pública ni un pull request** con los detalles.

1. Usa el aviso privado de GitHub: pestaña **Security → Report a vulnerability**
   ([enlace directo](https://github.com/sergiopuertas/icex-atlas/security/advisories/new)).
2. Incluye, si puedes:
   - qué componente está afectado (app iOS/Android, panel admin, base de datos/RLS, Edge Function, CI);
   - pasos para reproducirlo y su impacto (qué datos se pueden leer o cambiar y de quién);
   - versión de la app o commit.

## Qué puedes esperar

| Paso | Plazo orientativo |
|---|---|
| Acuse de recibo | 3 días laborables |
| Primera valoración (gravedad y alcance) | 7 días laborables |
| Corrección de fallos críticos o altos | lo antes posible, como objetivo 30 días |

Te tendremos al tanto del avance y, si quieres, te citaremos en las notas de la versión que lo corrija.
Si el fallo afecta a datos personales, la asociación valorará si debe notificarlo a la AEPD y a las personas
afectadas, como exige el RGPD (artículos 33 y 34).

## Qué entra y qué no

Entra: la app móvil, el panel de administración, las políticas RLS y funciones del esquema `api`, las Edge
Functions, el flujo de autenticación OIDC y los workflows de CI/CD de este repositorio.

No entra: la web WordPress de ICEX Alumni ni los servicios de terceros (Supabase, Firebase, Sentry, tiendas de
aplicaciones); avisa directamente a sus responsables. Tampoco los ataques de denegación de servicio, la
ingeniería social o el spam.

## Pruebas de buena fe

Si investigas de buena fe, no accedes a más datos de los necesarios para demostrar el fallo, no los guardas ni
los compartes y nos das un plazo razonable para corregirlo antes de publicarlo, no emprenderemos acciones contra
ti. Usa tu propio entorno local (`supabase start`, ver el README) en lugar de producción siempre que puedas.

## Medidas que ya aplica el proyecto

- RLS en todas las tablas y solo el esquema `api` expuesto (lo comprueban los tests pgTAP).
- La clave `service_role` nunca está en la app ni en el panel.
- Búsqueda de secretos con gitleaks en cada PR y protección de push de secretos de GitHub.
- Actualizaciones de dependencias con Dependabot.
