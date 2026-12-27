#!/usr/bin/env python3
"""Vacía un entorno de beta para empezar otra con usuarios nuevos.

  inventario  (por defecto) cuenta lo que hay, sin datos personales y sin cambiar nada.
  vaciar      borra TODAS las cuentas (también las de administración) y lo que han generado:
              perfiles, publicaciones, chats, clubes, avisos, partidas, consultas y fotos.
              No se puede deshacer: el plan gratuito de Supabase no tiene copias de seguridad.

Se conservan el esquema, la configuración, los secretos, las tareas programadas y el contenido que
la app necesita (ciudades y países, banco de pasatiempos, pasatiempos del día y misiones).

Seguros:
  · Se niega en producción: DEPLOY_ENVIRONMENT tiene que ser staging, carga o local.
  · «vaciar» exige VACIAR_CONFIRMAR="VACIAR <entorno>".
  · Cada tabla está clasificada abajo. Si una migración añade otra, no borra nada hasta que
    alguien decida aquí si es de los usuarios o de la app.
  · La base de datos se vacía en una sola transacción: o todo o nada.
  · Se puede repetir: si falla el borrado de fotos, la siguiente ejecución lo termina.

Uso:  DEPLOY_ENVIRONMENT=staging SUPABASE_ACCESS_TOKEN=… SUPABASE_PROJECT_REF=… \\
        python3 scripts/deploy/vaciar_beta.py [inventario|vaciar]
"""

from __future__ import annotations

import sys

from supa import Project, lit, opt, request

ENTORNOS = ("staging", "carga", "local")
BUCKETS = ("avatars", "post-media")

# Lo que generan los usuarios: se vacía.
DE_USUARIOS = {
    "identity.members",
    "profiles.profiles", "profiles.experiences", "profiles.contacts",
    "profiles.map_grid", "profiles.aggregates_meta",  # cachés calculadas a partir de los perfiles
    "social.follows", "social.blocks",
    "clubs.clubs", "clubs.club_members", "clubs.events", "clubs.event_attendees", "clubs.join_requests",
    "feed.posts", "feed.comments", "feed.recommendations", "feed.feed_items", "feed.post_signups",
    "feed.post_mentions", "feed.comment_mentions", "feed.saved_posts",
    "messaging.conversations", "messaging.conversation_members", "messaging.messages",
    "notifications.notifications", "notifications.preferences", "notifications.push_tokens",
    "notifications.push_deliveries",
    "orientador.documents", "orientador.queries",
    "moderation.reports",
    "games.results", "games.players", "games.challenges", "games.mission_progress",
}
# Lo que la app necesita para funcionar: no se toca.
DE_LA_APP = {
    "config.app_config",
    "games.bank", "games.daily_puzzles", "games.missions", "games.paises", "games.palabras",
    "geo.ciudades", "geo.paises", "geo.centro_pais",
    "util.push_nudge",
}
ESQUEMAS = ("api", "identity", "profiles", "social", "clubs", "feed", "messaging", "notifications",
            "orientador", "moderation", "config", "games", "geo", "util")


def tablas(p: Project) -> set[str]:
    """Tablas de la app (las particiones cuentan como su tabla madre)."""
    esquemas = ", ".join(lit(e) for e in ESQUEMAS)
    rows = p.sql(f"""
      select n.nspname || '.' || c.relname as tabla
        from pg_class c join pg_namespace n on n.oid = c.relnamespace
       where c.relkind in ('r', 'p') and not c.relispartition and n.nspname in ({esquemas})""")
    return {r["tabla"] for r in rows}


def contar(p: Project, nombres: set[str]) -> dict[str, int]:
    if not nombres:
        return {}
    rows = p.sql(" union all ".join(f"select {lit(t)} as tabla, count(*)::int as n from {t}" for t in sorted(nombres)))
    return {r["tabla"]: r["n"] for r in rows}


def ficheros(p: Project) -> dict[str, list[str]]:
    buckets = ", ".join(lit(b) for b in BUCKETS)
    out: dict[str, list[str]] = {b: [] for b in BUCKETS}
    for r in p.sql(f"select bucket_id, name from storage.objects where bucket_id in ({buckets}) order by name"):
        out[r["bucket_id"]].append(r["name"])
    return out


def cuentas(p: Project) -> int:
    return p.sql("select count(*)::int as n from auth.users")[0]["n"]


def colas(p: Project) -> dict[str, int]:
    return {r["queue_name"]: r["queue_length"]
            for r in p.sql("select queue_name, queue_length::int as queue_length from pgmq.metrics_all()")}


