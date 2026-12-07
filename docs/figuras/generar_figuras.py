"""Genera los archivos .dot de la carta ASM y del pseudoalgoritmo.

La carta se define una sola vez (bloques ASM con sus cajas y flechas) y se
escribe en cinco figuras:
  asm_general.dot      vista por fases (para explicar el flujo)
  asm_a_carga.dot      fig. A: S0 ... S4 (inicio, cabecera y carga)
  asm_b_cercano.dot    fig. B: S5, S6 (grupo más cercano)
  asm_c_medoides.dot   fig. C: S7 ... S13 (medoides)
  asm_d_salida.dot     fig. D: S14 ... S16 (salida y fin)
  asm_completo.dot     los 17 estados en una sola figura
  pseudoalgoritmo.dot  pseudoalgoritmo por bloques de colores
Los círculos punteados ("a S5 (fig. B)") conectan una figura con otra.

Uso:  python3 docs/figuras/generar_figuras.py
      y luego, con Graphviz:  dot -Tpng asm_b_cercano.dot -o asm_b_cercano.png
"""
import os

AQUI = os.path.dirname(os.path.abspath(__file__))

# ----------------------------------------------------------------------------- estilos
ESTILO = {
    "estado": 'shape=box, style=filled, fillcolor="#dbe8fb", color="#2a5caa", penwidth=1.3',
    "decision": 'shape=diamond, style=filled, fillcolor="#fff1c9", color="#b38600"',
    "cond": 'shape=box, style="rounded,filled", fillcolor="#dcf2e1", color="#2e8b57"',
    "conector": 'shape=circle, style="dashed,filled", fillcolor="#f2f2f2", color="#777777", '
                'fontsize=9, width=0.55, fixedsize=true',
}
CABECERA = """digraph ASM {
  graph [rankdir=TB, fontname="Helvetica", fontsize=11, nodesep=0.30, ranksep=0.26,
         newrank=true, pad=0.25];
  node  [fontname="Helvetica", fontsize=10, margin="0.10,0.04"];
  edge  [fontname="Helvetica", fontsize=10, arrowsize=0.6];
"""

