#!/usr/bin/env python3
"""Genera la migración que endurece los pasatiempos (diciembre de 2026).

    python3 scripts/games/generate_hard_bank.py --out supabase/migrations/<ts>_pasatiempos_mas_dificiles.sql

- Sudokus 9×9 «mínimos»: se quitan pistas mientras la solución siga siendo única, hasta un
  objetivo de 22–25 pistas (los del banco inicial tenían 27–36).
- Tableros de «Sedes» de 9×9 con solución única.
- Lista completa de países (en español) para el autocompletado de «¿Qué mercado es?».

Determinista (semilla fija). Reutiliza los generadores de `generate_bank.py`.
"""
import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bank_data  # noqa: E402
from generate_bank import make_sedes, make_sudoku, sql_json, sql_str  # noqa: E402

SEED = 20261214

# Estados soberanos (ONU y observadores) más Kosovo y Taiwán, con su nombre corriente.
PAISES_ES = [w.replace('_', ' ') for w in """
Afganistán Albania Alemania Andorra Angola Antigua_y_Barbuda Arabia_Saudí Argelia Argentina
Armenia Australia Austria Azerbaiyán Bahamas Bangladés Barbados Baréin Bélgica Belice Benín Bielorrusia
Birmania Bolivia Bosnia_y_Herzegovina Botsuana Brasil Brunéi Bulgaria Burkina_Faso Burundi Bután
Cabo_Verde Camboya Camerún Canadá Catar Chad Chile China Chipre Colombia Comoras Congo Corea_del_Norte
Corea_del_Sur Costa_de_Marfil Costa_Rica Croacia Cuba Dinamarca Dominica Ecuador Egipto El_Salvador
Emiratos_Árabes_Unidos Eritrea Eslovaquia Eslovenia España Estados_Unidos Estonia Esuatini Etiopía
Filipinas Finlandia Fiyi Francia Gabón Gambia Georgia Ghana Granada Grecia Guatemala Guinea
Guinea-Bisáu Guinea_Ecuatorial Guyana Haití Honduras Hungría India Indonesia Irak Irán Irlanda Islandia
Islas_Marshall Islas_Salomón Israel Italia Jamaica Japón Jordania Kazajistán Kenia Kirguistán Kiribati
Kosovo Kuwait Laos Lesoto Letonia Líbano Liberia Libia Liechtenstein Lituania Luxemburgo Macedonia_del_Norte
Madagascar Malasia Malaui Maldivas Malí Malta Marruecos Mauricio Mauritania México Micronesia Moldavia
Mónaco Mongolia Montenegro Mozambique Namibia Nauru Nepal Nicaragua Níger Nigeria Noruega Nueva_Zelanda
Omán Países_Bajos Pakistán Palaos Palestina Panamá Papúa_Nueva_Guinea Paraguay Perú Polonia Portugal
Reino_Unido República_Centroafricana República_Checa República_Democrática_del_Congo República_Dominicana
Ruanda Rumanía Rusia Samoa San_Cristóbal_y_Nieves San_Marino San_Vicente_y_las_Granadinas Santa_Lucía
Santo_Tomé_y_Príncipe Senegal Serbia Seychelles Sierra_Leona Singapur Siria Somalia Sri_Lanka Sudáfrica
Sudán Sudán_del_Sur Suecia Suiza Surinam Tailandia Taiwán Tanzania Tayikistán Timor_Oriental Togo Tonga
Trinidad_y_Tobago Túnez Turkmenistán Turquía Tuvalu Ucrania Uganda Uruguay Uzbekistán Vanuatu
Vaticano Venezuela Vietnam Yemen Yibuti Zambia Zimbabue
""".split()]


def hard_sudoku(target, rng, tries=30):
    """El sudoku con menos pistas de varios intentos (quitar pistas depende del orden)."""
    best = None
    for _ in range(tries):
        givens, sol = make_sudoku(9, 3, 3, target, rng)
        n = sum(1 for ch in givens if ch != '0')
        if best is None or n < best[0]:
            best = (n, givens, sol)
        if n <= target:
            break
    return best[1], best[2]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--sudoku', type=int, default=36)
    ap.add_argument('--sedes9', type=int, default=18)
    args = ap.parse_args()
    rng = random.Random(SEED)
    rows = []
    for i in range(args.sudoku):
        clues, dif = [(25, 3), (23, 4), (22, 4)][i % 3]
        givens, sol = hard_sudoku(clues, rng)
        rows.append(('sudoku', f'sudoku9-{i + 101:03d}', False, dif,
                     {'size': 9, 'box_rows': 3, 'box_cols': 3, 'givens': givens}, {'grid': sol}))
        print(f'sudoku {i + 1}: {sum(1 for ch in givens if ch != "0")} pistas', file=sys.stderr)
    for i in range(args.sedes9):
        regions, perm = make_sedes(9, rng, attempts=400)
        rows.append(('sedes', f'sedes9-{i + 101:03d}', True, 4,
                     {'size': 9, 'regions': regions}, {'queens': perm}))
        print(f'sedes9 {i + 1}', file=sys.stderr)

    answers = {c[0] for c in bank_data.COUNTRIES}
    missing = answers - set(PAISES_ES)
    if missing:
        raise SystemExit(f'Faltan respuestas de «mercado» en la lista: {missing}')

    with open(args.out, 'w', encoding='utf-8') as f:
        f.write('-- (GENERADO por scripts/games/generate_hard_bank.py: no editar a mano.)\n')
        f.write('-- Tableros más difíciles: sudokus 9×9 de 22–25 pistas y «Sedes» de 9×9.\n')
        f.write('insert into games.bank (kind, ref, tematica, dificultad, contenido, solucion) values\n')
        f.write(',\n'.join(
            f'  ({sql_str(k)}, {sql_str(ref)}, {str(t).lower()}, {d}, {sql_json(c)}, {sql_json(s)})'
            for (k, ref, t, d, c, s) in rows))
        f.write('\non conflict (ref) do nothing;\n\n')
        f.write('-- Lista completa de países para el autocompletado de «¿Qué mercado es?».\n')
        f.write('create table if not exists games.paises (nombre text primary key);\n')
        f.write('alter table games.paises enable row level security;\n')
        f.write('revoke all on games.paises from public, anon, authenticated;\n')
        f.write('insert into games.paises (nombre) values\n')
        f.write(',\n'.join(f'  ({sql_str(p)})' for p in sorted(PAISES_ES)))
        f.write('\non conflict (nombre) do nothing;\n')
    print(json.dumps({'filas': len(rows), 'paises': len(PAISES_ES)}), file=sys.stderr)


if __name__ == '__main__':
    main()