def inventario(p: Project, presentes: set[str]) -> None:
    print("\n▸ Cuentas (sin nombres ni correos)")
    for r in p.sql("""
        select coalesce(m.role::text, 'sin ficha') as rol,
               case when u.is_anonymous then 'invitado' else 'con email o socio' end as tipo,
               count(*)::int as n, min(u.created_at)::date::text as primera,
               coalesce(max(u.last_sign_in_at)::date::text, '-') as ultima
          from auth.users u left join identity.members m on m.user_id = u.id
         group by 1, 2 order by 1, 2"""):
        print(f"  {r['n']:>6}  {r['rol']} · {r['tipo']} · altas desde {r['primera']} · última entrada {r['ultima']}")
    print(f"  {cuentas(p):>6}  en total")

    print("\n▸ Se vacía")
    for t, n in contar(p, presentes & DE_USUARIOS).items():
        if n:
            print(f"  {n:>6}  {t}")
    for b, nombres in ficheros(p).items():
        print(f"  {len(nombres):>6}  fotos en {b}")
    for c, n in colas(p).items():
        if n:
            print(f"  {n:>6}  pendientes en la cola {c}")

    print("\n▸ Se conserva")
    for t, n in contar(p, presentes & DE_LA_APP).items():
        print(f"  {n:>6}  {t}")


def vaciar(p: Project, presentes: set[str]) -> None:
    objetivo = ", ".join(sorted(presentes & DE_USUARIOS))
    # TRUNCATE sin CASCADE: si una tabla que se conserva apuntara a una de estas, falla en vez de vaciarla.
    # Las cuentas de Auth arrastran sus sesiones e identidades.
    p.sql(f"""
      begin;
      set local lock_timeout = '20s';
      truncate {objetivo};
      delete from auth.users;
      select pgmq.purge_queue(queue_name) from pgmq.list_queues();
      commit;""")
    print("  ✓ base de datos vaciada")

    # Los ficheros solo se pueden borrar con la API de Storage (borrar la fila dejaría el fichero).
    h = {"apikey": p.keys()["service_role"], "Authorization": f"Bearer {p.keys()['service_role']}"}
    for b, nombres in ficheros(p).items():
        for i in range(0, len(nombres), 100):
            request("DELETE", f"{p.url}/storage/v1/object/{b}", headers=h, body={"prefixes": nombres[i:i + 100]})
        print(f"  ✓ {len(nombres)} fotos borradas de {b}")


def comprobar(p: Project, presentes: set[str], antes: dict[str, int]) -> list[str]:
    fallos = [f"{t} tiene {n} filas" for t, n in contar(p, presentes & DE_USUARIOS).items()
              # El cron de agregados puede volver a escribir su única fila (con ceros) entre medias.
              if n and t != "profiles.aggregates_meta"]
    if n := cuentas(p):
        fallos.append(f"quedan {n} cuentas")
    fallos += [f"quedan {len(f)} fotos en {b}" for b, f in ficheros(p).items() if f]
    ahora = contar(p, presentes & DE_LA_APP)
    fallos += [f"{t} ha perdido filas ({antes[t]} → {ahora[t]})" for t in antes if ahora[t] < antes[t]]
    return fallos


def main() -> int:
    accion = sys.argv[1] if len(sys.argv) > 1 else "inventario"
    if accion not in ("inventario", "vaciar"):
        print(__doc__)
        return 2
    entorno = opt("DEPLOY_ENVIRONMENT")
    if entorno not in ENTORNOS:
        sys.exit(f"✗ DEPLOY_ENVIRONMENT={entorno or '(vacío)'}: solo se puede usar en {', '.join(ENTORNOS)}")
    if accion == "vaciar" and opt("VACIAR_CONFIRMAR") != f"VACIAR {entorno}":
        sys.exit(f"✗ Falta la confirmación: escribe exactamente «VACIAR {entorno}»")

    p = Project()
    if (p.ref == "local") != (entorno == "local"):
        sys.exit("✗ DEPLOY_ENVIRONMENT no corresponde al proyecto indicado")
    presentes = tablas(p)
    print(f"→ {accion} · {entorno}")
    inventario(p, presentes)

    if nuevas := sorted(presentes - DE_USUARIOS - DE_LA_APP):
        print(f"\n✗ Tablas sin clasificar en vaciar_beta.py: {', '.join(nuevas)}. No se ha borrado nada.")
        return 1
    if accion == "inventario":
        print("\nNo se ha cambiado nada.")
        return 0

    print("\n▸ Vaciado")
    antes = contar(p, presentes & DE_LA_APP)
    vaciar(p, presentes)
    if fallos := comprobar(p, presentes, antes):
        print("✗ Comprobación:\n  - " + "\n  - ".join(fallos))
        return 1
    print("✓ Entorno vacío: sin cuentas, contenido ni fotos, y con los datos de la app intactos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
