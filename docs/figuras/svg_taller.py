"""Dibujo en SVG con el formato del Taller 6 (pseudoalgoritmo en recuadros de
color y carta ASM en una columna). No usa bibliotecas externas: el ancho del
texto se calcula con las métricas de la fuente DejaVu Sans."""

_CAR = (" !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`"
        "abcdefghijklmnopqrstuvwxyz{|}~ÁÉÍÓÚáéíóúñÑ←≠≤≥−…·×")
_NORMAL = [int(v) for v in (
    "318,401,460,838,636,950,780,275,390,390,500,838,318,361,318,337,636,636,636,636,636,636,"
    "636,636,636,636,337,337,838,838,838,531,1000,684,686,698,770,632,575,775,752,295,295,656,"
    "557,863,748,787,603,787,695,635,611,732,684,989,685,611,685,390,337,390,838,500,500,613,"
    "635,550,635,615,352,635,634,278,278,579,278,974,634,612,635,635,411,521,392,634,592,818,"
    "592,592,525,636,337,636,838,684,632,295,787,732,613,615,278,612,634,634,748,838,838,838,"
    "838,838,1000,318,838").split(",")]
_NEGRITA = [int(v) for v in (
    "348,456,521,838,696,1002,872,306,457,457,523,838,380,415,380,365,696,696,696,696,696,696,"
    "696,696,696,696,400,400,838,838,838,580,1000,774,762,734,830,683,683,821,837,372,372,775,"
    "637,995,837,850,733,850,770,720,682,812,774,1103,771,724,725,457,365,457,838,500,500,675,"
    "716,593,716,678,435,716,712,343,343,665,343,1042,712,687,716,716,493,595,478,712,652,924,"
    "645,652,582,712,365,712,838,774,683,372,850,812,675,678,343,687,712,712,837,838,838,838,"
    "838,838,1000,380,838").split(",")]
ANCHO_N = dict(zip(_CAR, _NORMAL))
ANCHO_B = dict(zip(_CAR, _NEGRITA))
FUENTE = "DejaVu Sans, Arial, Helvetica, sans-serif"


def ancho(texto, tam, negrita=False):
    tabla = ANCHO_B if negrita else ANCHO_N
    return sum(tabla.get(c, 700) for c in texto) * tam / 1000.0


def esc(t):
    return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def texto(x, y, t, tam, ancla="start", negrita=False, color="#000"):
    return ('<text x="{:.1f}" y="{:.1f}" font-family="{}" font-size="{}" text-anchor="{}"{} fill="{}">{}</text>'
            .format(x, y, FUENTE, tam, ancla, ' font-weight="bold"' if negrita else "", color, esc(t)))


def svg(ancho_t, alto_t, cuerpo):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="{0:.0f}" height="{1:.0f}" '
            'viewBox="0 0 {0:.0f} {1:.0f}">\n<rect width="100%" height="100%" fill="white"/>\n{2}\n</svg>\n'
            .format(ancho_t, alto_t, "\n".join(cuerpo)))


# ----------------------------------------------------------------------------- pseudoalgoritmo
def pseudoalgoritmo(columnas, tam=13, alto_linea=21, sangria=18, pad=12, sep=34):
    """columnas: [(color, items)], items = (nivel, texto) o ("sub", color, items)."""
    def medir(items, prof):
        w, h = 0.0, 0.0
        for it in items:
            if it[0] == "sub":
                sw, sh = medir(it[2], prof + 1)
                w = max(w, sw + 2 * 6)
                h += sh + 2 * 5
            else:
                w = max(w, it[0] * sangria + ancho(it[1], tam))
                h += alto_linea
        return w, h

    def dibujar(items, x, y, ancho_int, cuerpo):
        for it in items:
            if it[0] == "sub":
                _, color, sub = it
                _, sh = medir(sub, 0)
                x0 = x + min(l[0] for l in sub if l[0] != "sub") * sangria - 6
                cuerpo.append('<rect x="{:.1f}" y="{:.1f}" width="{:.1f}" height="{:.1f}" fill="none" '
                              'stroke="{}" stroke-width="1.6"/>'.format(x0, y, x + ancho_int + 6 - x0, sh + 10, color))
                y = dibujar(sub, x, y + 5, ancho_int, cuerpo) + 5
            else:
                cuerpo.append(texto(x + it[0] * sangria, y + alto_linea * 0.72, it[1], tam))
                y += alto_linea
        return y

    cuerpo, x, alto_max = [], 20.0, 0.0
    for color, items in columnas:
        w, h = medir(items, 0)
        cuerpo.append('<rect x="{:.1f}" y="20" width="{:.1f}" height="{:.1f}" fill="none" stroke="{}" '
                      'stroke-width="1.8"/>'.format(x, w + 2 * pad, h + 2 * pad, color))
        dibujar(items, x + pad, 20 + pad, w, cuerpo)
        x += w + 2 * pad + sep
        alto_max = max(alto_max, h + 2 * pad)
    return svg(x - sep + 20, alto_max + 40, cuerpo)


