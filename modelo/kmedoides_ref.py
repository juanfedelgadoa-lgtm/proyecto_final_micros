"""Modelo de referencia (modelo de oro) del procesador K-medoides.

Implementa el algoritmo de la guía con las reglas de desempate del diseño:

* Cercano: los centros se recorren por índice ascendente y solo una distancia
  estrictamente menor desplaza al ganador (empate -> grupo de menor índice).
* Medoide: primero se evalúa el centro anterior si sigue en el grupo; después
  los demás miembros en orden ascendente; solo una mejora estricta cambia el
  ganador. Grupo vacío -> se conserva el centro anterior.
* Parada: cada fase (recálculo de centros o reasignación) que no cambia nada
  termina el algoritmo. Si un recálculo no mueve ningún centro, la
  reasignación siguiente daría las mismas etiquetas; si una reasignación no
  cambia ninguna etiqueta, el recálculo daría los mismos centros.
  No hay tope de rondas: cada centro que cambia baja estrictamente el costo
  total (el centro anterior gana los empates), así que el ciclo termina.

También define el formato de la ROM usado por el hardware:

  palabra 0 (cabecera, 15 bits): [14:11] = k, [10:7] = D, [6:0] = m
                                 (valores literales: 4 bits de clusters, 4 de
                                 coordenadas y 7 de elementos, así m <= 127)
  palabras 1..m*D (datos)      : [9:0]  = coordenada en complemento a 2,
                                 punto por punto, coordenada por coordenada.
"""
from __future__ import annotations

import os
import random
from typing import List, Sequence, Tuple

Punto = Tuple[int, ...]

ANCHO_ROM = 15
MAX_M = 127          # 7 bits de elementos en la cabecera


# --------------------------------------------------------------------------- algoritmo
def man(X: Sequence[Punto], p: int, q: int) -> int:
    return sum(abs(a - b) for a, b in zip(X[p], X[q]))


def cercano(X, i, C) -> int:
    best, win = None, 0
    for h, c in enumerate(C):
        d = man(X, i, c)
        if best is None or d < best:
            best, win = d, h
    return win


def medoide(X, G, j, ant) -> int:
    m = len(X)
    cand = ([ant] if G[ant] == j else []) + [p for p in range(m) if G[p] == j and p != ant]
    best, win = None, ant
    for p in cand:
        cost = sum(man(X, p, q) for q in range(m) if G[q] == j)
        if best is None or cost < best:
            best, win = cost, p
    return win


def kmedoides(X: Sequence[Punto], k: int):
    """Devuelve (C, G, rondas): índices de los medoides, etiquetas y rondas."""
    m = len(X)
    C = list(range(k))                                            # paso 1: semillas
    G = list(range(k)) + [cercano(X, i, C) for i in range(k, m)]  # paso 2
    rondas = 0
    while True:
        nuevo = [medoide(X, G, j, C[j]) for j in range(k)]       # paso 3
        rondas += 1
        if nuevo == C:
            break
        C = nuevo
        G2 = [cercano(X, i, C) for i in range(m)]                 # paso 4
        if G2 == G:
            break
        G = G2
    return C, G, rondas


# --------------------------------------------------------------------------- ROM
def validar(X: Sequence[Punto], k: int) -> None:
    m = len(X)
    D = len(X[0])
    assert 2 <= k <= 15, "k debe estar entre 2 y 15"
    assert k < m <= MAX_M, "se requiere k < m <= 127 (7 bits en la cabecera)"
    assert 2 <= D <= 10, "D debe estar entre 2 y 10"
    for p in X:
        assert len(p) == D
        for v in p:
            assert -512 <= v <= 511, "coordenada fuera de 10 bits con signo"


def a_c2(v: int, bits: int = 10) -> int:
    return v & ((1 << bits) - 1)


def de_c2(u: int, bits: int = 10) -> int:
    u &= (1 << bits) - 1
    return u - (1 << bits) if u & (1 << (bits - 1)) else u


def palabras_de_vhdl(ruta: str) -> List[int]:
    """Lee una ROM escrita con case (when "dirección" => y <= "palabra";), como la del profesor."""
    import re
    texto = open(ruta, encoding="utf-8", errors="replace").read()
    pares = re.findall(r'when\s+"([01]+)"\s*=>\s*\w+\s*<=\s*"([01]+)"', texto)
    mem = {int(d, 2): int(w, 2) for d, w in pares}
    assert mem and 0 in mem, "no se encontraron palabras en " + ruta
    return [mem.get(d, 0) for d in range(max(mem) + 1)]


def decodificar_rom(palabras: Sequence[int]):
    """Cabecera [14:11] k, [10:7] D, [6:0] m y coordenadas en [9:0] -> (X, k)."""
    k, D, m = palabras[0] >> 11, (palabras[0] >> 7) & 15, palabras[0] & 127
    assert len(palabras) >= 1 + m * D, "la ROM tiene menos de 1 + m·D palabras"
    c = [de_c2(w) for w in palabras[1:1 + m * D]]
    X = [tuple(c[i * D:(i + 1) * D]) for i in range(m)]
    return X, k


