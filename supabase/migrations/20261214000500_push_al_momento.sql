-- Avisos push al momento. El repartidor de push solo corría con el cron de cada minuto, así
-- que un mensaje privado podía tardar hasta un minuto en avisar al móvil. Ahora cada mensaje
-- nuevo (y cada notificación nueva o agrupada) le da un toque en cuanto se confirma la
-- transacción (pg_net envía la petición después del commit). El cron sigue de respaldo.
-- Varias llamadas a la vez no duplican avisos: la cola reparte cada evento a un solo lector.
--
-- Como mucho un toque cada 2 s: cada llamada arranca la función, que abre conexiones a la
-- base de datos, y con muchos mensajes seguidos se agotaban (lo vio la prueba de carga). Lo
-- que llegue entre toques lo recoge el siguiente o el cron, que ahora corre cada 10 s.

create unlogged table if not exists util.push_nudge (
  id int primary key default 1 check (id = 1),
  at timestamptz not null default '-infinity'
);
insert into util.push_nudge (id) values (1) on conflict do nothing;
alter table util.push_nudge enable row level security;
revoke all on util.push_nudge from public, anon, authenticated;

create or replace function util.nudge_push_dispatcher()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  -- Sin esperas: si otra transacción está tocando la fila, ella ya avisa.
  update util.push_nudge n set at = now()
   where n.id = 1 and n.at < now() - interval '2 seconds'
     and n.id = (select x.id from util.push_nudge x where x.id = 1 for update skip locked);
  if found then
    perform util.invoke_edge_function('push-dispatcher');
  end if;
  return null;
exception when others then
  -- Nunca impedir un envío por un fallo al avisar: el cron lo recogerá.
  raise log 'nudge_push_dispatcher: %', sqlerrm;
  return null;
end;
$$;
revoke execute on function util.nudge_push_dispatcher() from public, anon, authenticated;

drop trigger if exists messages_nudge_push on messaging.messages;
create trigger messages_nudge_push after insert on messaging.messages
  for each statement execute function util.nudge_push_dispatcher();

drop trigger if exists notifications_nudge_push on notifications.notifications;
create trigger notifications_nudge_push after insert or update of total on notifications.notifications
  for each row when (not new.leido) execute function util.nudge_push_dispatcher();

-- Respaldo más frecuente: cada 10 s en lugar de cada minuto.
select cron.unschedule('push-dispatch')
 where exists (select 1 from cron.job where jobname = 'push-dispatch');
select cron.schedule('push-dispatch', '10 seconds', $$select util.invoke_edge_function('push-dispatcher')$$);
