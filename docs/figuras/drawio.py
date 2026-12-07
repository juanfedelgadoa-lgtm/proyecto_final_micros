"""Figuras en formato draw.io (.drawio = XML de mxGraph sin comprimir).

Cada figura se arma con cajas (vértices) y flechas (aristas) en coordenadas
absolutas. El archivo se abre y se edita en https://app.diagrams.net
(Archivo > Abrir desde > Dispositivo) o en draw.io de escritorio, y de ahí se
exporta a PNG (Archivo > Exportar como > PNG).

También trae el pseudoalgoritmo en recuadros de color y la carta ASM en una
columna (formato del Taller 6). El ancho del texto se calcula con las métricas
de DejaVu Sans, que es más ancha que Helvetica/Arial, así el texto siempre cabe.
"""
import html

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
FUENTE = "Helvetica"

# Paleta de draw.io: (relleno, borde)
AZUL = ("#dae8fc", "#6c8ebf")
VERDE = ("#d5e8d4", "#82b366")
AMARILLO = ("#fff2cc", "#d6b656")
NARANJA = ("#ffe6cc", "#d79b00")
ROJO = ("#f8cecc", "#b85450")
MORADO = ("#e1d5e7", "#9673a6")
GRIS = ("#f5f5f5", "#666666")
ROSA = ("#fde4f2", "#d4569e")
CAFE = ("#f2e2d2", "#a0632d")
BLANCO = ("#ffffff", "#000000")

# Colores de la carta ASM
COLOR_ESTADO = AZUL
COLOR_DECISION = AMARILLO
COLOR_COND = VERDE


def ancho(texto, tam, negrita=False):
    tabla = ANCHO_B if negrita else ANCHO_N
    return sum(tabla.get(c, 700) for c in texto) * tam / 1000.0


def estilo(base="", **kw):
    """estilo("rhombus", fillColor="#fff") -> 'rhombus;fillColor=#fff;'"""
    partes = [base] if base else []
    partes += ["{}={}".format(k, v) for k, v in kw.items()]
    return ";".join(partes) + ";"


def caja_color(color, tam=11, borde=1, base="rounded=0", **kw):
    d = dict(whiteSpace="wrap", html=1, fillColor=color[0], strokeColor=color[1], strokeWidth=borde,
             fontFamily=FUENTE, fontSize=tam, fontColor="#000000")
    d.update(kw)
    return estilo(base, **d)


def html_lineas(lineas):
    """Lista de líneas -> etiqueta HTML. Una línea es un texto o (texto, negrita)."""
    partes = []
    for l in lineas:
        t, b = (l, False) if isinstance(l, str) else l
        e = html.escape(t, quote=False)
        partes.append("<b>{}</b>".format(e) if b else e)
    return "<br>".join(partes)


def _attr(v):
    return html.escape(str(v), quote=True)


def _n(v, dec=2):
    return ("%.*f" % (dec, v)).rstrip("0").rstrip(".")


