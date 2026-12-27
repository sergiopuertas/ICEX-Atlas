import { deepStrictEqual, ok, rejects, strictEqual, throws } from 'node:assert/strict';
import {
  AnthropicLlm, EMBEDDING_DIM, llmFromEnv, MockEmbeddings, MockLlm, OpenAiCompatibleLlm, parseDraft, toPgVector,
} from '../_shared/ai.ts';
import { conversar, motivo, orientar, validate, validateChat } from '../orientador/index.ts';
import { fakeDb } from './fake_db.ts';

// deno-lint-ignore no-explicit-any
type Any = any;

const broken = { name: 'roto', draft: () => Promise.reject(new Error('timeout')), chat: () => Promise.reject(new Error('timeout')) };

const cos = (a: number[], b: number[]) => a.reduce((s, x, i) => s + x * b[i], 0);

Deno.test('MockEmbeddings: determinista, normalizado y con similitud semántica básica', async () => {
  const e = new MockEmbeddings();
  const a = await e.embed('Preparar la entrevista de Fase II en Alemania');
  const b = await e.embed('preparar entrevista fase II alemania');
  const c = await e.embed('Distribuidores de vino en México');
  strictEqual(a.length, EMBEDDING_DIM);
  deepStrictEqual(a, await e.embed('Preparar la entrevista de Fase II en Alemania'));
  ok(Math.abs(Math.hypot(...a) - 1) < 1e-9);
  ok(cos(a, b) > 0.6, 'textos parecidos → vectores cercanos');
  ok(cos(a, b) > cos(a, c), 'más cerca de lo parecido que de lo distinto');
  ok(toPgVector(a).startsWith('[') && toPgVector(a).split(',').length === EMBEDDING_DIM);
});

Deno.test('MockLlm: pasos según tema y fase, máximo 4', async () => {
  const d = await new MockLlm().draft({ fase: 'fase_1', pais: 'Alemania', sector: 'Energía',
    consulta: 'Quiero preparar las entrevistas', contexto: { publicaciones: [], perfiles: [] } });
  strictEqual(d.pasos.length, 4);
  ok(d.pasos[0].includes('historias'), 'el tema "entrevista" va primero');
  ok(d.resumen.includes('Alemania'));
});

Deno.test('parseDraft valida el JSON del LLM', () => {
  deepStrictEqual(parseDraft('Claro: {"resumen":"r","pasos":["a","b"]}'), { resumen: 'r', pasos: ['a', 'b'] });
  throws(() => parseDraft('sin json'));
  throws(() => parseDraft('{"resumen":1,"pasos":[]}'));
});

Deno.test('validate: fase obligatoria y consulta por defecto', () => {
  throws(() => validate({ fase: 'fase_9', pais: 'X', sector: 'Y' }));
  throws(() => validate({ fase: 'activo', pais: '', sector: 'Y' }));
  ok(validate({ fase: 'activo', pais: 'Perú', sector: 'Banca', consulta: '' }).consulta.includes('Banca'));
});

Deno.test('motivo menciona cargo, empresa y conocimiento del mercado', () => {
  const m = motivo({ user_id: '1', slug: 's', nombre: 'N', cargo: 'Export Manager', empresa: 'Sener', ciudad: 'Berlín', pais: 'Alemania' },
    { fase: 'activo', pais: 'Alemania', sector: 'Industria', consulta: '' });
  strictEqual(m, 'Export Manager en Sener · Berlín — conoce el mercado de Alemania');
});

Deno.test('orientar: reserva, contexto, LLM y registro; alumni reales del contexto', async () => {
  const { db, calls } = fakeDb({
    orientador_reserve: () => ({ restantes: 9 }),
    orientador_context: () => ({
      perfiles: [{ user_id: 'u1', slug: 'ana-1', nombre: 'Ana', cargo: 'Country Manager', empresa: 'BID', ciudad: 'Berlín', pais: 'Alemania' }],
      publicaciones: [{ post_id: 'p1', extracto: 'Recién llegada a Berlín…' }],
    }),
    orientador_complete: () => null,
  });
  const r = await orientar(db, { fase: 'fase_2', pais: 'Alemania', sector: 'Salud', consulta: 'primer empleo' },
    new MockEmbeddings(), new MockLlm());
  deepStrictEqual(calls.map((c) => c.fn), ['orientador_reserve', 'orientador_context', 'orientador_complete']);
  strictEqual(r.alumni[0].slug, 'ana-1');
  strictEqual(r.restantes, 9);
  ok(r.pasos.length > 0);
  ok(r.aviso.includes('no la ha generado una IA'), 'el mock no se presenta como IA');
});

