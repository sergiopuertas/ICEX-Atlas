-- Push de mensajes al salir de la app.
--
-- El push de un mensaje solo se envía a quien no está conectado (heartbeat de hace más de
-- 90 s). Al cerrar o dejar la app en segundo plano el último heartbeat seguía «fresco» hasta
-- 90 s, y los mensajes que llegaban en ese rato no avisaban: las notificaciones no cuadraban
-- con los mensajes recibidos. Ahora la app avisa al salir (p_online => false) y deja de contar
-- como conectada al momento.
drop function if exists api.heartbeat();

create or replace function api.heartbeat(p_online boolean default true)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := identity.require_member();
begin
  update identity.members
     set last_seen_at = case when coalesce(p_online, true) then now() end
   where user_id = v_uid;
end;
$$;

revoke execute on function api.heartbeat(boolean) from public, anon;
grant execute on function api.heartbeat(boolean) to authenticated, service_role;