class Figura:
    def __init__(self, nombre):
        self.nombre = nombre
        self.celdas = []
        self.geo = {}
        self.k = 1

    def _id(self):
        self.k += 1
        return "n{}".format(self.k)

    # ------------------------------------------------------------------ vértices
    def caja(self, x, y, w, h, valor="", est="", padre=None, id=None):
        """Caja en coordenadas absolutas. valor es HTML (usar html_lineas)."""
        id = id or self._id()
        px, py = self.geo[padre][:2] if padre else (0.0, 0.0)
        self.geo[id] = (x, y, w, h)
        self.celdas.append(
            '<mxCell id="{}" value="{}" style="{}" vertex="1" parent="{}">'
            '<mxGeometry x="{}" y="{}" width="{}" height="{}" as="geometry"/></mxCell>'
            .format(id, _attr(valor), _attr(est), padre or "1", _n(x - px), _n(y - py), _n(w), _n(h)))
        return id

    def texto(self, x, y, t, tam=11, alto=None, padre=None, alinear="left", color="#000000",
              negrita=False, w=None):
        """Texto de una línea; (x, y) es la esquina superior izquierda (o el
        centro horizontal si alinear='center', o el borde derecho si 'right')."""
        w = w or ancho(t, tam, negrita) + 8
        alto = alto or tam * 1.6
        x0 = {"left": x, "center": x - w / 2, "right": x - w}[alinear]
        est = estilo("text", html=1, strokeColor="none", fillColor="none", align=alinear,
                     verticalAlign="middle", spacing=0, spacingLeft=0, spacingRight=0,
                     whiteSpace="nowrap", fontFamily=FUENTE, fontSize=tam, fontColor=color,
                     fontStyle=1 if negrita else 0)
        return self.caja(x0, y, w, alto, html.escape(t, quote=False), est, padre)

    # ------------------------------------------------------------------ aristas
    def flecha(self, puntos, origen=None, destino=None, etiqueta="", pos=None, grueso=1,
               doble=False, punta=True, color="#000000", tam=10, saltos=False, discontinua=False):
        """Flecha por los puntos dados (absolutos, el primero y el último son los
        extremos). Si hay origen/destino la flecha queda pegada a esas cajas.
        pos = centro de la etiqueta (absoluto)."""
        id = self._id()
        d = dict(edgeStyle="none", rounded=0, html=1, strokeColor=color, strokeWidth=grueso,
                 endArrow="block" if punta else "none", endFill=1, endSize=6 if grueso < 2 else 5,
                 startArrow="block" if doble else "none", startFill=1, startSize=6 if grueso < 2 else 5,
                 fontFamily=FUENTE, fontSize=tam, fontColor="#000000", labelBackgroundColor="none")
        if saltos:
            d.update(jumpStyle="arc", jumpSize=8)
        if discontinua:
            d.update(dashed=1)
        p0, pn = puntos[0], puntos[-1]
        if origen:
            gx, gy, gw, gh = self.geo[origen]
            d.update(exitX=_n((p0[0] - gx) / gw, 6), exitY=_n((p0[1] - gy) / gh, 6), exitDx=0, exitDy=0,
                     exitPerimeter=0)
        if destino:
            gx, gy, gw, gh = self.geo[destino]
            d.update(entryX=_n((pn[0] - gx) / gw, 6), entryY=_n((pn[1] - gy) / gh, 6), entryDx=0, entryDy=0,
                     entryPerimeter=0)
        geo = []
        if not origen:
            geo.append('<mxPoint x="{}" y="{}" as="sourcePoint"/>'.format(_n(p0[0]), _n(p0[1])))
        if not destino:
            geo.append('<mxPoint x="{}" y="{}" as="targetPoint"/>'.format(_n(pn[0]), _n(pn[1])))
        if len(puntos) > 2:
            geo.append('<Array as="points">{}</Array>'.format(
                "".join('<mxPoint x="{}" y="{}"/>'.format(_n(px), _n(py)) for px, py in puntos[1:-1])))
        x_rel = ""
        if etiqueta and pos:
            x_rel = ' x="-1"'
            geo.append('<mxPoint x="{}" y="{}" as="offset"/>'.format(_n(pos[0] - p0[0]), _n(pos[1] - p0[1])))
        self.celdas.append(
            '<mxCell id="{}" value="{}" style="{}" edge="1" parent="1"{}{}>'
            '<mxGeometry{} relative="1" as="geometry">{}</mxGeometry></mxCell>'
            .format(id, _attr(html.escape(etiqueta, quote=False)), _attr(estilo("", **d)),
                    ' source="{}"'.format(origen) if origen else "",
                    ' target="{}"'.format(destino) if destino else "",
                    x_rel, "".join(geo)))
        return id

    # ------------------------------------------------------------------ archivo
    def xml(self):
        return ('<mxfile host="generar_figuras.py" type="device">\n'
                '  <diagram name="{0}" id="{0}">\n'
                '    <mxGraphModel dx="1200" dy="900" grid="1" gridSize="10" guides="1" tooltips="1" '
                'connect="1" arrows="1" fold="1" page="0" pageScale="1" pageWidth="850" pageHeight="1100" '
                'math="0" shadow="0">\n      <root>\n        <mxCell id="0"/>\n'
                '        <mxCell id="1" parent="0"/>\n        {1}\n      </root>\n    </mxGraphModel>\n'
                '  </diagram>\n</mxfile>\n').format(_attr(self.nombre), "\n        ".join(self.celdas))

    def guardar(self, ruta):
        with open(ruta, "w", encoding="utf-8") as f:
            f.write(self.xml())


