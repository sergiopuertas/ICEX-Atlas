import { deepStrictEqual, ok, strictEqual } from 'node:assert/strict';
import { appleAppSiteAssociation, assetLinks, describe, esc, parsePath, renderPage, route, type ShareConfig } from '../share/index.ts';
import { fakeDb } from './fake_db.ts';

const cfg: ShareConfig = {
  baseUrl: 'https://atlas.example.org',
  iosAppIds: ['TEAM123.es.icexalumni.atlas'],
  androidPackage: 'es.icexalumni.atlas',
  androidFingerprints: ['AA:BB'],
  appStoreUrl: 'https://apps.apple.com/app/id1',
  playStoreUrl: '',
  appScheme: 'es.icexalumni.atlas',
};

Deno.test('parsePath: solo rutas conocidas y ids razonables', () => {
  deepStrictEqual(parsePath('/p/01900000-0000-7000-8000-000000000001'), { tipo: 'post', id: '01900000-0000-7000-8000-000000000001' });
  deepStrictEqual(parsePath('/c/abc-123/'), { tipo: 'club', id: 'abc-123' });
  deepStrictEqual(parsePath('/u/ana-ortega'), { tipo: 'perfil', id: 'ana-ortega' });
  strictEqual(parsePath('/x/1234'), null);
  strictEqual(parsePath('/p/../../etc'), null);
});

Deno.test('describe: publicación, evento, restringida, club y perfil', () => {
  strictEqual(describe({ tipo: 'post', post_tipo: 'general', autor: 'Ana', extracto: 'Hola @Beto' }).title, 'Ana en ICEX Atlas');
  const ev = describe({ tipo: 'post', post_tipo: 'evento', autor: 'Ana', titulo: 'Afterwork', lugar: 'Madrid',
    fecha_inicio: '2027-01-14T18:30:00Z', extracto: 'Ven' });
  strictEqual(ev.title, 'Afterwork · Ana');
  ok(ev.description.includes('Madrid') && ev.description.includes('enero'), ev.description);
  const r = describe({ tipo: 'post', restringido: true });
  strictEqual(r.title, 'Publicación en ICEX Atlas');
  ok(!r.description.includes('Ana'));
  strictEqual(describe({ tipo: 'club', nombre: 'Club Lima', ciudad: 'Lima', pais: 'Perú', miembros_count: 1 }).description,
    'Club de ICEX Alumni en Lima, Perú · 1 miembro');
  strictEqual(describe({ tipo: 'perfil', nombre: 'Ana', cargo: 'CEO', empresa: 'ACS', promocion: 49 }).description,
    'CEO en ACS · 49ª promoción de becarios ICEX');
  strictEqual(describe(null).title, 'ICEX Atlas');
});

Deno.test('renderPage: etiquetas Open Graph, escapado y enlace a la app', () => {
  const html = renderPage(cfg, '/p/abc', { tipo: 'post', post_tipo: 'general', autor: '<script>x</script>', extracto: '"hola" & adiós' });
  ok(html.includes('<meta property="og:title" content="&lt;script&gt;x&lt;/script&gt; en ICEX Atlas">'));
  ok(html.includes('content="&quot;hola&quot; &amp; adiós"'));
  ok(html.includes('<meta property="og:url" content="https://atlas.example.org/p/abc">'));
  ok(html.includes('<meta property="og:image" content="https://atlas.example.org/og.png">'));
  ok(html.includes('href="es.icexalumni.atlas://atlas/p/abc"'));
  ok(html.includes('noindex'));
  ok(html.includes('App Store') && !html.includes('Google Play'), 'solo las tiendas configuradas');
  ok(!html.includes('<script>'));
  strictEqual(esc(`<a href='x'>`), '&lt;a href=&#39;x&#39;&gt;');
});

Deno.test('asociación de dominios para iOS y Android', () => {
  deepStrictEqual(appleAppSiteAssociation(cfg).applinks.details[0].appIDs, ['TEAM123.es.icexalumni.atlas']);
  deepStrictEqual(appleAppSiteAssociation(cfg).applinks.details[0].components.map((c) => c['/']), ['/p/*', '/c/*', '/u/*']);
  strictEqual(assetLinks(cfg)[0].target.sha256_cert_fingerprints[0], 'AA:BB');
  deepStrictEqual(assetLinks({ ...cfg, androidFingerprints: [] }), []);
});

Deno.test('route: pide la vista previa con service_role y sirve HTML con su tipo', async () => {
  const { db, calls } = fakeDb({
    svc_share_preview: (a) => a.p_id === 'no-existe' ? null : { tipo: 'club', nombre: 'Club Lima', ciudad: 'Lima', pais: 'Perú', miembros_count: 12 },
  });
  const r = await route(new Request('http://localhost/share/c/club-1'), db, cfg);
  strictEqual(r.status, 200);
  strictEqual(r.headers.get('Content-Type'), 'text/html; charset=utf-8');
  strictEqual(r.headers.get('X-Atlas-Content-Type'), 'text/html; charset=utf-8');
  ok((await r.text()).includes('Club Lima'));
  deepStrictEqual(calls[0], { fn: 'svc_share_preview', args: { p_tipo: 'club', p_id: 'club-1' } });

  strictEqual((await route(new Request('http://localhost/share/c/no-existe'), db, cfg)).status, 404);
  const aasa = await route(new Request('http://localhost/.well-known/apple-app-site-association'), db, cfg);
  strictEqual(aasa.headers.get('Content-Type'), 'application/json');
  strictEqual((await route(new Request('http://localhost/share/p/x1', { method: 'POST' }), db, cfg)).status, 405);
  const og = await route(new Request('http://localhost/share/og.png'), db, cfg);
  strictEqual(og.headers.get('Content-Type'), 'image/png');
  strictEqual((await og.arrayBuffer()).byteLength > 1000, true);
});
