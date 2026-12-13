"""Genera la migración con el diccionario de ciudades y países para situar perfiles en el mapa.

Datos: GeoNames (https://www.geonames.org, CC BY 4.0) vía el paquete `geonamescache`, y nombres
de países en español de `pycountry` (iso-codes). Solo hace falta para regenerar la migración:

    pip download geonamescache pycountry --no-deps -d /tmp/geo
    (descomprimir ambos .whl en /tmp/geo/x)
    python3 scripts/geo/build_cities_migration.py /tmp/geo/x > supabase/migrations/<fecha>_geo_ciudades.sql
"""

import gettext
import json
import re
import sys
import unicodedata
from pathlib import Path

ALT_MIN_POP = 200_000  # nombres alternativos (exónimos: Londres, Pekín...) solo de ciudades grandes
EXTRA_COUNTRIES = {'ES'}  # en España también pueblos desde 5.000 habitantes

# Formas habituales que no salen en ISO 3166.
COUNTRY_ALIASES = {
    'EEUU': 'US', 'EE UU': 'US', 'EE.UU.': 'US', 'USA': 'US', 'Estados Unidos': 'US',
    'Estados Unidos de América': 'US', 'UK': 'GB', 'Reino Unido': 'GB', 'Inglaterra': 'GB',
    'Escocia': 'GB', 'Gales': 'GB', 'Gran Bretaña': 'GB', 'Holanda': 'NL', 'Países Bajos': 'NL',
    'Corea del Sur': 'KR', 'Corea': 'KR', 'Corea del Norte': 'KP', 'Rusia': 'RU',
    'Emiratos': 'AE', 'Emiratos Árabes': 'AE', 'Emiratos Árabes Unidos': 'AE', 'EAU': 'AE',
    'Chequia': 'CZ', 'República Checa': 'CZ', 'Vietnam': 'VN', 'Irán': 'IR', 'Siria': 'SY',
    'Taiwán': 'TW', 'Bolivia': 'BO', 'Venezuela': 'VE', 'Tanzania': 'TZ', 'Moldavia': 'MD',
    'Laos': 'LA', 'Costa de Marfil': 'CI', 'Turquía': 'TR', 'Macedonia': 'MK',
    'Macedonia del Norte': 'MK', 'Hong Kong': 'HK', 'Arabia': 'SA', 'Arabia Saudí': 'SA',
    'Arabia Saudita': 'SA', 'Catar': 'QA', 'Qatar': 'QA', 'Sudáfrica': 'ZA', 'Birmania': 'MM',
    'Congo': 'CG', 'RDC': 'CD', 'República Dominicana': 'DO', 'Palestina': 'PS',
}


def key(s: str) -> str:
    s = unicodedata.normalize('NFKD', s.lower())
    s = ''.join(c for c in s if not unicodedata.combining(c))
    return re.sub(r'[^a-z0-9]+', ' ', s).strip()


def latin(s: str) -> bool:
    return s[:1].isupper() and all(ord(c) < 0x250 or c in "ʼ’" for c in s)


def clean(s: str) -> str:
    return s.replace('\t', ' ').replace('\n', ' ').replace('$', '')


def main(root: str) -> None:
    data = Path(root) / 'geonamescache' / 'data'
    cities = list(json.loads((data / 'cities15000.json').read_text()).values())
    seen = {c['geonameid'] for c in cities}
    for c in json.loads((data / 'cities5000.json').read_text()).values():
        if c['countrycode'] in EXTRA_COUNTRIES and c['geonameid'] not in seen:
            cities.append(c)

    best: dict[tuple[str, str], tuple[str, float, float, int]] = {}
    for c in cities:
        names = {c['name']}
        if c['population'] >= ALT_MIN_POP:
            names |= {a for a in c['alternatenames'] if latin(a)}
        for n in names:
            k = (key(n), c['countrycode'])
            if not k[0] or len(k[0]) > 60:
                continue
            pop = c['population'] // 1000
            if k not in best or best[k][3] < pop:
                best[k] = (clean(n), round(c['latitude'], 3), round(c['longitude'], 3), pop)

    countries = json.loads((data / 'countries.json').read_text())
    es = gettext.translation('iso3166-1', Path(root) / 'pycountry' / 'locales', languages=['es'])
    iso = json.loads((Path(root) / 'pycountry' / 'databases' / 'iso3166-1.json').read_text())
    names: dict[str, str] = {}
    for c in iso['3166-1']:
        code = c['alpha_2']
        for field in ('name', 'common_name', 'official_name'):
            if field in c:
                for n in (c[field], es.gettext(c[field])):
                    names.setdefault(key(n), code)
                    # «Corea, República de» → «Corea»
                    names.setdefault(key(n.split(',')[0]), code)
        names.setdefault(key(code), code)
        names.setdefault(key(c['alpha_3']), code)
    for c in countries.values():
        names.setdefault(key(c['name']), c['iso'])
    for alias, code in COUNTRY_ALIASES.items():
        names[key(alias)] = code

    by_country: dict[str, tuple[float, float, int]] = {}
    capitals = {c['iso']: key(c['capital']) for c in countries.values() if c.get('capital')}
    for (k, cc), (_, lat, lng, pop) in best.items():
        is_cap = capitals.get(cc) == k
        score = (1 if is_cap else 0, pop)
        cur = by_country.get(cc)
        if cur is None or score > cur[2]:
            by_country[cc] = (lat, lng, score)

    out = sys.stdout
    out.write(HEADER)
    out.write('insert into geo.ciudades (nombre, pais_code, lat, lng, pob)\n')
    out.write('select distinct on (geo.norm(f[1]), f[2]) geo.norm(f[1]), f[2], f[3]::real, f[4]::real, f[5]::int\n')
    out.write("  from (select string_to_array(l, E'\\t') f from regexp_split_to_table($d$\n")
    for (_, cc), (n, lat, lng, pop) in sorted(best.items()):
        out.write(f'{n}\t{cc}\t{lat}\t{lng}\t{pop}\n')
    out.write("$d$, E'\\n') l where l <> '') x\n")
    out.write(' order by geo.norm(f[1]), f[2], f[5]::int desc\n')
    out.write('on conflict do nothing;\n\n')

    out.write('insert into geo.paises (nombre, pais_code)\n')
    out.write("select distinct on (geo.norm(f[1])) geo.norm(f[1]), f[2]\n")
    out.write("  from (select string_to_array(l, E'\\t') f from regexp_split_to_table($d$\n")
    for n, cc in sorted(names.items()):
        if n:
            out.write(f'{clean(n)}\t{cc}\n')
    out.write("$d$, E'\\n') l where l <> '') x\n")
    out.write("on conflict do nothing;\n\n")

    out.write('insert into geo.centro_pais (pais_code, lat, lng) values\n')
    out.write(',\n'.join(f"  ('{cc}', {lat}, {lng})" for cc, (lat, lng, _) in sorted(by_country.items())))
    out.write('\non conflict do nothing;\n\n')
    out.write(FOOTER)


HEADER = open(Path(__file__).with_name('header.sql')).read()
FOOTER = open(Path(__file__).with_name('footer.sql')).read()

if __name__ == '__main__':
    main(sys.argv[1])
