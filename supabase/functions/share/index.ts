// share · páginas públicas de los enlaces compartidos fuera de la app (sin JWT: verify_jwt = false).
//   GET /p/<post_id>   publicación, evento u oferta
//   GET /c/<club_id>   club
//   GET /u/<slug>      perfil
//   GET /og.png        imagen de la tarjeta de vista previa
//   GET /.well-known/apple-app-site-association · /.well-known/assetlinks.json
// WhatsApp, LinkedIn, Mail o Slack leen las etiquetas Open Graph para pintar la vista previa.
// En el móvil con la app instalada el enlace abre la app (Universal Links / App Links); si no,
// esta página explica qué es y enlaza a las tiendas. La red es privada: solo se enseña lo que
// devuelve api.svc_share_preview (ver su migración) y nunca imágenes de Storage.
//
// Se sirve en un dominio propio (SHARE_BASE_URL, p. ej. https://atlas.icex-alumni.com) a través
// de un proxy fino (scripts/deploy/share_proxy_worker.js): las rutas /.well-known tienen que
// estar en la raíz del dominio, y Supabase solo sirve HTML con dominio propio. El tipo real de
// cada respuesta va también en X-Atlas-Content-Type para que el proxy lo restaure.
import { log } from '../_shared/http.ts';
import { type Db, serviceClient } from '../_shared/supabase.ts';

export interface ShareConfig {
  baseUrl: string;
  /** «TEAMID.es.icexalumni.atlas» (uno o varios, separados por comas). */
  iosAppIds: string[];
  androidPackage: string;
  /** Huellas SHA-256 del certificado de firma de Android (Play App Signing y subida). */
  androidFingerprints: string[];
  appStoreUrl: string;
  playStoreUrl: string;
  /** Esquema propio de la app, para «Abrir en la app» cuando el enlace no la abre solo. */
  appScheme: string;
}

export function configFromEnv(): ShareConfig {
  const list = (k: string) => (Deno.env.get(k) ?? '').split(',').map((s) => s.trim()).filter(Boolean);
  return {
    baseUrl: (Deno.env.get('SHARE_BASE_URL') ?? 'https://atlas.icex-alumni.com').replace(/\/+$/, ''),
    iosAppIds: list('IOS_APP_IDS'),
    androidPackage: Deno.env.get('ANDROID_PACKAGE') ?? 'es.icexalumni.atlas',
    androidFingerprints: list('ANDROID_SHA256_CERT_FINGERPRINTS'),
    appStoreUrl: Deno.env.get('APP_STORE_URL') ?? '',
    playStoreUrl: Deno.env.get('PLAY_STORE_URL') ?? '',
    appScheme: Deno.env.get('APP_SCHEME') ?? 'es.icexalumni.atlas',
  };
}

type Preview = Record<string, unknown> & { tipo: string };

/** Rutas que abren la app (las mismas en AASA y assetlinks, y en DeepLinks de la app). */
export const APP_PATHS = ['/p/*', '/c/*', '/u/*'];