Deno.test('orientar: si el LLM falla → 503, sin plantillas, y libera la consulta', async () => {
  const { db, calls } = fakeDb({
    orientador_reserve: () => ({ restantes: 1 }),
    orientador_context: () => ({ perfiles: [], publicaciones: [] }),
  });
  const service = fakeDb({ svc_orientador_release: () => null });
  await rejects(
    orientar(db, { fase: 'activo', pais: 'Perú', sector: 'Banca', consulta: 'x' }, new MockEmbeddings(), broken, () => service.db),
    (e: { status?: number; code?: string }) => e.status === 503 && e.code === 'ai_unavailable',
  );
  deepStrictEqual(service.calls.map((c) => c.args), [{ p_id: calls[0].args.p_id }]);
  ok(!calls.some((c) => c.fn === 'orientador_complete'), 'no guarda ninguna respuesta');
});

Deno.test('orientar: límite diario → 429 rate_limited', async () => {
  const { db } = fakeDb({
    orientador_reserve: () => { throw Object.assign(new Error('Has alcanzado el límite'), { code: 'P0001', hint: 'rate_limited' }); },
  });
  await rejects(orientar(db, { fase: 'activo', pais: 'Perú', sector: 'Banca', consulta: 'x' }, new MockEmbeddings(), new MockLlm()),
    (e: { status?: number; code?: string }) => e.status === 429 && e.code === 'rate_limited');
});

// ------------------------------------------------------------------- chat -----
Deno.test('validateChat: último turno del socio, recorta historial y textos, ignora fase rara', () => {
  const r = validateChat({
    mensajes: [
      ...Array.from({ length: 20 }, (_, i) => ({ rol: i % 2 ? 'orientador' : 'usuario', texto: `turno ${i}` })),
      { rol: 'usuario', texto: '  ¿Cómo preparo la entrevista de Fase II?  ' },
    ],
    fase: 'inventada', pais: 'Alemania',
  });
  strictEqual(r.mensajes.length, 12);
  strictEqual(r.mensajes.at(-1)!.texto, '¿Cómo preparo la entrevista de Fase II?');
  strictEqual(r.fase, undefined);
  strictEqual(r.pais, 'Alemania');
  throws(() => validateChat({ mensajes: [] }), /pregunta/);
  throws(() => validateChat({ mensajes: [{ rol: 'orientador', texto: 'Hola' }] }), /pregunta/);
  throws(() => validateChat({ mensajes: [{ rol: 'usuario', texto: '   ' }] }), /pregunta/);
});

Deno.test('conversar: gasta cupo, usa el contexto y responde con texto libre y alumni reales', async () => {
  const { db, calls } = fakeDb({
    orientador_reserve: () => ({ restantes: 4 }),
    orientador_context: () => ({
      perfiles: [{ user_id: 'u1', slug: 'ana-1', nombre: 'Ana', cargo: 'Export Manager', empresa: 'Vinos SA', pais: 'México' }],
      publicaciones: [],
    }),
    orientador_complete: () => null,
  });
  const r = await conversar(db, { mensajes: [{ rol: 'usuario', texto: 'Quiero preparar una entrevista' }], pais: 'México' },
    new MockEmbeddings(), new MockLlm());
  deepStrictEqual(calls.map((c) => c.fn), ['orientador_reserve', 'orientador_context', 'orientador_complete']);
  strictEqual(calls[0].args.p_consulta, 'Quiero preparar una entrevista');
  strictEqual(calls[0].args.p_fase, null);
  ok(r.respuesta.includes('situación–análisis–resultado'), 'responde al tema (entrevistas)');
  strictEqual(r.alumni[0].slug, 'ana-1');
  strictEqual(r.restantes, 4);
});

Deno.test('conversar: si el LLM falla → 503, sin plantillas, y libera la consulta', async () => {
  const { db } = fakeDb({
    orientador_reserve: () => ({ restantes: 1 }),
    orientador_context: () => ({ perfiles: [], publicaciones: [] }),
  });
  const service = fakeDb({ svc_orientador_release: () => null });
  await rejects(
    conversar(db, { mensajes: [{ rol: 'usuario', texto: 'hola' }] }, new MockEmbeddings(), broken, () => service.db),
    (e: { status?: number; code?: string }) => e.status === 503 && e.code === 'ai_unavailable',
  );
  strictEqual(service.calls.length, 1);
});

