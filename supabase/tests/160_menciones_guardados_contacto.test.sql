-- Menciones en publicaciones, guardados, contacto en el perfil y vista previa de enlaces.
begin;
\ir helpers.inc
select plan(41);

select tests.create_member('Autora Mencionante') as autora \gset
select tests.create_member('Lectora Mencionada') as lectora \gset
select tests.create_member('Bloqueador Mencionado') as bloq \gset
select tests.create_member('Extraña Mencionada') as extrana \gset

select tests.authenticate_as(:'autora');
select lives_ok($$select api.create_club('01900000-0000-7000-8000-00000000c160', 'Club Lima Test', 'Lima', 'Perú', -12.05, -77.04)$$,
  'Club para mencionar');
select tests.authenticate_as(:'bloq');
select lives_ok(format($$select api.block(%L)$$, :'autora'), 'Bloqueador bloquea a la autora');
select tests.authenticate_as(:'lectora');
select lives_ok(format($$select api.follow(%L)$$, :'autora'), 'Lectora sigue a la autora');

-- --------------------------------------------------------------- menciones --
select tests.authenticate_as(:'autora');
select lives_ok(format($$select api.create_post('01900000-0000-7000-8000-000000016001',
  'Gracias @[Lectora](u:%s) y @[Bloq](u:%s), nos vemos en @[Club Lima Test](c:01900000-0000-7000-8000-00000000c160). '
  || 'Yo: @[Autora](u:%s), fantasma: @[Nadie](u:01900000-0000-7000-8000-00000000dead) y otra vez @[Lectora](u:%s)')$$,
  :'lectora', :'bloq', :'autora', :'lectora'), 'Publicar con menciones');
select tests.clear_authentication();
select set_eq($$select target_id from feed.post_mentions where post_id = '01900000-0000-7000-8000-000000016001'$$,
  format($$values (%L::uuid), (%L::uuid), ('01900000-0000-7000-8000-00000000c160'::uuid)$$, :'lectora', :'bloq'),
  'Se guardan socios y club válidos, sin repetir, sin la autora ni ids inexistentes');
select is((select count(*)::int from notifications.notifications where user_id = :'lectora' and tipo = 'mencion'), 1,
  'Lectora recibe un aviso de mención (uno aunque salga dos veces)');
select is((select payload ->> 'post_id' from notifications.notifications where user_id = :'lectora' and tipo = 'mencion'),
  '01900000-0000-7000-8000-000000016001', 'El aviso lleva a la publicación');
select is((select count(*)::int from notifications.notifications where user_id = :'bloq' and tipo = 'mencion'), 0,
  'Con un bloqueo de por medio no hay aviso');
select is((select count(*)::int from notifications.notifications where user_id = :'autora' and tipo = 'mencion'), 0,
  'Mencionarse a uno mismo no avisa');
select ok(tests.queue_len('push') > 0, 'La mención encola el push');

select tests.authenticate_as(:'autora');
select lives_ok(format($$select api.create_post('01900000-0000-7000-8000-000000016002',
  'Solo seguidores: @[Extraña](u:%s) @[Lectora](u:%s)', 'general', '{}', 'seguidores')$$, :'extrana', :'lectora'),
  'Publicación solo para seguidores con menciones');
select tests.clear_authentication();
select is((select count(*)::int from notifications.notifications where user_id = :'extrana' and tipo = 'mencion'), 0,
  'Quien no puede ver la publicación no recibe aviso');
select is((select count(*)::int from notifications.notifications n where n.user_id = :'lectora' and n.tipo = 'mencion'
             and n.payload ->> 'post_id' = '01900000-0000-7000-8000-000000016002'), 1,
  'Una seguidora mencionada sí');
select is(feed.plain_text('Hola @[Ana Ortega](u:01900000-0000-7000-8000-000000000001)!'), 'Hola @Ana Ortega!',
  'plain_text quita el marcado');

select tests.authenticate_as(:'extrana');
select is_empty($$select 1 from feed.post_mentions where post_id = '01900000-0000-7000-8000-000000016002'$$,
  'post_mentions_select (negativo): no se ven menciones de lo que no puedes ver');
select ok(jsonb_array_length(api.mention_suggestions('lectora') -> 'socios') >= 1, 'mention_suggestions encuentra socios');

select tests.clear_authentication();
update profiles.profiles set pais = 'Perú' where user_id = :'lectora';
select tests.authenticate_as(:'autora');
select is((api.mention_suggestions('mencionad') -> 'socios' -> 0 ->> 'user_id')::uuid, :'lectora'::uuid,
  'Primero tu red (Lectora te sigue)');