# ----------------------------------------------------------------------------- pseudoalgoritmo
def pseudoalgoritmo(nombre, columnas, tam=13, alto_linea=21, sangria=18, pad=12, sep=34):
    """columnas: [(color, items)], items = (nivel, texto) o ("sub", color, items).
    Cada columna es un recuadro de color; los sub-bloques, recuadros anidados."""
    fig = Figura(nombre)

    def medir(items):
        w, h = 0.0, 0.0
        for it in items:
            if it[0] == "sub":
                sw, sh = medir(it[2])
                w = max(w, sw + 2 * 6)
                h += sh + 2 * 5
            else:
                w = max(w, it[0] * sangria + ancho(it[1], tam))
                h += alto_linea
        return w, h

    def dibujar(items, x, y, ancho_int, padre):
        for it in items:
            if it[0] == "sub":
                _, color, sub = it
                _, sh = medir(sub)
                xs = x + min(l[0] for l in sub if l[0] != "sub") * sangria - 6
                sid = fig.caja(xs, y, x + ancho_int + 6 - xs, sh + 10, "",
                               caja_color(color, borde=1.5), padre)
                y = dibujar(sub, x, y + 5, ancho_int, sid) + 5
            else:
                if it[1]:
                    fig.texto(x + it[0] * sangria, y, it[1], tam, alto_linea, padre)
                y += alto_linea
        return y

    x = 20.0
    for color, items in columnas:
        w, h = medir(items)
        cid = fig.caja(x, 20, w + 2 * pad, h + 2 * pad, "", caja_color(color, borde=2))
        dibujar(items, x + pad, 20 + pad, w, cid)
        x += w + 2 * pad + sep
    return fig


# ----------------------------------------------------------------------------- carta ASM
def carta_asm(nombre, nodos, aristas, tam=11, alto_linea=15, sep=22, carril=12):
    """Carta ASM en una columna, como la del Taller 6.

    nodos:   [(id, tipo, [líneas])] en el orden de la columna;
             tipo = "estado" (rectángulo), "decision" (rombo) o "cond" (óvalo).
    aristas: [(desde, hasta, etiqueta)]. Si "hasta" es el nodo siguiente la
             flecha baja recta; si está arriba vuelve por la izquierda; si está
             más abajo salta por la derecha. Toda flecha entra por arriba.
    """
    fig = Figura(nombre)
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

    n_izq, _ = repartir(izq), repartir(der)
    cx = 20 + n_izq * carril + 18 + ancho_max / 2
    base_izq = cx - ancho_max / 2 - 18
    base_der = cx + ancho_max / 2 + 18

    # cajas
    for i in orden:
        p = pos[i]
        x0, y0, w, h = cx - p["w"] / 2, p["top"], p["w"], p["h"]
        if p["tipo"] == "decision":
            est = caja_color(COLOR_DECISION, tam, base="rhombus")
            lineas = p["lineas"]
        elif p["tipo"] == "cond":
            est = caja_color(COLOR_COND, tam, base="rounded=1", absoluteArcSize=1,
                             arcSize=_n(2 * min(h / 2, 14)))
            lineas = p["lineas"]
        else:
            est = caja_color(COLOR_ESTADO, tam)
            lineas = [(p["lineas"][0], True)] + p["lineas"][1:]
        p["id"] = fig.caja(x0, y0, w, h, html_lineas(lineas), est, id=i)

    # flechas rectas
    for a, b, et in rectas:
        pa, pb = pos[a], pos[b]
        y1 = pa["top"] + pa["h"]
        fig.flecha([(cx, y1), (cx, pb["top"])], a, b, et, (cx + 5 + ancho(et, tam - 1) / 2 + 1, y1 + 7))
    # regresos (izquierda) y saltos (derecha): salen por el lado y entran por arriba
    for lista, base, signo in ((izq, base_izq, -1), (der, base_der, 1)):
        for a, b, et, _, _, k in lista:
            pa, pb = pos[a], pos[b]
            ymid = pa["top"] + pa["h"] / 2
            xs = cx + signo * pa["w"] / 2
            xl = base + signo * k * carril
            yent = pb["top"] - sep / 2
            fig.flecha([(xs, ymid), (xl, ymid), (xl, yent), (cx, yent), (cx, pb["top"])], a, b, et,
                       (xs + signo * (6 + ancho(et, tam - 1) / 2), ymid - 8))
    return fig
