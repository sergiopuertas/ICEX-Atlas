-- =============================================================================
-- ICEX Atlas · Rework de avisos (notificaciones y push)
--
-- Avisos nuevos (además de los que ya había):
--   · publicacion_red      alguien a quien sigues publica (agrupado por autor mientras no lo leas)
--   · club_publicacion     publicación nueva en un club tuyo
--   · mencion (comentario) te mencionan en un comentario (antes solo en publicaciones)
--   · respuesta            alguien comenta en una publicación en la que tú comentaste
--   · evento               un club tuyo crea un evento
--   · evento_recordatorio  un evento al que vas empieza en menos de un día
--   · prueba               el socio se manda un aviso de prueba desde Ajustes
-- Preferencia nueva push_red («Publicaciones de tu red y tus clubs»).
--
-- Reparto de publicaciones a la red: el trigger solo encola un trabajo ({broadcast: 'post'});
-- push-dispatcher lo expande (api.svc_expand_post) fuera de la transacción de publicar, igual
-- que las novedades oficiales. Así publicar no tarda más por tener muchos seguidores.
--
-- Diagnóstico: cada envío a FCM se apunta en notifications.push_deliveries (7 días) con el
-- error exacto si falla. api.push_status() lo enseña al propio socio en Ajustes, junto con sus
-- dispositivos y el estado del repartidor; api.send_test_push() manda un aviso de prueba.
-- =============================================================================

-- ------------------------------------------------------------ preferencia ----
alter table notifications.preferences
  add column if not exists push_red boolean not null default true;

create or replace function notifications.wants_push(p_user uuid, p_tipo notifications.tipo)
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((
    select case
      when p_tipo = 'mensaje' then p.push_mensajes
      when p_tipo in ('nuevo_seguidor', 'recomendacion', 'comentario', 'compartido', 'club_miembro',
                      'club_solicitud', 'club_aceptado', 'mencion', 'respuesta') then p.push_social
      when p_tipo in ('publicacion_red', 'club_publicacion') then p.push_red
      when p_tipo in ('evento', 'evento_inscripcion', 'evento_plaza', 'evento_recordatorio') then p.push_eventos
      when p_tipo in ('reto', 'reto_resultado') then p.push_juegos
      when p_tipo = 'novedad' then p.push_novedades
      else true end
    from notifications.preferences p where p.user_id = p_user), true);
$$;

create or replace function api.update_notification_preferences(p_prefs jsonb)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  insert into notifications.preferences (user_id) values (v_uid) on conflict do nothing;
  update notifications.preferences set
    push_mensajes = coalesce((p_prefs ->> 'push_mensajes')::boolean, push_mensajes),
    push_social = coalesce((p_prefs ->> 'push_social')::boolean, push_social),
    push_red = coalesce((p_prefs ->> 'push_red')::boolean, push_red),
    push_eventos = coalesce((p_prefs ->> 'push_eventos')::boolean, push_eventos),
    push_novedades = coalesce((p_prefs ->> 'push_novedades')::boolean, push_novedades),
    push_juegos = coalesce((p_prefs ->> 'push_juegos')::boolean, push_juegos),
    email_novedades = coalesce((p_prefs ->> 'email_novedades')::boolean, email_novedades),
    email_resumen_semanal = coalesce((p_prefs ->> 'email_resumen_semanal')::boolean, email_resumen_semanal),
    consentimiento_comunicaciones = coalesce((p_prefs ->> 'consentimiento_comunicaciones')::boolean, consentimiento_comunicaciones),
    consentimiento_at = case when (p_prefs ->> 'consentimiento_comunicaciones') is not null then now() else consentimiento_at end
  where user_id = v_uid;
  update notifications.preferences set email_novedades = false, email_resumen_semanal = false
   where user_id = v_uid and not consentimiento_comunicaciones;
  return api.get_notification_preferences();
end;
$$;
grant execute on function api.update_notification_preferences(jsonb) to authenticated;

-- ------------------------------------------------- publicaciones de tu red ----
-- Al publicar: un trabajo en la cola de push que el repartidor expande. No se reparten las
-- novedades oficiales (tienen su propio aviso a todos) ni lo que solo es compartir.
create or replace function notifications.on_post_network()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.oculto or new.tipo = 'novedad_oficial' or new.compartido_de is not null then return null; end if;
  perform pgmq.send('push', jsonb_build_object('broadcast', 'post', 'post_id', new.id));
  return null;
