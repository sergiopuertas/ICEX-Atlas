-- Eventos y ofertas con inscripción, fotos del después y clubs con solicitudes de entrada.
begin;
\ir helpers.inc
select plan(30);

select tests.create_member('Autora') as autora \gset
select tests.create_member('Ana') as ana \gset
select tests.create_member('Beto') as beto \gset
select tests.create_member('Carla') as carla \gset

-- ------------------------------------------------------------ eventos --------
select tests.authenticate_as(:'autora');
select lives_ok($$select api.create_post('01900000-0000-7000-8000-0000000e7001', 'Cena de alumni en Madrid',
  'evento', p_titulo => 'Cena de otoño', p_fecha_inicio => now() + interval '7 days', p_lugar => 'Madrid',
  p_plazas => 1, p_inscripcion => true)$$, 'Evento con título, fecha, lugar y una plaza');
select is(api.get_post('01900000-0000-7000-8000-0000000e7001') ->> 'titulo', 'Cena de otoño', 'post_json: título');
select is((api.get_post('01900000-0000-7000-8000-0000000e7001') ->> 'plazas')::int, 1, 'post_json: plazas');
select throws_ok($$select api.create_post(gen_random_uuid(), 'Hola', 'general', p_inscripcion => true)$$,
  '22023', null, 'Una publicación general no admite inscripción');
select throws_ok($$select api.create_post(gen_random_uuid(), 'Ayer', 'evento', p_fecha_inicio => now() - interval '2 days')$$,
  '22023', null, 'Un evento no puede crearse en el pasado');
select throws_ok($$select api.signup_post('01900000-0000-7000-8000-0000000e7001')$$, '22023', null,
  'La autora no se apunta a su propio evento');

select tests.authenticate_as(:'ana');
select is(api.signup_post('01900000-0000-7000-8000-0000000e7001') ->> 'inscrito', 'true', 'signup_post: Ana se apunta');
select lives_ok($$select api.signup_post('01900000-0000-7000-8000-0000000e7001')$$, 'Reintento idempotente');
select is((api.get_post('01900000-0000-7000-8000-0000000e7001') ->> 'inscritos_count')::int, 1, 'inscritos_count');
select throws_ok($$select api.get_post_signups('01900000-0000-7000-8000-0000000e7001')$$, '42501', null,
  'get_post_signups (negativo): solo la autora ve la lista');
select throws_ok(format($$insert into feed.post_signups (post_id, user_id) values ('01900000-0000-7000-8000-0000000e7001', %L)$$, :'beto'),
  '42501', null, 'post_signups (negativo): no se escribe directamente en la tabla');

select tests.authenticate_as(:'beto');
select throws_ok($$select api.signup_post('01900000-0000-7000-8000-0000000e7001')$$, '22023', 'No quedan plazas',
  'Aforo completo: Beto no entra');
select is_empty($$select 1 from feed.post_signups$$, 'post_signups_select (negativo): no ve inscripciones ajenas');

select tests.authenticate_as(:'ana');
select is(api.cancel_post_signup('01900000-0000-7000-8000-0000000e7001') ->> 'inscrito', 'false', 'cancel_post_signup');
select tests.authenticate_as(:'beto');
select lives_ok($$select api.signup_post('01900000-0000-7000-8000-0000000e7001')$$, 'Plaza libre: ahora Beto sí entra');

select tests.authenticate_as(:'autora');
select is(api.get_post_signups('01900000-0000-7000-8000-0000000e7001') -> 0 ->> 'user_id', :'beto',
  'get_post_signups: la autora ve quién se ha apuntado');
select is((select total from notifications.notifications where user_id = :'autora' and tipo = 'evento_inscripcion'), 2,
  'Las inscripciones avisan a la autora (agrupadas)');
select is(api.set_post_after_media('01900000-0000-7000-8000-0000000e7001', array[:'autora' || '/despues.jpg'])
          -> 'media_despues' ->> 0, :'autora' || '/despues.jpg', 'set_post_after_media: fotos del después');
select throws_ok($$select api.set_post_after_media('01900000-0000-7000-8000-0000000e7001', array['otra/foto.jpg'])$$,
  '22023', null, 'set_post_after_media (negativo): solo rutas propias');
select tests.authenticate_as(:'ana');
select throws_ok(format($$select api.set_post_after_media('01900000-0000-7000-8000-0000000e7001', array[%L])$$, :'ana' || '/x.jpg'),
  '42501', null, 'set_post_after_media (negativo): solo la autora');

-- ------------------------------------------------------------- clubs ---------
select tests.authenticate_as(:'carla');
select is(api.create_club('01900000-0000-7000-8000-0000000cb0b1', 'Club de Lisboa', 'Lisboa', 'Portugal', 38.72, -9.14,
  'Cafés y afterworks') ->> 'mi_rol', 'organizador', 'create_club: quien lo crea es admin');
select throws_ok($$select api.create_club(gen_random_uuid(), 'Club raro', 'X', 'Y', 200, 0)$$, '22023', null,
  'create_club (negativo): ubicación no válida');

select tests.authenticate_as(:'ana');
select is(api.join_club('01900000-0000-7000-8000-0000000cb0b1', 'Me mudo a Lisboa') ->> 'solicitud_pendiente', 'true',
  'join_club en club con aprobación: queda una solicitud');
select is(api.get_club('01900000-0000-7000-8000-0000000cb0b1') ->> 'mi_rol', null, 'Aún no es miembro');
select throws_ok($$select api.list_club_requests('01900000-0000-7000-8000-0000000cb0b1')$$, '42501', null,
  'list_club_requests (negativo): solo admins del club');

select tests.authenticate_as(:'carla');
select is(api.list_club_requests('01900000-0000-7000-8000-0000000cb0b1') -> 0 ->> 'mensaje', 'Me mudo a Lisboa',
  'La admin ve la solicitud con su mensaje');
select lives_ok(format($$select api.resolve_club_request('01900000-0000-7000-8000-0000000cb0b1', %L, true)$$, :'ana'),
  'La admin acepta la solicitud');
select throws_ok($$select api.leave_club('01900000-0000-7000-8000-0000000cb0b1')$$, '22023', null,
  'La única admin no puede salir dejando miembros sin admin');

select tests.authenticate_as(:'ana');
select is(api.get_club('01900000-0000-7000-8000-0000000cb0b1') ->> 'mi_rol', 'miembro', 'Ana ya es miembro');
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications
            where (user_id = :'carla' and tipo = 'club_solicitud') or (user_id = :'ana' and tipo = 'club_aceptado')), 2,
  'Avisos de solicitud (a la admin) y de aceptación (a Ana)');

select * from finish();
rollback;