# ----------------------------------------------------------------------------- carta ASM
# Cada bloque: (estado, nombre en el VHDL, título de la caja de estado,
#               [cajas del bloque: (id, tipo, texto)], [flechas: (desde, hasta, etiqueta)])
BLOQUES = [
    ("S0", "s0", "FINAL = 0 ; HAB = 0",
     [("d0", "decision", "INICIO"), ("c0", "cond", "T ← 0 ; x ← 0")],
     [("S0", "d0", ""), ("d0", "S0", "0"), ("d0", "c0", "1"), ("c0", "S1", "")]),
    ("S1", "s_cab1", "LEER_ROM = 1<br/>la ROM recibe x = 0", [],
     [("S1", "S2", "")]),
    ("S2", "s_cab2", "k ← y[17:14] ; D ← y[13:10]<br/>m ← y[9:0]  (0 = 1024)<br/>x ← 1 ; i ← 0 ; r ← 1", [],
     [("S2", "S3", "")]),
    ("S3", "s_lee1", "LEER_ROM = 1<br/>la ROM recibe x",
     [("d3", "decision", "i = m"),
      ("c3", "cond", "i ← k ; h ← 0 ; r ← 1<br/>MEJOR ← máx ; CAMBIO ← 1")],
     [("S3", "d3", ""), ("d3", "S4", "0"), ("d3", "c3", "1"), ("c3", "S5", "")]),
    ("S4", "s_lee2", "LEER_ROM = 1<br/>X[i, r] ← y ; x ← x + 1<br/>avanzar {i, r}",
     [("d4", "decision", "r = 1"), ("c4", "cond", "G[i] ← i ; C[i] ← i<br/>(semillas)")],
     [("S4", "d4", ""), ("d4", "c4", "1"), ("d4", "S3", "0"), ("c4", "S3", "")]),
    ("S5", "s_cer", "una coordenada por ciclo",
     [("d5a", "decision", "dist. completa<br/>y MENOR"),
      ("c5a", "cond", "MEJOR ← ACC ; GAN ← h"),
      ("d5b", "decision", "i = m"),
      ("d5c", "decision", "CAMBIO = 0"),
      ("c5c", "cond", "j ← 0 ; r ← 1"),
      ("c5d", "cond", "CAMBIO ← 0<br/>j ← 0 ; q ← 0"),
      ("d5e", "decision", "h = k"),
      ("c5e", "cond", "ACC ← ACC + |X[i,r] − X[C[h],r]|<br/>(si r = 1: ACC ← |…|)<br/>avanzar {h, r}")],
     [("S5", "d5a", ""), ("d5a", "c5a", "1"), ("d5a", "d5b", "0"), ("c5a", "d5b", ""),
      ("d5b", "d5c", "1"), ("d5b", "d5e", "0"),
      ("d5c", "c5c", "1"), ("d5c", "c5d", "0"), ("c5c", "S14", ""), ("c5d", "S7", ""),
      ("d5e", "c5e", "0"), ("d5e", "S6", "1"), ("c5e", "S5", "")]),
    ("S6", "s_cerf", "G[i] ← GAN* ; MEJOR ← máx<br/>i ← i + 1 ; h ← 0 ; r ← 1",
     [("d6", "decision", "GAN* ≠ G[i]"), ("c6", "cond", "CAMBIO ← 1")],
     [("S6", "d6", ""), ("d6", "c6", "1"), ("d6", "S5", "0"), ("c6", "S5", "")]),
    ("S7", "s_lis", "ÚLT ← −1 (lista vacía)<br/>MEJOR ← máx", [],
     [("S7", "S8", "")]),
    ("S8", "s_scan", "lee G[q]",
     [("d8a", "decision", "q = m"),
      ("c8a", "cond", "u ← 0 ; t ← 0 ; r ← 1"),
      ("d8b", "decision", "G[q] = j"),
      ("c8b", "cond", "L[ÚLT + 1] ← q<br/>ÚLT ← ÚLT + 1"),
      ("c8c", "cond", "q ← q + 1")],
     [("S8", "d8a", ""), ("d8a", "c8a", "1"), ("d8a", "d8b", "0"),
      ("d8b", "c8b", "1"), ("d8b", "c8c", "0"), ("c8b", "c8c", ""), ("c8c", "S8", ""),
      ("c8a", "S9", "")]),
    ("S9", "s_mc0", "ACC ← 0 (costo del candidato L[u])",
     [("d9", "decision", "ÚLT = −1")],
     [("S9", "d9", ""), ("d9", "S10", "0"), ("d9", "S13", "1")]),
    ("S10", "s_med", "ACC ← ACC + |X[L[u],r] − X[L[t],r]|<br/>PODA ← no MENOR",
     [("d10a", "decision", "PODA"),
      ("d10b", "decision", "u = ÚLT"),
      ("c10b", "cond", "u ← u + 1 ; t ← 0 ; r ← 1"),
      ("d10c", "decision", "r = D y<br/>t = ÚLT"),
      ("c10c", "cond", "avanzar {t, r}")],
     [("S10", "d10a", ""), ("d10a", "d10b", "1"), ("d10a", "d10c", "0"),
      ("d10b", "c10b", "0"), ("d10b", "S13", "1"), ("c10b", "S9", ""),
      ("d10c", "S11", "1"), ("d10c", "c10c", "0"), ("c10c", "S10", "")]),
    ("S11", "s_md1", "espera: entra el último término", [],
     [("S11", "S12", "")]),
    ("S12", "s_md2", "costo de L[u] completo",
     [("d12a", "decision", "MENOR"),
      ("c12a", "cond", "MEJOR ← ACC ; GAN ← L[u]"),
      ("d12b", "decision", "u = ÚLT"),
      ("c12b", "cond", "u ← u + 1 ; t ← 0 ; r ← 1")],
     [("S12", "d12a", ""), ("d12a", "c12a", "1"), ("d12a", "d12b", "0"), ("c12a", "d12b", ""),
      ("d12b", "c12b", "0"), ("d12b", "S13", "1"), ("c12b", "S9", "")]),
    ("S13", "s_gf", "cierra el grupo j",
     [("d13a", "decision", "ÚLT = −1"),
      ("c13a", "cond", "C[j] ← GAN"),
      ("d13b", "decision", "j + 1 = k"),
      ("d13c", "decision", "MOVIÓ"),
      ("c13c", "cond", "CAMBIO ← 1"),
      ("c13d", "cond", "j ← j + 1 ; q ← 0"),
      ("d13e", "decision", "CAMBIO = 0 y<br/>MOVIÓ = 0"),
      ("c13e", "cond", "j ← 0 ; r ← 1"),
      ("c13f", "cond", "CAMBIO ← 0 ; MEJOR ← máx<br/>i ← 0 ; h ← 0 ; r ← 1")],
     [("S13", "d13a", ""), ("d13a", "c13a", "0"), ("d13a", "d13b", "1"), ("c13a", "d13b", ""),
      ("d13b", "d13c", "0"), ("d13b", "d13e", "1"),
      ("d13c", "c13c", "1"), ("d13c", "c13d", "0"), ("c13c", "c13d", ""), ("c13d", "S7", ""),
      ("d13e", "c13e", "1"), ("d13e", "c13f", "0"), ("c13e", "S14", ""), ("c13f", "S5", "")]),
    ("S14", "s_sal1", "X recibe {C[j], r}", [],
     [("S14", "S15", "")]),
    ("S15", "s_sal2", "WE_RAM = 1<br/>RAM[j, r] ← X[C[j], r]",
     [("d15a", "decision", "r = D"),
      ("c15a", "cond", "r ← r + 1"),
      ("d15b", "decision", "j + 1 = k"),
      ("c15b", "cond", "j ← j + 1 ; r ← 1")],
     [("S15", "d15a", ""), ("d15a", "c15a", "0"), ("d15a", "d15b", "1"), ("c15a", "S14", ""),
      ("d15b", "c15b", "0"), ("d15b", "S16", "1"), ("c15b", "S14", "")]),
    ("S16", "s_fin", "FINAL = 1 ; HAB = 0",
     [("d16", "decision", "INICIO"), ("c16", "cond", "T ← 0 ; x ← 0")],
     [("S16", "d16", ""), ("d16", "S16", "0"), ("d16", "c16", "1"), ("c16", "S1", "")]),
]