select ok(not exists (select 1 from jsonb_array_elements(api.mention_suggestions('mencionad') -> 'socios') e
                       where (e ->> 'user_id')::uuid in (:'bloq'::uuid, :'autora'::uuid)),
  'Sin bloqueos ni una misma');
select is(jsonb_array_length(api.mention_suggestions('ncionad', 1) -> 'socios'), 1, 'Respeta el límite y busca dentro del nombre');
select is(jsonb_array_length(api.mention_suggestions('peru') -> 'socios'), 0,
  'Solo busca por nombre: el país no cuenta');
select is(api.mention_suggestions('lima test') -> 'clubs' -> 0 ->> 'nombre', 'Club Lima Test', 'Clubs por nombre');

-- --------------------------------------------------------------- guardados --
select tests.authenticate_as(:'lectora');
select is(api.save_post('01900000-0000-7000-8000-000000016001') ->> 'guardado', 'true', 'save_post');
select lives_ok($$select api.save_post('01900000-0000-7000-8000-000000016001')$$, 'save_post idempotente');
select is((api.get_post('01900000-0000-7000-8000-000000016001') ->> 'guardado')::boolean, true, 'post_json: guardado');
select is(jsonb_array_length(api.get_saved_posts() -> 'items'), 1, 'get_saved_posts');
select tests.authenticate_as(:'extrana');
select throws_ok($$select api.save_post('01900000-0000-7000-8000-000000016002')$$, 'P0002', null,
  'No se guarda lo que no puedes ver');
select is_empty($$select 1 from feed.saved_posts$$, 'saved_posts (negativo): no se ven guardados ajenos');
select is((api.get_post('01900000-0000-7000-8000-000000016001') ->> 'guardado')::boolean, false, 'guardado es por socio');
select tests.authenticate_as(:'lectora');
select is(api.unsave_post('01900000-0000-7000-8000-000000016001') ->> 'guardado', 'false', 'unsave_post');
select is(jsonb_array_length(api.get_saved_posts() -> 'items'), 0, 'Ya no está en guardados');

-- ---------------------------------------------------------------- contacto --
select tests.authenticate_as(:'autora');
select throws_ok($$select api.set_my_contact(p_email => 'no-es-un-email')$$, '22023', null, 'Email no válido');
select lives_ok($$select api.set_my_contact('Autora@Example.org', '+34 600 000 000', 'linkedin.com/in/autora', 'autora.es')$$,
  'set_my_contact');
select is(api.get_profile(p_user => :'autora') -> 'contacto',
  '{"email": "autora@example.org", "telefono": "+34 600 000 000", "linkedin": "https://linkedin.com/in/autora", "web": "https://autora.es"}'::jsonb,
  'La dueña ve todo, normalizado');
select tests.authenticate_as(:'extrana');
select is(api.get_profile(p_user => :'autora') -> 'contacto',
  '{"linkedin": "https://linkedin.com/in/autora", "web": "https://autora.es"}'::jsonb,
  'Quien no la sigue: email y teléfono ocultos por defecto');
select tests.authenticate_as(:'lectora');
select is(api.get_profile(p_user => :'autora') -> 'contacto' ->> 'email', 'autora@example.org', 'Una seguidora ve el email');
select tests.authenticate_as(:'autora');
select lives_ok($$select api.set_privacy('{"telefono": "solo_yo"}')$$, 'Teléfono solo para mí');
select tests.authenticate_as(:'lectora');
select is(api.get_profile(p_user => :'autora') -> 'contacto' ->> 'telefono', null, 'Ni las seguidoras ven el teléfono');
select is_empty($$select 1 from profiles.contacts$$, 'contacts (negativo): la tabla no se lee directamente');

-- ---------------------------------------------------------- vista previa --
select throws_ok($$select api.svc_share_preview('post', '01900000-0000-7000-8000-000000016001')$$, '42501', null,
  'svc_share_preview (negativo): solo el servicio');
select tests.clear_authentication();
select ok(api.svc_share_preview('post', '01900000-0000-7000-8000-000000016001') ->> 'extracto' like 'Gracias @Lectora y @Bloq%',
  'Vista previa: extracto sin marcado');
select is(api.svc_share_preview('post', '01900000-0000-7000-8000-000000016002'),
  '{"tipo": "post", "id": "01900000-0000-7000-8000-000000016002", "restringido": true}'::jsonb,
  'Solo seguidores: sin autor ni texto');

select * from finish();
rollback;