end;
$$;
revoke execute on function notifications.on_post_network() from public, anon, authenticated;
drop trigger if exists posts_network_notify on feed.posts;
create trigger posts_network_notify after insert on feed.posts
  for each row execute function notifications.on_post_network();

-- Expande una publicación: miembros del club (si es de un club) o seguidores del autor.
-- No avisa a quien ya recibió una mención en ella, a quien no puede verla ni a quien tiene un
-- bloqueo con el autor (notify ya lo comprueba). Devuelve cuántos avisos creó.
create or replace function api.svc_expand_post(p_post uuid)
returns int language plpgsql security definer set search_path = ''
as $$
declare
  p feed.posts;
  v_club text;
  v_tipo notifications.tipo;
  v_payload jsonb;
  v_n int := 0;
  r record;
begin
  perform api.svc_assert();
  select * into p from feed.posts where id = p_post;
  if p.id is null or p.oculto then return 0; end if;

  v_payload := jsonb_build_object('post_id', p.id, 'post_tipo', p.tipo,
    'extracto', left(feed.plain_text(coalesce(p.titulo, p.texto)), 120));
  if p.club_id is not null then
    select c.nombre into v_club from clubs.clubs c where c.id = p.club_id;
    v_tipo := 'club_publicacion';
    v_payload := v_payload || jsonb_build_object('club_id', p.club_id, 'nombre', v_club);
  else
    v_tipo := 'publicacion_red';
  end if;

  for r in
    select x.user_id from (
      select cm.user_id from clubs.club_members cm where p.club_id is not null and cm.club_id = p.club_id
      union
      select f.seguidor_id from social.follows f where p.club_id is null and f.seguido_id = p.autor_id) x
     where x.user_id <> p.autor_id
       and not exists (select 1 from feed.post_mentions pm where pm.post_id = p.id and pm.target_id = x.user_id)
       and feed.can_view_as(p, x.user_id)
  loop
    if notifications.notify(r.user_id, v_tipo, p.autor_id, v_payload,
         case when p.club_id is null then 'red:' || p.autor_id::text else 'clubpub:' || p.club_id::text end) is not null then
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end;
$$;
revoke execute on function api.svc_expand_post(uuid) from public, anon, authenticated;
grant execute on function api.svc_expand_post(uuid) to service_role;

-- ------------------------------------------- menciones y respuestas en hilos --
create table if not exists feed.comment_mentions (
  comment_id uuid not null references feed.comments (id) on delete cascade,
  post_id    uuid not null references feed.posts (id) on delete cascade,
  tipo       text not null check (tipo in ('socio', 'club')),
  target_id  uuid not null,
  created_at timestamptz not null default now(),
  primary key (comment_id, target_id)
);
create index if not exists comment_mentions_target_idx on feed.comment_mentions (target_id, created_at desc);
alter table feed.comment_mentions enable row level security;
drop policy if exists comment_mentions_select on feed.comment_mentions;
create policy comment_mentions_select on feed.comment_mentions for select to authenticated
  using (feed.can_view_post(post_id));
grant select on feed.comment_mentions to authenticated;
grant all on feed.comment_mentions to service_role;

-- Comentario nuevo:
--   1) cada socio mencionado que pueda ver la publicación → «mencion» (salvo el autor de la
--      publicación, que ya recibe «comentario»);
--   2) quienes comentaron antes en la publicación → «respuesta» (agrupado por publicación),
--      salvo el autor de la publicación, el que comenta y los mencionados.
create or replace function notifications.on_comment_thread()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  p feed.posts;
  v_mentioned uuid[] := '{}';
  r record;
