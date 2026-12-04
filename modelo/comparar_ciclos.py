"""Compara los ciclos T medidos en simulación (diseño v3) con el diseño v2.0.

Las columnas "Base" y "A+B" aplican las reglas de conteo de la p. 49 del
documento de diseño v2.0. Este modelo reproduce exactamente las cifras de la
p. 48 de ese documento (419/392, 4 884/1 712, 23 881/22 459, 88 559/81 339).

Las columnas "v3 RTL" y "v4 alto nivel" son el T que reporta el banco de
pruebas VHDL (sim/casos/resultados_rtl.txt y resultados_alto_nivel.txt), es
decir, el valor del contador del hardware.

Uso:  ./sim/simular.sh && DISENO=alto_nivel ./sim/simular.sh
      python3 modelo/comparar_ciclos.py
"""
import os

import kmedoides_ref as ref

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def man(X, p, q):
    return sum(abs(a - b) for a, b in zip(X[p], X[q]))


def cercano_doc(X, i, C, D, A):
    cyc = 2                                   # S4, S5
    best, win = None, 0
    for h, c in enumerate(C):
        if h == 0 or not A:
            d = man(X, i, c)
            t = D
            if best is None or d < best:
                best, win = d, h
        else:
            s, t, cut = 0, 0, False
            for a, b in zip(X[i], X[c]):
                s += abs(a - b)
                t += 1
                if s >= best:
                    cut = True
                    break
            if not cut:
                best, win = s, h
        cyc += t + 3                          # C1/D0, t+1 flancos de D1, C2
        if A and best == 0:
            break
    return win, cyc


def medoide_doc(X, G, j, ant, D, A):
    m = len(X)
    cyc = 2                                   # S6, S7
    hay, best, win = False, None, ant
    for p, previo in [(ant, True)] + [(p, False) for p in range(m)]:
        cyc += 3                              # M1, M2, M7
        if not (G[p] == j and (previo or p != ant)):
            continue
        cost, pod = 0, False
        for q in range(m):
            cyc += 2                          # M3, M4
            if G[q] == j and q != p:
                cyc += D + 2                  # D1 y M5
                cost += man(X, p, q)
                if hay and cost >= best:
                    pod = True
                    break
        if not pod:
            cyc += 1                          # M6
            if not hay or cost < best:
                hay, best, win = True, cost, p
        if A and hay and best == 0:
            break
    return win, cyc


def ciclos_doc(X, k, A=True, B=True):
    m, D = len(X), len(X[0])
    cyc = 1 + m * D + k
    C = list(range(k))
    G = list(range(k))
    for i in range(k, m):
        g, c = cercano_doc(X, i, C, D, A)
        G.append(g)
        cyc += c
    primera = True
    while True:
        nuevo = []
        for j in range(k):
            w, c = medoide_doc(X, G, j, C[j], D, A)
            nuevo.append(w)
            cyc += c
        mov = nuevo != C
        C = nuevo
        if B and not primera and not mov:
            break
        primera = False
        G2 = []
        for i in range(m):
            g, c = cercano_doc(X, i, C, D, A)
            G2.append(g)
            cyc += c
        cambio = G2 != G
        G = G2
        if not cambio:
            break
    cyc += 2 * k * D
    return cyc, C


def leer_resultados(diseno):
    ruta = os.path.join(RAIZ, "sim", "casos", "resultados_{}.txt".format(diseno))
    res = {}
    if os.path.exists(ruta):
        for linea in open(ruta):
            c = linea.split()
            if len(c) == 6:
                res[c[0]] = int(c[4])
    return res


def num(v):
    return "{:,}".format(v).replace(",", " ") if v else "sin simular"


def main():
    rtl = leer_resultados("rtl")
    an = leer_resultados("alto_nivel")
    print("| Datos | m/D/k | Base v2.0 | A+B v2.0 | v3 RTL | v4 alto nivel | v4 / A+B | v4 / v3 |")
    print("|---|---|---:|---:|---:|---:|---:|---:|")
    for nombre, (X, k) in ref.juegos_documento().items():
        base, _ = ciclos_doc(X, k, A=False, B=False)
        ab, Cab = ciclos_doc(X, k)
        Cref, _, _ = ref.kmedoides(X, k)
        assert Cab == Cref
        t3, t4 = rtl.get(nombre), an.get(nombre)
        m, D = len(X), len(X[0])
        r_ab = "{:.1%}".format(t4 / ab).replace(".", ",") if t4 else "-"
        r_v3 = "{:.1%}".format(t4 / t3).replace(".", ",") if t3 and t4 else "-"
        print("| {} | {}/{}/{} | {} | {} | {} | {} | {} | {} |".format(
            nombre, m, D, k, num(base), num(ab), num(t3), num(t4), r_ab, r_v3))
    comunes = sorted(set(rtl) & set(an))
    if comunes:
        mejor = sum(1 for c in comunes if an[c] < rtl[c])
        igual = sum(1 for c in comunes if an[c] == rtl[c])
        print()
        print("Casos simulados en ambos diseños: {}; v4 más rápido en {}, igual en {}, "
              "más lento en {}.".format(len(comunes), mejor, igual, len(comunes) - mejor - igual))
        print("Suma de T: v3 = {}, v4 = {} ({:.1%})".format(
            num(sum(rtl[c] for c in comunes)), num(sum(an[c] for c in comunes)),
            sum(an[c] for c in comunes) / sum(rtl[c] for c in comunes)).replace(".", ","))


if __name__ == "__main__":
    main()
