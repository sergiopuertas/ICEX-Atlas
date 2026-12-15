-- =============================================================================
-- ICEX Atlas · Enlaces para compartir fuera de la app, con vista previa
--
-- «Compartir fuera» manda un enlace (https://<dominio de enlaces>/p/<id>) en lugar de un
-- texto pegado. WhatsApp, LinkedIn, Mail o Slack piden esa página para pintar la tarjeta de
-- vista previa, y en el móvil con la app instalada el enlace abre la app directamente
-- (Universal Links / App Links). La página la sirve la Edge Function `share`.
--
-- Qué se enseña a quien no es socio (la red es privada): lo justo para saber qué es.
--   · Publicación visible para todos los socios: autor, título (eventos y ofertas), fecha y
--     lugar del evento, y un extracto de 200 caracteres sin marcado de menciones.
--   · Publicación solo para seguidores, oculta o de un socio
--     dado de baja: solo «Publicación en ICEX Atlas», sin autor ni texto.
--   · Club: nombre, ciudad y número de miembros.
--   · Perfil: nombre y, si su privacidad lo deja ver a todos los socios, cargo y empresa.
-- Nunca se sirven imágenes de Storage (los buckets son privados): la tarjeta usa la imagen
-- de marca. Solo lo llama la Edge Function con service_role.
-- =============================================================================

create or replace function api.svc_share_preview(p_tipo text, p_id text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uuid uuid;
  p feed.posts;
  pr profiles.profiles;
  c clubs.clubs;
  v_activo boolean;
begin
  perform api.svc_assert();
  if p_tipo in ('post', 'club') then
    begin
      v_uuid := p_id::uuid;
    exception when invalid_text_representation then
      return null;
    end;
  end if;

  if p_tipo = 'post' then
    select * into p from feed.posts where id = v_uuid;
    if p.id is null then return null; end if;
    select * into pr from profiles.profiles where user_id = p.autor_id;
    v_activo := exists (select 1 from identity.members m where m.user_id = p.autor_id and m.status = 'active');
    if p.oculto or p.visibilidad <> 'socios' or not v_activo then
      return jsonb_build_object('tipo', 'post', 'id', p.id, 'restringido', true);
    end if;
    return jsonb_build_object(
      'tipo', 'post', 'id', p.id, 'restringido', false,
      'post_tipo', p.tipo,
      'titulo', p.titulo,
      'extracto', left(regexp_replace(feed.plain_text(p.texto), '\s+', ' ', 'g'), 200),
      'fecha_inicio', p.fecha_inicio,
      'lugar', p.lugar,
      'created_at', p.created_at,
      'autor', case when p.tipo = 'novedad_oficial' then 'ICEX Alumni' else pr.nombre end);
  elsif p_tipo = 'club' then
    select * into c from clubs.clubs where id = v_uuid;
    if c.id is null then return null; end if;
    return jsonb_build_object('tipo', 'club', 'id', c.id, 'nombre', c.nombre, 'ciudad', c.ciudad,
      'pais', c.pais, 'miembros_count', c.miembros_count);
  elsif p_tipo = 'perfil' then
    select * into pr from profiles.profiles where slug = left(p_id, 80);
    if pr.user_id is null
       or not exists (select 1 from identity.members m where m.user_id = pr.user_id and m.status = 'active') then
      return null;
    end if;
    return jsonb_build_object('tipo', 'perfil', 'slug', pr.slug, 'nombre', pr.nombre,
      'cargo', case when profiles.can_see(pr.visibilidad, 'cargo', false, false) then pr.cargo end,
      'empresa', case when profiles.can_see(pr.visibilidad, 'empresa', false, false) then pr.empresa end,
      'promocion', pr.promocion);
  end if;
  return null;
end;
$$;
revoke execute on function api.svc_share_preview(text, text) from public, anon, authenticated;
grant execute on function api.svc_share_preview(text, text) to service_role;
