-- Avisos push al momento. El repartidor de push solo corría con el cron de cada minuto, así
-- que un mensaje privado podía tardar hasta un minuto en avisar al móvil. Ahora cada mensaje
-- nuevo (y cada notificación nueva o agrupada) le da un toque en cuanto se confirma la
-- transacción (pg_net envía la petición después del commit). El cron sigue de respaldo.
-- Varias llamadas a la vez no duplican avisos: la cola reparte cada evento a un solo lector.

create or replace function util.nudge_push_dispatcher()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform util.invoke_edge_function('push-dispatcher');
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