begin
  select * into p from feed.posts where id = new.post_id;
  if p.id is null or new.oculto then return null; end if;

  if position('@[' in new.texto) > 0 then
    for r in
      select m.tipo, m.target_id from feed.parse_mentions(new.texto) m
       where (m.tipo = 'socio' and m.target_id <> new.autor_id
              and exists (select 1 from identity.members x where x.user_id = m.target_id and x.status = 'active'))
          or (m.tipo = 'club' and exists (select 1 from clubs.clubs c where c.id = m.target_id))
       limit 20
    loop
      insert into feed.comment_mentions (comment_id, post_id, tipo, target_id)
      values (new.id, new.post_id, r.tipo, r.target_id) on conflict do nothing;
      if r.tipo = 'socio' then
        v_mentioned := v_mentioned || r.target_id;
        if r.target_id <> p.autor_id and feed.can_view_as(p, r.target_id) then
          perform notifications.notify(r.target_id, 'mencion', new.autor_id,
            jsonb_build_object('post_id', p.id, 'comment_id', new.id, 'en', 'comentario'));
        end if;
      end if;
    end loop;
  end if;

  for r in
    select distinct c.autor_id as user_id from feed.comments c
     where c.post_id = new.post_id and c.id <> new.id and not c.oculto
       and c.autor_id <> new.autor_id and c.autor_id <> p.autor_id
       and not (c.autor_id = any (v_mentioned))
     limit 100
  loop
    if feed.can_view_as(p, r.user_id) then
      perform notifications.notify(r.user_id, 'respuesta', new.autor_id,
        jsonb_build_object('post_id', p.id, 'comment_id', new.id), 'respuesta:' || p.id::text);
    end if;
  end loop;
  return null;
end;
$$;
revoke execute on function notifications.on_comment_thread() from public, anon, authenticated;
drop trigger if exists comments_thread_notify on feed.comments;
create trigger comments_thread_notify after insert on feed.comments
  for each row execute function notifications.on_comment_thread();

-- ------------------------------------------------------------------ eventos --
-- Un club crea un evento: aviso a sus miembros.
create or replace function notifications.on_club_event()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_nombre text;
begin
  select nombre into v_nombre from clubs.clubs where id = new.club_id;
  perform notifications.notify(cm.user_id, 'evento', new.created_by,
    jsonb_build_object('event_id', new.id, 'club_id', new.club_id, 'nombre', v_nombre, 'titulo', new.titulo,
                       'inicio', new.inicio, 'route', '/clubs/' || new.club_id))
    from clubs.club_members cm
   where cm.club_id = new.club_id and cm.user_id is distinct from new.created_by;
  return null;
end;
$$;
revoke execute on function notifications.on_club_event() from public, anon, authenticated;
drop trigger if exists events_notify on clubs.events;
create trigger events_notify after insert on clubs.events
  for each row execute function notifications.on_club_event();

-- Recordatorio: eventos (de club o publicados en el feed con inscripción) que empiezan en las
-- próximas 24 h, para quien está inscrito. Corre cada hora; una sola vez por evento y socio.
create or replace function notifications.remind_events()
returns int language plpgsql security definer set search_path = ''
as $$
declare v_n int := 0; r record;
begin
  for r in
    select a.user_id, e.id as ref, e.titulo, e.inicio, '/clubs/' || e.club_id as route, null::uuid as post_id
      from clubs.events e join clubs.event_attendees a on a.event_id = e.id and a.estado = 'inscrito'
     where e.inicio > now() and e.inicio <= now() + interval '24 hours'
    union all
    select s.user_id, p.id, coalesce(p.titulo, left(feed.plain_text(p.texto), 80)), p.fecha_inicio, '/post/' || p.id, p.id
      from feed.posts p join feed.post_signups s on s.post_id = p.id
     where p.fecha_inicio > now() and p.fecha_inicio <= now() + interval '24 hours' and not p.oculto
  loop
    continue when exists (select 1 from notifications.notifications n
                           where n.user_id = r.user_id and n.group_key = 'recordatorio:' || r.ref::text);
    if notifications.notify(r.user_id, 'evento_recordatorio', null,
         jsonb_build_object('titulo', r.titulo, 'inicio', r.inicio, 'route', r.route, 'post_id', r.post_id),
         'recordatorio:' || r.ref::text) is not null then
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end;
$$;
revoke execute on function notifications.remind_events() from public, anon, authenticated;

select cron.unschedule('event-reminders') where exists (select 1 from cron.job where jobname = 'event-reminders');
select cron.schedule('event-reminders', '5 * * * *', $$select notifications.remind_events()$$);

