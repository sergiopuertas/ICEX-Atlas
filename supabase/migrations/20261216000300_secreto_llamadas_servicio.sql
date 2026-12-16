-- Llamadas de la base de datos (pg_cron, avisos al momento) a las Edge Functions con un secreto
-- compartido propio. Antes solo iba `Authorization: Bearer <service_role_key de Vault>` y las
-- funciones lo comparaban con SUPABASE_SERVICE_ROLE_KEY de su entorno; en el proyecto desplegado
-- no coincidían y todas las llamadas recibían 401: el repartidor de push no llegó a correr nunca.
-- Ahora el despliegue genera SERVICE_CALL_SECRET, lo guarda en Vault (service_call_secret) y en
-- los secretos de las funciones, y aquí se manda en la cabecera x-service-secret.
create or replace function util.invoke_edge_function(p_name text, p_body jsonb default '{}'::jsonb)
returns bigint language plpgsql security definer set search_path = ''
as $$
declare
  v_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url');
  v_key text := (select decrypted_secret from vault.decrypted_secrets where name = 'service_role_key');
  v_shared text := (select decrypted_secret from vault.decrypted_secrets where name = 'service_call_secret');
begin
  if v_url is null or v_key is null then
    raise log 'invoke_edge_function: faltan secretos de Vault (project_url/service_role_key)';
    return null;
  end if;
  return net.http_post(
    url := v_url || '/functions/v1/' || p_name,
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key)
               || case when v_shared is null then '{}'::jsonb else jsonb_build_object('x-service-secret', v_shared) end,
    body := p_body,
    timeout_milliseconds := 55000);
end;
$$;
revoke execute on function util.invoke_edge_function(text, jsonb) from public, authenticated, anon;

-- Al leer las colas, también cuándo entró cada aviso: el repartidor descarta los que llevan
-- horas esperando (tras una avería no hay que mandar de golpe avisos de hace días).
drop function if exists api.svc_queue_read(text, int, int);
drop function if exists notifications.dequeue(text, int, int);
create function notifications.dequeue(p_queue text, p_qty int default 50, p_vt int default 60)
returns table (msg_id bigint, read_ct int, enqueued_at timestamptz, message jsonb)
language sql security definer set search_path = ''
as $$ select r.msg_id, r.read_ct, r.enqueued_at, r.message from pgmq.read(p_queue, p_vt, p_qty) r; $$;
revoke execute on function notifications.dequeue(text, int, int) from public, authenticated, anon;
grant execute on function notifications.dequeue(text, int, int) to service_role;

create function api.svc_queue_read(p_queue text, p_qty int default 100, p_vt int default 60)
returns jsonb language plpgsql security definer set search_path = ''
as $$
begin
  perform api.svc_assert();
  if p_queue not in ('push', 'message_events', 'embeddings') then
    raise exception 'Cola desconocida' using errcode = '22023';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('msg_id', r.msg_id, 'read_ct', r.read_ct,
                    'enqueued_at', r.enqueued_at, 'message', r.message)), '[]'::jsonb)
            from notifications.dequeue(p_queue, least(p_qty, 500), p_vt) r);
end;
$$;
revoke execute on function api.svc_queue_read(text, int, int) from public, anon, authenticated;
grant execute on function api.svc_queue_read(text, int, int) to service_role;
