-- Seguir sin interbloqueos. Si Ana sigue a Beto y Beto a Ana en el mismo instante, cada
-- transacción actualizaba los contadores de los dos perfiles en orden distinto (primero el
-- suyo, luego el del otro) y Postgres abortaba una con «deadlock detected» (lo detectó la
-- prueba de concurrencia mixed_chaos). Ahora se bloquean las dos filas siempre en el mismo
-- orden (por user_id) antes de tocar los contadores.
create or replace function social.on_follow_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_seguidor uuid := case when tg_op = 'INSERT' then new.seguidor_id else old.seguidor_id end;
  v_seguido uuid := case when tg_op = 'INSERT' then new.seguido_id else old.seguido_id end;
  v_delta int := case when tg_op = 'INSERT' then 1 else -1 end;
begin
  perform 1 from profiles.profiles p
   where p.user_id in (v_seguidor, v_seguido)
   order by p.user_id
     for no key update;
  update profiles.profiles set siguiendo_count = greatest(siguiendo_count + v_delta, 0)
   where user_id = v_seguidor;
  update profiles.profiles set seguidores_count = greatest(seguidores_count + v_delta, 0)
   where user_id = v_seguido;
  return case when tg_op = 'INSERT' then new else old end;
end;
$$;