LEYENDA = [
    "<b>Convenciones</b>",
    "• Rectángulo: caja de estado (un ciclo de reloj). Rombo: decisión.",
    "&#160;&#160;Rectángulo redondeado: asignación condicional. Recuadro punteado: bloque ASM.",
    "• Salidas (Moore): HAB_RAM = 1 en S1 … S15 y en esos estados T ← T + 1;",
    "&#160;&#160;LEER_ROM = 1 en S1 … S4; WE_RAM = 1 en S15; FINAL = 1 en S16.",
    "• Las asignaciones se cumplen al final del ciclo; las decisiones usan los",
    "&#160;&#160;valores que tienen los registros durante el ciclo.",
    "• avanzar {i, r}: r ← r + 1; si r = D: r ← 1 e i ← i + 1 (un solo sumador, U3).",
    "• MENOR: ACC &lt; MEJOR; en el medoide también ACC = MEJOR si L[u] = C[j].",
    "• PODA: MENOR estuvo en 0 el ciclo anterior (el costo parcial ya no gana).",
    "• GAN*: h de la última distancia si es MENOR; si no, GAN.",
    "• MOVIÓ: ÚLT ≠ −1 y GAN ≠ C[j].   ÚLT: último índice de la lista L (−1 = vacía).",
    "• X, G y L entregan el dato un ciclo después de recibir la dirección: ACC suma",
    "&#160;&#160;el término un ciclo después y la distancia se compara dos ciclos después",
    "&#160;&#160;(tubería). S1, S3, S11 y S14 esperan ese dato.",
]

FIGURAS = {
    "asm_a_carga": ["S0", "S1", "S2", "S3", "S4"],
    "asm_b_cercano": ["S5", "S6"],
    "asm_c_medoides": ["S7", "S8", "S9", "S10", "S11", "S12", "S13"],
    "asm_d_salida": ["S14", "S15", "S16"],
    "asm_completo": [b[0] for b in BLOQUES],
}
FIGURA_DE = {}
for fig in ("asm_a_carga", "asm_b_cercano", "asm_c_medoides", "asm_d_salida"):
    for s in FIGURAS[fig]:
        FIGURA_DE[s] = fig
