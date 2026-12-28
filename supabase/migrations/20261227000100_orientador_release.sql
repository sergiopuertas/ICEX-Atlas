-- El Orientador ya no responde con plantillas cuando falla la IA (D-046): devuelve un error y
-- libera la consulta reservada, para que un fallo del proveedor no gaste el límite diario.
-- Solo la llama la Edge Function con la clave de servicio: si pudiera llamarla el socio, podría
-- liberar una consulta en curso y saltarse el límite.
create function api.svc_orientador_release(p_id uuid)
returns void language sql security definer set search_path = ''
as $$ delete from orientador.queries where id = p_id and respuesta is null; $$;
revoke execute on function api.svc_orientador_release(uuid) from public, anon, authenticated;
grant execute on function api.svc_orientador_release(uuid) to service_role;