def juegos_profesor():
    """La ROM que entregó el profesor (vhdl/rom_kmedoides.vhd), si está."""
    ruta = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "vhdl", "rom_kmedoides.vhd")
    if not os.path.exists(ruta):
        return {}
    return {"profesor": decodificar_rom(palabras_de_vhdl(ruta))}


def codificar_rom(X: Sequence[Punto], k: int) -> List[int]:
    validar(X, k)
    m, D = len(X), len(X[0])
    cab = (k << 11) | (D << 7) | m
    palabras = [cab]
    for p in X:
        palabras.extend(a_c2(v) for v in p)
    return palabras


def escribir_caso(nombre: str, X: Sequence[Punto], k: int, carpeta: str):
    """Escribe <nombre>.rom (una palabra binaria por línea) y <nombre>.esp."""
    os.makedirs(carpeta, exist_ok=True)
    C, G, rondas = kmedoides(X, k)
    with open(os.path.join(carpeta, nombre + ".rom"), "w") as f:
        for w in codificar_rom(X, k):
            f.write(format(w, "0{}b".format(ANCHO_ROM)) + "\n")
    with open(os.path.join(carpeta, nombre + ".esp"), "w") as f:
        f.write("{} {} {}\n".format(k, len(X[0]), len(X)))
        for c in C:
            f.write(" ".join(str(v) for v in X[c]) + "\n")
    return C, G, rondas


# --------------------------------------------------------------------------- juegos de datos
def juegos_documento():
    """Los cuatro juegos de la p. 49 del documento v2.0 más dos de 127 puntos (el máximo)."""
    js = {}
    js["tablero"] = ([(0, 0), (2, 0), (4, 0), (5, 0), (6, 0)], 2)
    js["identicos"] = ([(7, -3, 7, -3)] * 32, 4)
    js["separados"] = ([tuple(-400 + 250 * (i % 4) + ((i // 4 + r) % 7) for r in range(8))
                        for i in range(64)], 4)
    rnd = random.Random(73)
    js["dispersos"] = ([tuple(rnd.randrange(-512, 512) for _ in range(10)) for _ in range(64)], 6)
    rnd = random.Random(5)
    js["grande_aleatorio"] = ([tuple(rnd.randrange(-512, 512) for _ in range(10))
                               for _ in range(MAX_M)], 15)
    rnd = random.Random(7)
    centros = [tuple(rnd.randrange(-400, 400) for _ in range(4)) for _ in range(8)]
    js["grande_agrupado"] = ([tuple(c + rnd.randrange(-30, 31) for c in centros[rnd.randrange(8)])
                              for _ in range(MAX_M)], 8)
    return js


def juegos_borde():
    """Casos límite: duplicados, empates, extremos, D = 10, k = 15, m = k + 1."""
    js = {}
    js["semillas_identicas"] = ([(1, 1), (1, 1), (1, 1)], 2)
    js["extremos"] = ([(-512, 511), (511, -512), (-512, -512), (511, 511), (0, 0),
                       (-511, 510), (510, -511)], 3)
    rnd = random.Random(11)
    js["d10_k15"] = ([tuple(rnd.randrange(-512, 512) for _ in range(10)) for _ in range(40)], 15)
    js["m_igual_k_mas_1"] = ([(3, 4), (-3, -4), (10, 10), (11, 9)], 3)
    js["grupo_vacio"] = ([(5, 5), (5, 5), (0, 0), (9, 9), (8, 8)], 3)
    js["empates"] = ([(0, 0), (4, 0), (2, 0), (2, 2), (2, -2), (6, 0), (-2, 0)], 2)
    rnd = random.Random(3)
    js["linea_d2"] = ([(i * 7 % 50 - 25, 0) for i in range(30)], 4)
    return js


def juegos_aleatorios(n: int = 40, semilla: int = 2026):
    rnd = random.Random(semilla)
    js = {}
    for t in range(n):
        D = rnd.randrange(2, 11)
        k = rnd.randrange(2, 16)
        m = rnd.randrange(k + 1, k + 60)
        rango = rnd.choice([1, 3, 20, 512])
        dup = rnd.random() < 0.3
        base = [tuple(rnd.randrange(-rango, rango) for _ in range(D)) for _ in range(max(2, m // 3))]
        X = []
        for _ in range(m):
            if dup:
                X.append(rnd.choice(base))
            else:
                X.append(tuple(max(-512, min(511, rnd.randrange(-rango, rango))) for _ in range(D)))
        js["aleatorio_{:02d}".format(t)] = (X, k)
    return js


if __name__ == "__main__":
    for nombre, (X, k) in {**juegos_documento(), **juegos_borde()}.items():
        C, _, rondas = kmedoides(X, k)
        print(nombre, "C =", C, "rondas =", rondas)