NOMBRE_FIG = {"asm_a_carga": "fig. A", "asm_b_cercano": "fig. B", "asm_c_medoides": "fig. C",
              "asm_d_salida": "fig. D"}


def nodo(i, tipo, texto):
    return '    {} [{}, label=<{}>];\n'.format(i, ESTILO[tipo], texto)


def escribir_asm(nombre, estados, leyenda):
    dentro = set()
    for est, _, _, cajas, _ in BLOQUES:
        if est in estados:
            dentro.add(est)
            dentro.update(c[0] for c in cajas)
    out = [CABECERA]
    flechas, conectores = [], {}
    for est, vhdl, titulo, cajas, aristas in BLOQUES:
        if est not in estados:
            continue
        out.append('  subgraph cluster_{} {{ label="{}"; labeljust=r; style=dashed; '
                   'color="#e08a1e"; fontcolor="#e08a1e";\n'.format(est, est))
        out.append(nodo(est, "estado", "<b>{} · {}</b><br/>{}".format(est, vhdl, titulo)))
        for c in cajas:
            out.append(nodo(*c))
        out.append("  }\n")
        flechas.extend(aristas)
    for a, b, et in flechas:
        if b not in dentro:                      # sale de la figura: conector "a Sx"
            cid = "a_" + b
            conectores[cid] = "a {}<br/>({})".format(b, NOMBRE_FIG[FIGURA_DE[b]])
            b = cid
        out.append('  {} -> {}{};\n'.format(a, b, ' [label="{}"]'.format(et) if et else ""))
    # flechas que llegan desde otras figuras: conector "de Sx"
    for est, _, _, cajas, aristas in BLOQUES:
        if est in estados:
            continue
        for a, b, _ in aristas:
            if b in dentro:
                cid = "de_" + est + "_" + b
                if cid not in conectores:
                    conectores[cid] = "de {}<br/>({})".format(est, NOMBRE_FIG[FIGURA_DE[est]])
                    out.append("  {} -> {};\n".format(cid, b))
    for cid, texto in conectores.items():
        out.append(nodo(cid, "conector", texto))
    if leyenda:
        out.append('  leyenda [shape=note, style=filled, fillcolor="#f4f4f4", color="#888888", '
                   'fontsize=9, label=<{}>];\n'.format(
                       "".join(l + '<br align="left"/>' for l in LEYENDA)))
        out.append("  {} -> leyenda [style=invis];\n".format(estados[-1]))
    out.append("}\n")
    with open(os.path.join(AQUI, nombre + ".dot"), "w", encoding="utf-8") as f:
        f.write("".join(out))