// ------------------------------------------------------------- proveedores -----
Deno.test('llmFromEnv: sin configurar o a medias → null; el mock solo si se pide', () => {
  const from = (env: Record<string, string>) => llmFromEnv((n) => env[n])?.name ?? null;
  strictEqual(from({}), null);
  strictEqual(from({ LLM_PROVIDER: 'mock' }), 'mock');
  strictEqual(from({ LLM_PROVIDER: 'mistral', LLM_API_KEY: 'k', LLM_MODEL: 'm' }), null);
  strictEqual(from({ LLM_PROVIDER: 'openai-compatible', LLM_API_KEY: 'k', LLM_MODEL: 'm' }), null, 'falta LLM_BASE_URL');
  strictEqual(from({ LLM_PROVIDER: 'anthropic', LLM_MODEL: 'm' }), null, 'falta LLM_API_KEY');
  strictEqual(from({ LLM_PROVIDER: 'anthropic', LLM_API_KEY: 'k', LLM_MODEL: 'm' }), 'anthropic:m');
  strictEqual(from({ LLM_PROVIDER: 'openai-compatible', LLM_API_KEY: 'k', LLM_MODEL: 'm', LLM_BASE_URL: 'https://x/v1' }),
    'openai-compatible:m');
});

/** Servidor local que hace de proveedor: guarda lo que recibe y contesta lo que se le diga. */
async function withServer(reply: () => Response, run: (url: string, got: { path: string; body: Any }[]) => Promise<void>) {
  const got: { path: string; body: Any }[] = [];
  const server = Deno.serve({ port: 0, hostname: '127.0.0.1', onListen: () => {} }, async (req) => {
    got.push({ path: new URL(req.url).pathname, body: await req.json() });
    return reply();
  });
  try {
    await run(`http://127.0.0.1:${server.addr.port}`, got);
  } finally {
    await server.shutdown();
  }
}

const charla = {
  mensajes: [
    { rol: 'usuario' as const, texto: '¿Qué hago en Fase I?' },
    { rol: 'orientador' as const, texto: 'Documenta tus proyectos.' },
    { rol: 'usuario' as const, texto: '¿Y para ir a Japón?' },
  ],
  pais: 'Japón', contexto: { publicaciones: [{ extracto: 'Mi año en Tokio' }], perfiles: [] },
};

Deno.test('openai-compatible: manda la conversación entera y lee texto o bloques con razonamiento', async () => {
  let content: unknown = 'Aprende japonés.';
  await withServer(() => Response.json({ choices: [{ message: { content } }] }), async (url, got) => {
    const llm = new OpenAiCompatibleLlm(`${url}/v1/`, 'k', 'm');
    strictEqual(await llm.chat(charla), 'Aprende japonés.');
    strictEqual(got[0].path, '/v1/chat/completions');
    deepStrictEqual(got[0].body.messages.map((m: Any) => m.role), ['system', 'user', 'assistant', 'user']);
    strictEqual(got[0].body.messages.at(-1).content, '¿Y para ir a Japón?');
    ok(got[0].body.messages[0].content.includes('Mi año en Tokio') && got[0].body.messages[0].content.includes('Japón'));
    content = [{ type: 'thinking', thinking: [{ type: 'text', text: 'privado' }] }, { type: 'text', text: 'Busca empresas en Osaka.' }];
    strictEqual(await llm.chat(charla), 'Busca empresas en Osaka.');
    content = null;
    await rejects(llm.chat(charla), /vacía/);
  });
});

Deno.test('anthropic: sin temperature, ignora el razonamiento y trata refusal como fallo', async () => {
  let body: unknown = { stop_reason: 'end_turn', content: [{ type: 'thinking', thinking: '' }, { type: 'text', text: 'Aprende japonés.' }] };
  await withServer(() => Response.json(body), async (url, got) => {
    const llm = new AnthropicLlm('k', 'm', url);
    strictEqual(await llm.chat(charla), 'Aprende japonés.');
    strictEqual(got[0].path, '/v1/messages');
    ok(!('temperature' in got[0].body));
    strictEqual(got[0].body.messages.length, 3);
    body = { stop_reason: 'refusal', content: [] };
    await rejects(llm.chat(charla), /refusal/);
  });
});

Deno.test('proveedor: un HTTP de error se propaga con su código', async () => {
  await withServer(() => new Response('clave mala', { status: 401 }), async (url) => {
    await rejects(new OpenAiCompatibleLlm(url, 'k', 'm').chat(charla), /LLM HTTP 401/);
    await rejects(new AnthropicLlm('k', 'm', url).chat(charla), /LLM HTTP 401/);
  });
});