# ----------------------------------------------------------------------------- carta ASM
def carta_asm(nodos, aristas, tam=11, alto_linea=15, sep=22, carril=12):
    """Carta ASM en una columna, como la del Taller 6.

    nodos:   [(id, tipo, [líneas])] en el orden de la columna;
             tipo = "estado" (rectángulo), "decision" (rombo) o "cond" (óvalo).
    aristas: [(desde, hasta, etiqueta)]. Si "hasta" es el nodo siguiente la
             flecha baja recta; si está arriba vuelve por la izquierda; si está
             más abajo salta por la derecha. Toda flecha entra por arriba.
    """
    pos = {}
    y = 20.0
    ancho_max = 0.0
    for idx, (i, tipo, lineas) in enumerate(nodos):
        anchos = [ancho(l, tam, negrita=(tipo == "estado" and k == 0)) for k, l in enumerate(lineas)]
        if tipo == "decision":
            # el texto debe caber dentro del rombo: a una distancia dy del centro
            # el ancho útil es w * (1 - dy / (h/2))
            h = max(36.0, alto_linea * len(lineas) + 30)
            n = len(lineas)
            w = max(anchos) + 60
            for k, aw in enumerate(anchos):
                dy = abs((k - (n - 1) / 2) * alto_linea) + tam * 0.55
                w = max(w, (aw + 14) / (1 - dy / (h / 2)))
        elif tipo == "cond":
            w = max(anchos) + 30
            h = alto_linea * len(lineas) + 12
        else:
            w = max(max(anchos) + 26, 150)
            h = alto_linea * len(lineas) + 12
        pos[i] = {"idx": idx, "tipo": tipo, "lineas": lineas, "w": w, "h": h, "top": y}
        ancho_max = max(ancho_max, w)
        y += h + sep
    alto_total = y + 10
    orden = [n[0] for n in nodos]

    # clasificar aristas y repartir carriles (las más cortas, más cerca)
    rectas, izq, der = [], [], []
    for a, b, et in aristas:
        ia, ib = pos[a]["idx"], pos[b]["idx"]
        if ib == ia + 1:
            rectas.append((a, b, et))
        else:
            ymid = pos[a]["top"] + pos[a]["h"] / 2
            yent = pos[b]["top"] - sep / 2
            (izq if ib <= ia else der).append([a, b, et, min(ymid, yent), max(ymid, yent)])

    def repartir(lista):
        carriles = []
        for e in sorted(lista, key=lambda e: e[4] - e[3]):
            for k, ocupado in enumerate(carriles):
                if all(e[4] + 5 < o[0] or e[3] - 5 > o[1] for o in ocupado):
                    ocupado.append((e[3], e[4]))
                    e.append(k)
                    break
            else:
                carriles.append([(e[3], e[4])])
                e.append(len(carriles) - 1)
        return len(carriles)

    n_izq, n_der = repartir(izq), repartir(der)
    cx = 20 + n_izq * carril + 18 + ancho_max / 2
    base_izq = cx - ancho_max / 2 - 18
    base_der = cx + ancho_max / 2 + 18
    ancho_total = base_der + n_der * carril + 20

    c = ['<defs><marker id="f" markerWidth="8" markerHeight="8" refX="7" refY="4" orient="auto">'
         '<path d="M0,0 L8,4 L0,8 z" fill="#000"/></marker></defs>']

    def linea(puntos, flecha=True):
        d = " ".join("{:.1f},{:.1f}".format(px, py) for px, py in puntos)
        c.append('<polyline points="{}" fill="none" stroke="#000" stroke-width="1"{}/>'
                 .format(d, ' marker-end="url(#f)"' if flecha else ""))

    def etiqueta(x, yy, t, ancla="start"):
        if t:
            c.append(texto(x, yy, t, tam - 1, ancla))

    # cajas
    for i in orden:
        p = pos[i]
        x0, y0, w, h = cx - p["w"] / 2, p["top"], p["w"], p["h"]
        if p["tipo"] == "decision":
            c.append('<polygon points="{:.1f},{:.1f} {:.1f},{:.1f} {:.1f},{:.1f} {:.1f},{:.1f}" fill="white" '
                     'stroke="#000" stroke-width="1"/>'.format(cx, y0, x0 + w, y0 + h / 2, cx, y0 + h, x0, y0 + h / 2))
        else:
            rx = min(h / 2, 14) if p["tipo"] == "cond" else 0
            c.append('<rect x="{:.1f}" y="{:.1f}" width="{:.1f}" height="{:.1f}" rx="{:.1f}" fill="white" '
                     'stroke="#000" stroke-width="1"/>'.format(x0, y0, w, h, rx))
        n = len(p["lineas"])
        y_txt = y0 + h / 2 - (n - 1) * alto_linea / 2 + tam * 0.36
        for k, l in enumerate(p["lineas"]):
            c.append(texto(cx, y_txt + k * alto_linea, l, tam, "middle",
                           negrita=(p["tipo"] == "estado" and k == 0)))

    # flechas rectas
    for a, b, et in rectas:
        pa, pb = pos[a], pos[b]
        y1 = pa["top"] + pa["h"]
        linea([(cx, y1), (cx, pb["top"])])
        etiqueta(cx + 5, y1 + 11, et)
    # regresos (izquierda) y saltos (derecha): salen por el lado y entran por arriba
    for lado, lista, base, signo in (("i", izq, base_izq, -1), ("d", der, base_der, 1)):
        for a, b, et, _, _, k in lista:
            pa, pb = pos[a], pos[b]
            ymid = pa["top"] + pa["h"] / 2
            xs = cx + signo * pa["w"] / 2
            xl = base + signo * k * carril
            yent = pb["top"] - sep / 2
            linea([(xs, ymid), (xl, ymid), (xl, yent), (cx, yent), (cx, pb["top"])])
            etiqueta(xs + signo * 6, ymid - 4, et, "end" if signo < 0 else "start")
    return svg(ancho_total, alto_total, c)