# ----------------------------------------------------------------------------- vista general
GENERAL = r"""digraph general {
  graph [rankdir=TB, fontname="Helvetica", fontsize=11, nodesep=0.5, ranksep=0.35, pad=0.25];
  node  [fontname="Helvetica", fontsize=10, margin="0.12,0.06"];
  edge  [fontname="Helvetica", fontsize=10, arrowsize=0.6];
  node [shape=box, style=filled, fillcolor="#dbe8fb", color="#2a5caa", penwidth=1.3];
  reposo  [label=<<b>S0 · Reposo</b><br/>FINAL = 0 ; HAB = 0>];
  inicio  [shape=diamond, style=filled, fillcolor="#fff1c9", color="#b38600", label="INICIO"];
  carga   [fillcolor="#f9d9ec", color="#b03a7a", label=<<b>S1 … S4 · Cabecera y carga</b><br/>k, D, m ← ROM[0]<br/>X[i, r] ← ROM[x]   (m·D palabras)<br/>semillas: C[h] = h, G[h] = h  (pasos 1 y 2)>];
  cercano [fillcolor="#fbdada", color="#b22222", label=<<b>S5, S6 · Grupo más cercano</b><br/>para cada punto i: G[i] ← h con menor<br/>Σ |X[i, r] − X[C[h], r]|   (pasos 3 y 5)>];
  c1      [shape=diamond, style=filled, fillcolor="#fff1c9", color="#b38600", label=<CAMBIO = 0<br/>(ninguna etiqueta cambió)>];
  medoide [fillcolor="#dcf2e1", color="#2e8b57", label=<<b>S7 … S13 · Medoides</b><br/>para cada grupo j: lista L de miembros y<br/>C[j] ← miembro con menor suma de distancias   (paso 4)>];
  c2      [shape=diamond, style=filled, fillcolor="#fff1c9", color="#b38600", label=<CAMBIO = 0<br/>(ningún centro se movió)>];
  salida  [fillcolor="#e6dcf5", color="#6a3fa0", label=<<b>S14, S15 · Salida</b><br/>RAM[j, r] ← X[C[j], r]   (k·D escrituras)>];
  fin     [label=<<b>S16 · Fin</b><br/>FINAL = 1 ; HAB = 0   (T se congela)>];
  reposo -> inicio; inicio -> reposo [label="0"]; inicio -> carga [label="1"];
  carga -> cercano -> c1;
  c1 -> medoide [label="0"]; c1 -> salida [label="1  (paso 6)"];
  medoide -> c2;
  c2 -> cercano [label="0"]; c2 -> salida [label="1"];
  salida -> fin;
  fin -> carga [label="INICIO = 1", style=dashed];
}
"""

# ----------------------------------------------------------------------------- pseudoalgoritmo
# (línea, estado) por bloque; "&#160;" mantiene la sangría.
def sangria(n):
    return "&#160;" * (2 * n)


PSEUDO = [
    ("Inicio, cabecera y carga", "#d63384", "#fdf0f6", [
        (0, "FINAL = 0 ; HAB = 0", "S0"),
        (0, "SI INICIO = 1", "S0"),
        (0, "[ T = 0 ; x = 0", "S0"),
        (1, "k = ROM[0](17:14) ; D = ROM[0](13:10)", "S1, S2"),
        (1, "m = ROM[0](9:0)       (0 = 1024)", "S2"),
        (1, "CICLO i = 0 : m-1", ""),
        (1, "[ CICLO r = 1 : D", ""),
        (2, "[ X[i,r] = ROM[x] ; x = x + 1", "S3, S4"),
        (3, "SI r = 1 : [ G[i] = i ; C[i] = i ]", "S4"),
        (2, "] ]", ""),
        (1, "CAMBIO = 1 ; i0 = k", "S3"),
    ], None),
    ("Grupo más cercano (pasos 3 y 5)", "#c0392b", "#fdf1f0", [
        (1, "MIENTRAS 1", ""),
        (1, "[ CICLO i = i0 : m-1", ""),
        (2, "[ MEJOR = máx", "S3, S6, S13"),
        (3, "CICLO h = 0 : k-1", ""),
        ("*", None, None),
        (3, "SI G[i] ≠ GAN : CAMBIO = 1", "S6"),
        (3, "G[i] = GAN", "S6"),
        (2, "]", ""),
        (2, "SI CAMBIO = 0 : ir a SALIDA   (paso 6)", "S5"),
        (2, "CAMBIO = 0", "S5"),
    ], ("Distancia Manhattan", "#1f6fd1", "#eef5ff", [
        (3, "[ ACC = 0", "S5"),
        (4, "CICLO r = 1 : D", ""),
        (4, "[ ACC = ACC + |X[i,r] - X[C[h],r]| ]", "S5"),
        (4, "SI ACC &lt; MEJOR : [ MEJOR = ACC ; GAN = h ]", "S5, S6"),
        (3, "]", ""),
    ])),
    ("Medoides (paso 4)", "#2e8b57", "#effaf3", [
        (2, "CICLO j = 0 : k-1", ""),
        (2, "[ ÚLT = -1 ; MEJOR = máx", "S7"),
        (3, "CICLO q = 0 : m-1", ""),
        (3, "[ SI G[q] = j : [ ÚLT = ÚLT + 1 ; L[ÚLT] = q ] ]", "S8"),
        (3, "CICLO u = 0 : ÚLT              (candidato L[u])", ""),
        ("*", None, None),
        (3, "SI ÚLT ≠ -1 :", "S13"),
        (4, "[ SI GAN ≠ C[j] : CAMBIO = 1 ; C[j] = GAN ]", "S13"),
        (2, "]", ""),
        (2, "SI CAMBIO = 0 : ir a SALIDA", "S13"),
        (2, "CAMBIO = 0 ; i0 = 0", "S13"),
        (1, "]   (vuelve a MIENTRAS)", ""),
    ], ("Costo del candidato con poda", "#b8860b", "#fff8e1", [
        (3, "[ ACC = 0", "S9"),
        (4, "CICLO t = 0 : ÚLT ; CICLO r = 1 : D", ""),
        (4, "[ ACC = ACC + |X[L[u],r] - X[L[t],r]|", "S10"),
        (5, "SI NO MENOR : siguiente u   (poda)", "S10"),
        (4, "]", ""),
        (4, "SI MENOR : [ MEJOR = ACC ; GAN = L[u] ]", "S11, S12"),
        (3, "]", ""),
        (3, "MENOR: ACC &lt; MEJOR, o ACC = MEJOR si L[u] = C[j]", ""),
    ])),
    ("Salida", "#6a3fa0", "#f5f0fc", [
        (0, "SALIDA:", ""),
        (1, "CICLO j = 0 : k-1 ; CICLO r = 1 : D", ""),
        (1, "[ RAM[j,r] = X[C[j],r] ]", "S14, S15"),
        (1, "HAB = 0 ; FINAL = 1", "S16"),
        (0, "]", ""),
    ], None),
]