-- ------------------------------------------------------------ diagnóstico ----
create table if not exists notifications.push_deliveries (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references identity.members (user_id) on delete cascade,
  tipo       text not null,
  plataforma text,
  proveedor  text not null,              -- fcm | mock
  ok         boolean not null,
  error      text check (char_length(error) <= 300),
  created_at timestamptz not null default now()
);
create index if not exists push_deliveries_user_idx on notifications.push_deliveries (user_id, created_at desc);
create index if not exists push_deliveries_created_idx on notifications.push_deliveries (created_at);
alter table notifications.push_deliveries enable row level security;
grant all on notifications.push_deliveries to service_role;

-- El repartidor apunta lo que ha enviado: [{user_id, tipo, token, proveedor, ok, error}].
create or replace function api.svc_record_deliveries(p_rows jsonb)
returns int language plpgsql security definer set search_path = ''
as $$
declare v int;
begin
  perform api.svc_assert();
  insert into notifications.push_deliveries (user_id, tipo, plataforma, proveedor, ok, error)
  select (r ->> 'user_id')::uuid, r ->> 'tipo',
         (select t.plataforma::text from notifications.push_tokens t where t.token = r ->> 'token'),
         coalesce(r ->> 'proveedor', 'desconocido'), coalesce((r ->> 'ok')::boolean, false), left(r ->> 'error', 300)
    from jsonb_array_elements(coalesce(p_rows, '[]'::jsonb)) r
   where exists (select 1 from identity.members m where m.user_id = (r ->> 'user_id')::uuid);
  get diagnostics v = row_count;
  return v;
end;
$$;
revoke execute on function api.svc_record_deliveries(jsonb) from public, anon, authenticated;
grant execute on function api.svc_record_deliveries(jsonb) to service_role;

select cron.unschedule('push-deliveries-purge') where exists (select 1 from cron.job where jobname = 'push-deliveries-purge');
select cron.schedule('push-deliveries-purge', '50 3 * * *',
  $$delete from notifications.push_deliveries where created_at < now() - interval '7 days'$$);

-- Aviso de prueba al propio socio (no queda en el centro de notificaciones). Como mucho uno
-- cada 10 s. Despierta al repartidor al momento.
create or replace function api.send_test_push()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_tokens int;
begin
  if exists (select 1 from notifications.push_deliveries d
              where d.user_id = v_uid and d.tipo = 'prueba' and d.created_at > now() - interval '10 seconds') then
    raise exception 'Espera unos segundos antes de otra prueba' using errcode = '54000';
  end if;
  select count(*) into v_tokens from notifications.push_tokens t where t.user_id = v_uid;
  perform pgmq.send('push', jsonb_build_object('user_id', v_uid, 'tipo', 'prueba', 'payload',
    jsonb_build_object('route', '/ajustes/notificaciones')));
  begin
    perform util.invoke_edge_function('push-dispatcher');
  exception when others then
    raise log 'send_test_push: %', sqlerrm;   -- el cron lo recoge en 10 s
  end;
  return jsonb_build_object('dispositivos', v_tokens, 'enviado_en', now());
end;
$$;
revoke execute on function api.send_test_push() from public, anon;
grant execute on function api.send_test_push() to authenticated;

-- Estado del push para el propio socio: sus dispositivos, sus últimos envíos (con el error
-- exacto de FCM si lo hubo) y si el repartidor está funcionando (cola pendiente y respuestas
-- de las últimas llamadas a las Edge Functions; un 401 indica claves de servicio distintas).
create or replace function api.push_status()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_pendientes jsonb := '{}'::jsonb;
  v_llamadas jsonb := '{}'::jsonb;
begin
  begin
    select jsonb_build_object(
             'push', (select m.queue_length from pgmq.metrics('push') m),
             'mensajes', (select m.queue_length from pgmq.metrics('message_events') m),
             'mas_antiguo_s', (select extract(epoch from now() - min(q.enqueued_at))::int from pgmq.q_push q))
      into v_pendientes;
  exception when others then v_pendientes := '{}'::jsonb;
  end;
  begin
    execute $q$select coalesce(jsonb_object_agg(coalesce(s.status_code::text, 'error'), s.n), '{}'::jsonb)
                 from (select r.status_code, count(*) as n from net._http_response r
                        where r.created > now() - interval '1 hour' group by r.status_code) s$q$
      into v_llamadas;
  exception when others then v_llamadas := '{}'::jsonb;
  end;
  return jsonb_build_object(
    'dispositivos', (select coalesce(jsonb_agg(jsonb_build_object('plataforma', t.plataforma,
                       'registrado', t.updated_at, 'terminacion', right(t.token, 6)) order by t.updated_at desc), '[]'::jsonb)
                       from notifications.push_tokens t where t.user_id = v_uid),
    'envios', (select coalesce(jsonb_agg(jsonb_build_object('tipo', d.tipo, 'ok', d.ok, 'error', d.error,
                  'proveedor', d.proveedor, 'plataforma', d.plataforma, 'created_at', d.created_at)
                  order by d.created_at desc), '[]'::jsonb)
                 from (select * from notifications.push_deliveries d where d.user_id = v_uid
                        order by d.created_at desc limit 10) d),
    'pendientes', v_pendientes,
    'llamadas_ultima_hora', v_llamadas);
