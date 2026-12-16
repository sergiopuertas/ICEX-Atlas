#!/usr/bin/env python3
"""Diagnóstico de los avisos push de un entorno desplegado (no cambia nada y nunca falla).

Imprime, sin datos personales:
  1. Si el cron del repartidor corre y qué responden las Edge Functions a pg_net (un 401 indica
     que la clave de Vault no coincide con la de las funciones; sin filas, que pg_net no llama).
  2. Si Vault tiene los secretos que usa el cron.
  3. Avisos pendientes en las colas y cuánto lleva esperando el más antiguo.
  4. Dispositivos registrados por plataforma.
  5. Envíos de las últimas 24 h: entregados, fallidos y los errores de FCM más repetidos
     (p. ej. SENDER_ID_MISMATCH: la app y el servidor usan proyectos de Firebase distintos).
  6. Una llamada directa al repartidor con la clave de servicio y su respuesta.

Uso:  SUPABASE_ACCESS_TOKEN=… SUPABASE_PROJECT_REF=… python3 scripts/deploy/push_diagnostico.py
"""

from __future__ import annotations

import json

from supa import Project, request


def show(title: str, rows) -> None:
    print(f"\n▸ {title}")
    if not rows:
        print("  (nada)")
        return
    for r in rows:
        print("  " + json.dumps(r, ensure_ascii=False, default=str))


def query(p: Project, title: str, sql: str) -> None:
    try:
        show(title, p.sql(sql))
    except Exception as e:  # noqa: BLE001 — diagnóstico: se informa y se sigue
        print(f"\n▸ {title}\n  ✗ {e}")


def main() -> int:
    p = Project()
    query(p, "Cron del repartidor (últimas ejecuciones)", """
      select d.status, d.return_message, d.start_time
        from cron.job_run_details d join cron.job j on j.jobid = d.jobid
       where j.jobname = 'push-dispatch' order by d.start_time desc limit 5""")
    query(p, "Respuestas de las Edge Functions a pg_net (última hora)", """
      select status_code, count(*) as llamadas, max(created) as ultima,
             max(left(coalesce(error_msg, content::text), 160)) as ejemplo
        from net._http_response where created > now() - interval '1 hour'
       group by status_code order by llamadas desc""")
    query(p, "Secretos de Vault que usa el cron", """
      select name, (decrypted_secret is not null and decrypted_secret <> '') as definido
        from vault.decrypted_secrets where name in ('project_url', 'service_role_key')""")
    query(p, "Colas pendientes", """
      select queue_name, queue_length, oldest_msg_age_sec
        from pgmq.metrics_all() where queue_name in ('push', 'message_events')""")
    query(p, "Dispositivos registrados", """
      select plataforma, count(*) as tokens, max(updated_at) as ultimo
        from notifications.push_tokens group by plataforma""")
    query(p, "Envíos de las últimas 24 h", """
      select proveedor, tipo, ok, count(*) as envios
        from notifications.push_deliveries where created_at > now() - interval '24 hours'
       group by proveedor, tipo, ok order by envios desc limit 30""")
    query(p, "Errores de FCM más repetidos (24 h)", """
      select error, count(*) as veces, max(created_at) as ultimo
        from notifications.push_deliveries
       where not ok and created_at > now() - interval '24 hours'
       group by error order by veces desc limit 10""")
    try:
        # Como la hace el cron: clave de servicio de Vault y el secreto compartido.
        rows = p.sql("select name, decrypted_secret from vault.decrypted_secrets "
                     "where name in ('service_role_key', 'service_call_secret')")
        vault = {r["name"]: r["decrypted_secret"] for r in rows or []}
        key = vault.get("service_role_key") or p.keys()["service_role"]
        headers = {"Authorization": f"Bearer {key}"}
        if vault.get("service_call_secret"):
            headers["x-service-secret"] = vault["service_call_secret"]
        else:
            print("\n  ⚠ Vault no tiene service_call_secret: el cron no podrá llamar a las funciones")
        r = request("POST", f"{p.url}/functions/v1/push-dispatcher", None, {}, headers=headers)
        show("Llamada directa al repartidor (como el cron)", [r])
    except Exception as e:  # noqa: BLE001
        print(f"\n▸ Llamada directa al repartidor\n  ✗ {e}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