def filas(lineas):
    t = []
    for nivel, texto, est in lineas:
        marca = '<font color="#e08a1e">{}</font>'.format(est) if est else " "
        t.append('<tr><td align="left">{}{}</td><td align="right">{}</td></tr>'
                 .format(sangria(nivel), texto, marca))
    return "".join(t)


def tabla_bloque(titulo, borde, fondo, lineas, sub):
    cuerpo = []
    for l in lineas:
        if l[0] == "*":
            st, sb, sf, sl = sub
            cuerpo.append('<tr><td colspan="2" align="left"><table border="2" color="{}" bgcolor="{}" '
                          'cellborder="0" cellspacing="0" cellpadding="1">'
                          '<tr><td colspan="2" align="left"><font face="Helvetica" color="{}"><b>{}</b></font></td></tr>{}'
                          '</table></td></tr>'.format(sb, sf, sb, st, filas(sl)))
        else:
            cuerpo.append(filas([l]))
    return ('<table border="2" color="{}" bgcolor="{}" cellborder="0" cellspacing="0" cellpadding="2">'
            '<tr><td colspan="2" align="left"><font face="Helvetica" color="{}"><b>{}</b></font></td></tr>{}</table>'
            .format(borde, fondo, borde, titulo, "".join(cuerpo)))


def escribir_pseudo():
    # un solo nodo: los cuatro bloques uno debajo del otro, alineados a la izquierda
    celdas = "".join('<tr><td align="left">{}</td></tr>'.format(tabla_bloque(*b)) for b in PSEUDO)
    nota = ('<tr><td align="left"><font face="Helvetica" point-size="9">En naranja: estado de la '
            'carta ASM que ejecuta cada línea.</font></td></tr>')
    out = ['digraph pseudo {\n  graph [pad=0.2];\n'
           '  node [shape=plaintext, fontname="Courier", fontsize=10];\n',
           '  todo [label=<<table border="0" cellspacing="10" cellpadding="0">{}{}</table>>];\n}}\n'
           .format(celdas, nota)]
    with open(os.path.join(AQUI, "pseudoalgoritmo.dot"), "w", encoding="utf-8") as f:
        f.write("".join(out))


if __name__ == "__main__":
    for nombre, estados in FIGURAS.items():
        escribir_asm(nombre, estados, leyenda=(nombre == "asm_completo"))
    with open(os.path.join(AQUI, "asm_general.dot"), "w", encoding="utf-8") as f:
        f.write(GENERAL)
    escribir_pseudo()
    print("escritos:", ", ".join(sorted(f for f in os.listdir(AQUI) if f.endswith(".dot"))))