end;
$$;
revoke execute on function api.push_status() from public, anon;
grant execute on function api.push_status() to authenticated;

-- -------------------------------------------------- responder a un mensaje ---
-- Copia de lo citado en la propia fila (la tabla está particionada por id y la cita se pinta
-- sin otra consulta). Si el mensaje citado se borra, la copia queda como estaba.
alter table messaging.messages
  add column if not exists respuesta_a uuid,
  add column if not exists respuesta_cuerpo text check (char_length(respuesta_cuerpo) <= 200),
  add column if not exists respuesta_remitente_id uuid;

create or replace function messaging.message_json(m messaging.messages)
returns jsonb language sql immutable set search_path = ''
as $$
  select jsonb_build_object('id', m.id, 'conversation_id', m.conversation_id, 'remitente_id', m.remitente_id,
                            'cuerpo', m.cuerpo, 'created_at', m.created_at,
                            'respuesta', case when m.respuesta_a is null then null else
                              jsonb_build_object('id', m.respuesta_a, 'cuerpo', m.respuesta_cuerpo,
                                                 'remitente_id', m.respuesta_remitente_id) end);
$$;

create or replace function messaging.broadcast_message()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform realtime.send(messaging.message_json(new), 'message.created',
    'conversation:' || new.conversation_id::text, true);
  return null;
end;
$$;

