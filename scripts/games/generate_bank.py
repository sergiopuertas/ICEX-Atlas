#!/usr/bin/env python3
"""Genera el banco inicial de los pasatiempos como migración SQL.

Desde D-048 los pasatiempos se generan solos en la base de datos (`games.prepare_next()`):
este banco es solo el respaldo y no hace falta ampliarlo.

    python3 scripts/games/generate_bank.py --out supabase/migrations/<ts>_games_bank.sql

- Sudokus 9×9 y 6×6 y tableros de «Sedes» con SOLUCIÓN ÚNICA (se comprueba con un
  solucionador que cuenta soluciones hasta 2).
- Crucigramas libres (las palabras se cruzan, no todas las casillas se usan) con las
  palabras y pistas de `bank_data.py`.
- «¿Qué mercado es?» y parejas de «Memoria» desde `bank_data.py`.

Es determinista (semilla fija): volver a ejecutarlo produce el mismo fichero. Cada día,
`games.ensure_day()` elige un elemento del banco y lo transforma (permutar dígitos, filas
y columnas, rotar o reflejar el tablero), así que con unas decenas de tableros base hay
meses de pasatiempos distintos sin repetir.
"""
import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bank_data  # noqa: E402

SEED = 20261212


# ----------------------------------------------------------------------------- sudoku --
def sudoku_candidates(grid, n, br, bc, i):
    r, c = divmod(i, n)
    used = set()
    for k in range(n):
        used.add(grid[r * n + k])
        used.add(grid[k * n + c])
    r0, c0 = (r // br) * br, (c // bc) * bc
    for dr in range(br):
        for dc in range(bc):
            used.add(grid[(r0 + dr) * n + c0 + dc])
    return [d for d in range(1, n + 1) if d not in used]


def sudoku_count(grid, n, br, bc, limit=2):
    """Cuenta soluciones (hasta `limit`) eligiendo siempre la casilla con menos opciones."""
    best, best_c = None, None
    for i, v in enumerate(grid):
        if v == 0:
            c = sudoku_candidates(grid, n, br, bc, i)
            if not c:
                return 0
            if best is None or len(c) < len(best_c):
                best, best_c = i, c
                if len(c) == 1:
                    break
    if best is None:
        return 1
    total = 0
    for d in best_c:
        grid[best] = d
        total += sudoku_count(grid, n, br, bc, limit - total)
        grid[best] = 0
        if total >= limit:
            break
    return total


def sudoku_fill(grid, n, br, bc, rng):
    try:
        i = grid.index(0)
    except ValueError:
        return True
    c = sudoku_candidates(grid, n, br, bc, i)
    rng.shuffle(c)
    for d in c:
        grid[i] = d
        if sudoku_fill(grid, n, br, bc, rng):
            return True
    grid[i] = 0
    return False


def make_sudoku(n, br, bc, target_clues, rng):
    full = [0] * (n * n)
    sudoku_fill(full, n, br, bc, rng)
    puzzle = full[:]
    order = list(range(n * n))
    rng.shuffle(order)
    for i in order:
        if sum(1 for v in puzzle if v) <= target_clues:
            break
        keep = puzzle[i]
        puzzle[i] = 0
        if sudoku_count(puzzle[:], n, br, bc) != 1:
            puzzle[i] = keep
    return ''.join(map(str, puzzle)), ''.join(map(str, full))


# ------------------------------------------------------------------------------ sedes --
def sedes_count(regions, n, limit=2):
    """Soluciones: una sede por fila, columna y región, sin tocarse (ni en diagonal)."""
    cols_used, regs_used = set(), set()
    placed = []
    count = 0

    def rec(r):
        nonlocal count
        if r == n:
            count += 1
            return
        for c in range(n):
            if c in cols_used:
                continue
            reg = regions[r * n + c]
            if reg in regs_used:
                continue
            if placed and abs(placed[-1] - c) <= 1:
                continue
            cols_used.add(c)
            regs_used.add(reg)
            placed.append(c)
            rec(r + 1)
            placed.pop()
            cols_used.discard(c)
            regs_used.discard(reg)
            if count >= limit:
                return

    rec(0)
    return count


def make_sedes(n, rng, attempts=200):
    letters = 'abcdefghij'
    for _ in range(attempts):
        # Sedes sin tocarse: permutación con columnas consecutivas separadas al menos 2.
        while True:
            perm = list(range(n))
            rng.shuffle(perm)
            if all(abs(perm[i] - perm[i + 1]) > 1 for i in range(n - 1)):
                break
        owner = [-1] * (n * n)
        frontier = {}
        for k, c in enumerate(perm):
            owner[k * n + c] = k
        def nbrs(i):
            r, c = divmod(i, n)
            for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                rr, cc = r + dr, c + dc
                if 0 <= rr < n and 0 <= cc < n:
                    yield rr * n + cc
        for i, o in enumerate(owner):
            if o >= 0:
                for j in nbrs(i):
                    if owner[j] < 0:
                        frontier.setdefault(o, set()).add(j)
        # Crecimiento con pesos desiguales: regiones de tamaños variados (más interesante).
        weights = [rng.uniform(0.3, 3.0) for _ in range(n)]
        while any(o < 0 for o in owner):
            alive = [k for k in range(n) if frontier.get(k)]
            k = rng.choices(alive, [weights[a] for a in alive])[0]
            j = rng.choice(sorted(frontier[k]))
            for f in frontier.values():
                f.discard(j)
            if owner[j] >= 0:
                continue
            owner[j] = k
            for m in nbrs(j):
                if owner[m] < 0:
                    frontier[k].add(m)
        # Ajuste por escalada: mover casillas de frontera entre regiones mientras baje el
        # número de soluciones (sin tocar las sedes de la solución ni partir regiones).
        queens = {k * n + c for k, c in enumerate(perm)}

        def connected(k):
            cells = [i for i, o in enumerate(owner) if o == k]
            if not cells:
                return False
            seen, todo = {cells[0]}, [cells[0]]
            while todo:
                i = todo.pop()
                for j in nbrs(i):
                    if owner[j] == k and j not in seen:
                        seen.add(j)
                        todo.append(j)
            return len(seen) == len(cells)

        def count():
            return sedes_count(''.join(letters[o] for o in owner), n, limit=60)

        cur = count()
        for _ in range(1500):
            if cur == 1:
                break
            i = rng.randrange(n * n)
            if i in queens:
                continue
            options = [owner[j] for j in nbrs(i) if owner[j] != owner[i]]
            if not options:
                continue
            old, new = owner[i], rng.choice(options)
            owner[i] = new
            if not connected(old):
                owner[i] = old
                continue
            c2 = count()
            if c2 <= cur and c2 >= 1:
                cur = c2
            else:
                owner[i] = old
        if cur == 1:
            return ''.join(letters[o] for o in owner), perm
    raise RuntimeError(f'Sin tablero único de {n}×{n}')


# ------------------------------------------------------------------------- crucigrama --
def normalize(word):
    table = str.maketrans('ÁÉÍÓÚÜ', 'AEIOUU')
    return word.upper().translate(table)


def place_ok(grid, rows, cols, word, r, c, dr, dc, dirs=None):
    """Encaja si no se sale, respeta letras ya puestas, cruza al menos una y no se pega a otras."""
    er, ec = r + dr * (len(word) - 1), c + dc * (len(word) - 1)
    if r < 0 or c < 0 or er >= rows or ec >= cols:
        return False
    br, bc = r - dr, c - dc
    if 0 <= br < rows and 0 <= bc < cols and grid[br][bc]:
        return False
    ar, ac = er + dr, ec + dc
    if 0 <= ar < rows and 0 <= ac < cols and grid[ar][ac]:
        return False
    crosses = 0
    for k, ch in enumerate(word):
        rr, cc = r + dr * k, c + dc * k
        cur = grid[rr][cc]
        if cur:
            if cur != ch or (dirs is not None and (dr, dc) in dirs.get((rr, cc), ())):
                return False
            crosses += 1
        else:
            # Casilla nueva: sin vecinos en perpendicular (evita palabras accidentales).
            for sr, sc in ((dc, dr), (-dc, -dr)):
                nr, nc = rr + sr, cc + sc
                if 0 <= nr < rows and 0 <= nc < cols and grid[nr][nc]:
                    return False
    return crosses > 0


def make_crossword(words, rng, rows=8, cols=8, target=8, tries=60):
    best = None
    for _ in range(tries):
        pool = words[:]
        rng.shuffle(pool)
        grid = [[''] * cols for _ in range(rows)]
        seed = next(w for w in pool if 6 <= len(w[0]) <= cols)
        pool.remove(seed)
        r0 = rng.randrange(1, rows - 1)
        c0 = rng.randrange(0, cols - len(seed[0]) + 1)
        placed = [(seed, r0, c0, 0, 1)]
        dirs = {}
        for k, ch in enumerate(seed[0]):
            grid[r0][c0 + k] = ch
            dirs.setdefault((r0, c0 + k), set()).add((0, 1))
        for w in pool:
            if len(placed) >= target:
                break
            ans = w[0]
            if len(ans) > max(rows, cols):
                continue
            options = []
            for (pw, pr, pc, pdr, pdc) in placed:
                for i, ch in enumerate(pw[0]):
                    for j, ch2 in enumerate(ans):
                        if ch != ch2:
                            continue
                        dr, dc = pdc, pdr   # perpendicular a la palabra cruzada
                        r = pr + pdr * i - dr * j
                        c = pc + pdc * i - dc * j
                        if place_ok(grid, rows, cols, ans, r, c, dr, dc, dirs):
                            options.append((r, c, dr, dc))
            if not options:
                continue
            r, c, dr, dc = rng.choice(options)
            for k, ch in enumerate(ans):
                grid[r + dr * k][c + dc * k] = ch
                dirs.setdefault((r + dr * k, c + dc * k), set()).add((dr, dc))
            placed.append((w, r, c, dr, dc))
        filled = sum(1 for row in grid for x in row if x)
        score = len(placed) * 100 + filled
        if len(placed) >= target - 1 and (best is None or score > best[0]):
            best = (score, placed)
    if best is None:
        return None
    placed = best[1]
    # Numeración clásica: por orden de lectura de la casilla inicial.
    starts = sorted({(r, c) for (_, r, c, _, _) in placed})
    num = {s: i + 1 for i, s in enumerate(starts)}
    out = sorted(placed, key=lambda p: (p[3], num[(p[1], p[2])]))   # horizontales primero
    return [{'n': num[(r, c)], 'dir': 'H' if dc else 'V', 'row': r, 'col': c,
             'len': len(w[0]), 'clue': w[1], 'answer': w[0]} for (w, r, c, dr, dc) in out]


# --------------------------------------------------------------------------------- SQL --
def sql_str(s):
    return "'" + s.replace("'", "''") + "'"


def sql_json(o):
    return sql_str(json.dumps(o, ensure_ascii=False, separators=(',', ':'))) + '::jsonb'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--sudoku9', type=int, default=36)
    ap.add_argument('--sudoku6', type=int, default=24)
    ap.add_argument('--sedes', type=int, default=36)
    ap.add_argument('--crucigramas', type=int, default=40)
    args = ap.parse_args()
    rng = random.Random(SEED)
    rows = []

    for i in range(args.sudoku9):
        clues, dif = [(36, 1), (31, 2), (27, 3)][i % 3]
        givens, sol = make_sudoku(9, 3, 3, clues, rng)
        rows.append(('sudoku', f'sudoku9-{i + 1:03d}', False, dif,
                     {'size': 9, 'box_rows': 3, 'box_cols': 3, 'givens': givens}, {'grid': sol}))
    for i in range(args.sudoku6):
        givens, sol = make_sudoku(6, 2, 3, 12, rng)
        rows.append(('sudoku', f'sudoku6-{i + 1:03d}', False, 1,
                     {'size': 6, 'box_rows': 2, 'box_cols': 3, 'givens': givens}, {'grid': sol}))
    for i in range(args.sedes):
        n = (6, 7, 8)[i % 3]
        regions, perm = make_sedes(n, rng)
        rows.append(('sedes', f'sedes{n}-{i + 1:03d}', True, n - 5,
                     {'size': n, 'regions': regions}, {'queens': perm}))

    words = [(normalize(a), clue, theme) for (a, clue, theme) in bank_data.WORDS]
    themed = [w for w in words if w[2]]
    general = [w for w in words if not w[2]]
    usage = {w[0]: 0 for w in words}
    made = 0
    while made < args.crucigramas:
        # Menos usadas primero: el banco se reparte entre todos los crucigramas.
        pool = sorted(themed, key=lambda w: (usage[w[0]], rng.random()))[:60] + \
            sorted(general, key=lambda w: (usage[w[0]], rng.random()))[:10]
        cw = make_crossword(pool, rng)
        if cw is None:
            continue
        for w in cw:
            usage[w['answer']] += 1
        made += 1
        rows.append(('crucigrama', f'crucigrama-{made:03d}', True, 2,
                     {'rows': 8, 'cols': 8,
                      'words': [{k: v for k, v in w.items() if k != 'answer'} for w in cw]},
                     {'answers': [w['answer'] for w in cw]}))

    for (name, aliases, hints) in bank_data.COUNTRIES:
        rows.append(('mercado', 'mercado-' + normalize(name).replace(' ', '-').lower(), True, 2,
                     {'pistas': hints}, {'nombre': name, 'alias': sorted({normalize(a) for a in aliases})}))
    for (flag, country, capital) in bank_data.MEMORY_PAIRS:
        rows.append(('memoria', 'memoria-' + normalize(country).replace(' ', '-').lower(), True, 1,
                     {'bandera': flag, 'pais': country, 'capital': capital}, {}))

    with open(args.out, 'w', encoding='utf-8') as f:
        f.write('-- =============================================================================\n')
        f.write('-- ICEX Atlas · banco inicial de pasatiempos (GENERADO por scripts/games/generate_bank.py)\n')
        f.write('-- No editar a mano: añade contenido en bank_data.py y genera una migración nueva.\n')
        f.write('-- =============================================================================\n\n')
        f.write('insert into games.bank (kind, ref, tematica, dificultad, contenido, solucion) values\n')
        f.write(',\n'.join(
            f'  ({sql_str(k)}, {sql_str(ref)}, {str(t).lower()}, {d}, {sql_json(c)}, {sql_json(s)})'
            for (k, ref, t, d, c, s) in rows))
        f.write('\non conflict (ref) do nothing;\n')
    counts = {}
    for r in rows:
        counts[r[0]] = counts.get(r[0], 0) + 1
    print(json.dumps(counts), file=sys.stderr)


if __name__ == '__main__':
    main()