const ESC: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
export const esc = (s: unknown) => String(s ?? '').replace(/[&<>"']/g, (c) => ESC[c]);

const fechaLarga = (iso: unknown) => {
  if (typeof iso !== 'string') return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return new Intl.DateTimeFormat('es-ES', {
    weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid',
  }).format(d);
};

const TIPOS: Record<string, string> = {
  evento: 'Evento', oportunidad_laboral: 'Oferta', logro: 'Logro', novedad_oficial: 'Novedad de ICEX Alumni',
};

/** Título y descripción de la tarjeta. Pura: se prueba sin red. */
export function describe(p: Preview | null): { title: string; description: string; kind: string } {
  const generic = { title: 'ICEX Atlas', description: 'La red profesional privada de ICEX Alumni.', kind: 'ICEX Atlas' };
  if (!p) return generic;
  switch (p.tipo) {
    case 'post': {
      if (p.restringido) {
        return { title: 'Publicación en ICEX Atlas', description: 'Solo para socios de ICEX Alumni. Ábrela en la app.', kind: 'Publicación' };
      }
      const tipo = TIPOS[String(p.post_tipo)] ?? 'Publicación';
      const autor = String(p.autor ?? 'Un alumni');
      if (p.post_tipo === 'evento' || p.post_tipo === 'oportunidad_laboral') {
        const cuando = fechaLarga(p.fecha_inicio);
        const donde = p.lugar ? String(p.lugar) : '';
        const meta = [cuando, donde].filter(Boolean).join(' · ');
        return {
          title: `${p.titulo ? String(p.titulo) : tipo} · ${autor}`,
          description: [meta, String(p.extracto ?? '')].filter(Boolean).join(' — '),
          kind: tipo,
        };
      }
      return { title: `${autor} en ICEX Atlas`, description: String(p.extracto ?? ''), kind: tipo };
    }
    case 'club': {
      const n = Number(p.miembros_count ?? 0);
      return {
        title: String(p.nombre),
        description: `Club de ICEX Alumni en ${[p.ciudad, p.pais].filter(Boolean).join(', ')} · ${n} ${n === 1 ? 'miembro' : 'miembros'}`,
        kind: 'Club',
      };
    }
    case 'perfil': {
      const puesto = [p.cargo, p.empresa].filter(Boolean).join(' en ');
      const promo = p.promocion ? `${p.promocion}ª promoción de becarios ICEX` : 'Alumni de ICEX';
      return { title: String(p.nombre), description: [puesto, promo].filter(Boolean).join(' · '), kind: 'Perfil' };
    }
    default:
      return generic;
  }
}

/** Página HTML con la tarjeta Open Graph y botones para abrir la app o descargarla. */
export function renderPage(cfg: ShareConfig, path: string, p: Preview | null): string {
  const { title, description, kind } = describe(p);
  const url = `${cfg.baseUrl}${path}`;
  const image = `${cfg.baseUrl}/og.png`;
  // es.icexalumni.atlas://atlas/p/<id> → la app lo traduce a su ruta interna.
  const appLink = `${cfg.appScheme}://atlas${path}`;
  const stores = [
    cfg.appStoreUrl && `<a class="btn ghost" href="${esc(cfg.appStoreUrl)}">App Store</a>`,
    cfg.playStoreUrl && `<a class="btn ghost" href="${esc(cfg.playStoreUrl)}">Google Play</a>`,
  ].filter(Boolean).join('');
  return `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
<meta name="robots" content="noindex, nofollow">
<link rel="canonical" href="${esc(url)}">
<meta property="og:site_name" content="ICEX Atlas">
<meta property="og:locale" content="es_ES">
<meta property="og:type" content="${p?.tipo === 'perfil' ? 'profile' : 'article'}">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(description)}">
<meta property="og:url" content="${esc(url)}">
<meta property="og:image" content="${esc(image)}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="ICEX Atlas, la red profesional de ICEX Alumni">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${esc(title)}">
<meta name="twitter:description" content="${esc(description)}">
<meta name="twitter:image" content="${esc(image)}">
<meta name="theme-color" content="#EB1C0A">
<style>
  :root { color-scheme: light; --red: #EB1C0A; --ink: #1a1a1a; --muted: #6e6e6e; --line: #ececec; }
  * { box-sizing: border-box; }
  body { margin: 0; font: 16px/1.5 -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
         color: var(--ink); background: #f6f6f6; display: flex; min-height: 100vh; align-items: center; justify-content: center; }
  main { width: min(520px, 100% - 32px); background: #fff; border: 1px solid var(--line); border-radius: 20px;
         overflow: hidden; box-shadow: 0 10px 30px rgba(0,0,0,.06); }
  .band { height: 6px; background: var(--red); }
  .body { padding: 28px; }
  .kind { font-size: 13px; font-weight: 600; letter-spacing: .04em; text-transform: uppercase; color: var(--red); }
  h1 { font-size: 24px; line-height: 1.25; margin: 6px 0 10px; }
  p { margin: 0 0 22px; color: var(--muted); white-space: pre-line; }
  .btn { display: inline-block; padding: 12px 18px; border-radius: 999px; background: var(--red); color: #fff;
         text-decoration: none; font-weight: 600; margin: 0 8px 8px 0; }
  .btn.ghost { background: #fff; color: var(--ink); border: 1px solid var(--line); }
  footer { padding: 14px 28px; border-top: 1px solid var(--line); font-size: 13px; color: var(--muted); }
</style>
</head>
<body>
<main>
  <div class="band"></div>
  <div class="body">
    <div class="kind">${esc(kind)}</div>
    <h1>${esc(title)}</h1>
    ${description ? `<p>${esc(description)}</p>` : ''}
    <a class="btn" href="${esc(appLink)}">Abrir en ICEX Atlas</a>${stores}
  </div>
  <footer>ICEX Atlas es la red profesional privada de los socios de ICEX Alumni.</footer>
</main>
</body>
</html>`;
}

export function appleAppSiteAssociation(cfg: ShareConfig) {
  return {
    applinks: {
      details: [{ appIDs: cfg.iosAppIds, components: APP_PATHS.map((p) => ({ '/': p })) }],
    },
  };
}

export function assetLinks(cfg: ShareConfig) {
  if (!cfg.androidFingerprints.length) return [];
  return [{
    relation: ['delegate_permission/common.handle_all_urls'],
    target: { namespace: 'android_app', package_name: cfg.androidPackage, sha256_cert_fingerprints: cfg.androidFingerprints },
  }];
}

/** Ruta pública → (tipo, id) para api.svc_share_preview. */
export function parsePath(path: string): { tipo: 'post' | 'club' | 'perfil'; id: string } | null {
  const m = path.match(/^\/(p|c|u)\/([A-Za-z0-9-]{3,80})\/?$/);
  if (!m) return null;
  return { tipo: m[1] === 'p' ? 'post' : m[1] === 'c' ? 'club' : 'perfil', id: m[2] };
}

const respond = (body: BodyInit, type: string, status = 200, cache = 'public, max-age=300') =>
  new Response(body, {
    status,
    headers: { 'Content-Type': type, 'X-Atlas-Content-Type': type, 'Cache-Control': cache, 'X-Content-Type-Options': 'nosniff' },
  });

let ogImage: Uint8Array | null = null;

export async function route(req: Request, db: Db, cfg: ShareConfig): Promise<Response> {
  if (req.method !== 'GET' && req.method !== 'HEAD') return respond('Método no permitido', 'text/plain; charset=utf-8', 405);
  // Supabase entrega la ruta como /share/…; detrás del proxy del dominio propio llega igual.
  const path = new URL(req.url).pathname.replace(/^\/(functions\/v1\/)?share(?=\/|$)/, '') || '/';

  if (path === '/.well-known/apple-app-site-association') {
    return respond(JSON.stringify(appleAppSiteAssociation(cfg)), 'application/json', 200, 'public, max-age=3600');
  }
  if (path === '/.well-known/assetlinks.json') {
    return respond(JSON.stringify(assetLinks(cfg)), 'application/json', 200, 'public, max-age=3600');
  }
  if (path === '/og.png') {
    ogImage ??= await Deno.readFile(new URL('./og.png', import.meta.url));
    return respond(ogImage.slice(), 'image/png', 200, 'public, max-age=86400');
  }

  const target = parsePath(path);
  if (!target) {
    return respond(renderPage(cfg, '', null), 'text/html; charset=utf-8', path === '/' ? 200 : 404);
  }
  const { data, error } = await db.rpc('svc_share_preview', { p_tipo: target.tipo, p_id: target.id });
  if (error) {
    log('share_preview_error', { tipo: target.tipo, code: error.code ?? '' });
    return respond(renderPage(cfg, path, null), 'text/html; charset=utf-8', 200, 'no-store');
  }
  log('share_preview', { tipo: target.tipo, found: data != null });
  return respond(renderPage(cfg, path, (data as Preview | null) ?? null), 'text/html; charset=utf-8', data ? 200 : 404);
}

if (import.meta.main) {
  const cfg = configFromEnv();
  Deno.serve({ port: Number(Deno.env.get('FN_PORT') ?? 8000) }, (req) => route(req, serviceClient(), cfg));
}