drop function if exists api.send_message(uuid, text, uuid, uuid, messaging.categoria);
create or replace function api.send_message(
  p_id uuid,
  p_cuerpo text,
  p_conversation_id uuid default null,
  p_to uuid default null,
  p_categoria messaging.categoria default null,
  p_respuesta_a uuid default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := identity.require_member();
  v_conv uuid := p_conversation_id;
  v_msg messaging.messages;
  v_cita messaging.messages;
  v_cuerpo text := trim(coalesce(p_cuerpo, ''));
begin
  if v_cuerpo = '' then
    raise exception 'Mensaje vacío' using errcode = '22023';
  end if;
  perform messaging.assert_message_id(p_id);
  if util.uuid_v7_time(p_id) > now() + interval '5 minutes' then
    raise exception 'Id de mensaje con fecha futura (revisa la hora del dispositivo)' using errcode = '22023';
  end if;
  if char_length(v_cuerpo) > 4000 then
    raise exception 'Mensaje demasiado largo' using errcode = '22001';
  end if;

  -- Idempotencia: si el id ya existe, devolverlo (reintento tras corte de red).
  select * into v_msg from messaging.messages where id = p_id;
  if v_msg.id is not null then
    if v_msg.remitente_id is distinct from v_uid then
      raise exception 'Id de mensaje en uso' using errcode = '23505';
    end if;
    return messaging.message_json(v_msg) || jsonb_build_object('duplicado', true);
  end if;

  if v_conv is null then
    if p_to is null or p_to = v_uid then
      raise exception 'Destinatario no válido' using errcode = '22023';
    end if;
    -- Bloquea al destinatario: si borra su cuenta ahora, espera a que terminemos.
    if not identity.lock_active_member(p_to) then
      raise exception 'El destinatario no es socio activo' using errcode = '42501';
    end if;
    insert into messaging.conversations (tipo, categoria, direct_key, creado_por)
    values ('directa', coalesce(p_categoria, 'networking'), messaging.direct_key(v_uid, p_to), v_uid)
    on conflict (direct_key) do nothing
    returning id into v_conv;
    if v_conv is null then
      select id into v_conv from messaging.conversations where direct_key = messaging.direct_key(v_uid, p_to);
    else
      insert into messaging.conversation_members (conversation_id, user_id) values (v_conv, v_uid), (v_conv, p_to)
      on conflict do nothing;
    end if;
  end if;

  if not messaging.is_participant(v_conv, v_uid) then
    raise exception 'No participas en esta conversación' using errcode = '42501';
  end if;
  if exists (select 1 from messaging.conversation_members cm
              where cm.conversation_id = v_conv and cm.user_id <> v_uid
                and (social.is_blocked_between(v_uid, cm.user_id) or not identity.is_member_id(cm.user_id))) then
    raise exception 'No es posible enviar mensajes a este socio' using errcode = '42501';
  end if;

  -- Respuesta: el mensaje citado tiene que ser de esta misma conversación.
  if p_respuesta_a is not null then
    select * into v_cita from messaging.messages m where m.id = p_respuesta_a and m.conversation_id = v_conv;
    if v_cita.id is null then
      raise exception 'El mensaje al que respondes no está en esta conversación' using errcode = '22023';
    end if;
  end if;

  insert into messaging.messages (id, conversation_id, remitente_id, cuerpo,
                                  respuesta_a, respuesta_cuerpo, respuesta_remitente_id)
  values (p_id, v_conv, v_uid, v_cuerpo, v_cita.id, left(v_cita.cuerpo, 200), v_cita.remitente_id)
  on conflict (id) do nothing
  returning * into v_msg;
  if v_msg.id is null then
    select * into v_msg from messaging.messages where id = p_id;
    return messaging.message_json(v_msg) || jsonb_build_object('duplicado', true);
  end if;

  -- El «último mensaje» solo avanza (un envío retrasado con id antiguo no lo pisa).
  update messaging.conversations c
     set ultimo_mensaje_en = case when c.ultimo_mensaje_id is null or v_msg.id > c.ultimo_mensaje_id
                                  then v_msg.created_at else c.ultimo_mensaje_en end,
         ultimo_mensaje_preview = case when c.ultimo_mensaje_id is null or v_msg.id > c.ultimo_mensaje_id
                                       then left(v_cuerpo, 140) else c.ultimo_mensaje_preview end,
         ultimo_mensaje_id = case when c.ultimo_mensaje_id is null or v_msg.id > c.ultimo_mensaje_id
                                  then v_msg.id else c.ultimo_mensaje_id end,
         categoria = coalesce(p_categoria, c.categoria)
   where c.id = v_conv;

  -- Remitente: escribir implica haber leído hasta aquí; el puntero nunca retrocede y los no
  -- leídos se recalculan (lo recibido después de su propio mensaje sigue contando).
  -- Destinatarios: +1 siempre, también si llega tarde con un id antiguo: para ellos es nuevo.
  update messaging.conversation_members cm
     set ultimo_leido_id = case when cm.user_id = v_uid
                                then greatest(coalesce(cm.ultimo_leido_id, v_msg.id), v_msg.id)
                                else cm.ultimo_leido_id end,
         no_leidos = case
           when cm.user_id = v_uid then
             (select count(*) from messaging.messages m
               where m.conversation_id = v_conv and m.remitente_id <> v_uid
                 and m.id > greatest(coalesce(cm.ultimo_leido_id, v_msg.id), v_msg.id))
           else cm.no_leidos + 1 end,
         archivado = false
   where cm.conversation_id = v_conv;

  perform pgmq.send('message_events', jsonb_build_object(
    'message_id', v_msg.id, 'conversation_id', v_conv, 'remitente_id', v_uid,
    'respuesta_a_remitente', v_cita.remitente_id,
    'destinatarios', (select coalesce(jsonb_agg(cm.user_id), '[]'::jsonb) from messaging.conversation_members cm
                       where cm.conversation_id = v_conv and cm.user_id <> v_uid and not cm.silenciado)));

  perform realtime.send(jsonb_build_object('conversation_id', v_conv, 'message_id', v_msg.id),
            'conversation.updated', 'user:' || cm.user_id::text, true)
     from messaging.conversation_members cm where cm.conversation_id = v_conv;

  return messaging.message_json(v_msg) || jsonb_build_object('duplicado', false);
end;
$$;
revoke execute on function api.send_message(uuid, text, uuid, uuid, messaging.categoria, uuid) from public, anon;
grant execute on function api.send_message(uuid, text, uuid, uuid, messaging.categoria, uuid) to authenticated;
