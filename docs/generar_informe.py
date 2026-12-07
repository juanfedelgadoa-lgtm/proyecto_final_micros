"""Genera el informe corto del proyecto en Word: docs/informe_final.docx

Usa las figuras PNG de docs/figuras/ (exportadas de los .drawio). Los espacios
para imágenes que salen de ISE, ISim o de fotos de la tarjeta quedan como
recuadros grises con la descripción de lo que va ahí.

Requiere:  pip install python-docx pillow
Uso:       python3 docs/generar_informe.py
"""
import io
import os

from docx import Document
from docx.enum.section import WD_ORIENT, WD_SECTION
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_ROW_HEIGHT_RULE, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
FIG = os.path.join(AQUI, "figuras")
SALIDA = os.path.join(AQUI, "informe_final.docx")
FUENTE = "Times New Roman"
GRIS = RGBColor(0x59, 0x59, 0x59)

doc = Document()
n_fig = [0]
n_tab = [0]


# ----------------------------------------------------------------------------- formato
def fuente_estilo(nombre, tam, negrita=False):
    st = doc.styles[nombre]
    st.font.name = FUENTE
    st.font.size = Pt(tam)
    st.font.bold = negrita
    st.font.italic = False
    st.font.color.rgb = RGBColor(0, 0, 0)
    rpr = st.element.get_or_add_rPr()
    col = rpr.find(qn("w:color"))
    if col is not None:
        for a in ("w:themeColor", "w:themeShade", "w:themeTint"):
            col.attrib.pop(qn(a), None)
    rf = rpr.find(qn("w:rFonts"))
    if rf is None:
        rf = OxmlElement("w:rFonts")
        rpr.append(rf)
    for a in ("w:asciiTheme", "w:hAnsiTheme", "w:eastAsiaTheme", "w:cstheme"):
        rf.attrib.pop(qn(a), None)
    for a in ("w:ascii", "w:hAnsi", "w:eastAsia", "w:cs"):
        rf.set(qn(a), FUENTE)
    return st


def preparar():
    s = doc.sections[0]
    s.page_width, s.page_height = Cm(21.59), Cm(27.94)          # carta
    s.left_margin = s.right_margin = s.top_margin = s.bottom_margin = Cm(2)
    normal = fuente_estilo("Normal", 11)
    normal.paragraph_format.space_after = Pt(4)
    normal.paragraph_format.line_spacing = 1.0
    for nombre, tam in (("Heading 1", 12), ("Heading 2", 11)):
        st = fuente_estilo(nombre, tam, negrita=True)
        st.paragraph_format.space_before = Pt(10)
        st.paragraph_format.space_after = Pt(4)
        st.paragraph_format.keep_with_next = True
        fuente_estilo(nombre + " Char", tam, negrita=True)


def ancho_util():
    s = doc.sections[-1]
    return (s.page_width - s.left_margin - s.right_margin) / 360000.0   # en cm


def parrafo(texto="", negrita=False, cursiva=False, tam=None, alinear=WD_ALIGN_PARAGRAPH.JUSTIFY,
            color=None, despues=None):
    p = doc.add_paragraph()
    p.alignment = alinear
    if despues is not None:
        p.paragraph_format.space_after = Pt(despues)
    if texto:
        agregar(p, texto, negrita, cursiva, tam, color)
    return p


def agregar(p, texto, negrita=False, cursiva=False, tam=None, color=None):
    """Agrega texto a un párrafo; **así** va en negrita."""
    partes = texto.split("**")
    for k, t in enumerate(partes):
        if not t:
            continue
        r = p.add_run(t)
        r.bold = negrita or (k % 2 == 1)
        r.italic = cursiva
        if tam:
            r.font.size = Pt(tam)
        if color:
            r.font.color.rgb = color
    return p


def titulo(texto, nivel=1):
    return doc.add_heading(texto, level=nivel)


def vinetas(items):
    for t in items:
        p = doc.add_paragraph(style="List Bullet")
        p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
        p.paragraph_format.space_after = Pt(2)
        agregar(p, t)


def pie_figura(texto):
    n_fig[0] += 1
    p = parrafo(alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=8)
    agregar(p, "Figura {}. ".format(n_fig[0]), negrita=True, tam=9.5)
    agregar(p, texto, tam=9.5)
    return n_fig[0]


def pie_tabla(texto):
    n_tab[0] += 1
    p = parrafo(alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=2)
    p.paragraph_format.keep_with_next = True
    agregar(p, "Tabla {}. ".format(n_tab[0]), negrita=True, tam=9.5)
    agregar(p, texto, tam=9.5)
    return n_tab[0]


def bordes_celda(celda, color="808080", estilo="single", grosor=8):
    tcpr = celda._tc.get_or_add_tcPr()
    b = OxmlElement("w:tcBorders")
    for lado in ("top", "left", "bottom", "right"):
        e = OxmlElement("w:" + lado)
        e.set(qn("w:val"), estilo)
        e.set(qn("w:sz"), str(grosor))
        e.set(qn("w:color"), color)
        b.append(e)
    tcpr.append(b)


def sombra_celda(celda, color):
    tcpr = celda._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    tcpr.append(shd)


def sin_bordes(tabla):
    tblpr = tabla._tbl.tblPr
    b = OxmlElement("w:tblBorders")
    for lado in ("top", "left", "bottom", "right", "insideH", "insideV"):
        e = OxmlElement("w:" + lado)
        e.set(qn("w:val"), "nil")
        b.append(e)
    tblpr.append(b)


def figura(archivo, texto, ancho_cm=None):
    ancho_cm = ancho_cm or ancho_util()
    p = parrafo(alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=2)
    p.paragraph_format.keep_with_next = True
    p.add_run().add_picture(os.path.join(FIG, archivo), width=Cm(ancho_cm))
    return pie_figura(texto)


def _texto_espacio(celda, descripcion):
    celda.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    p = celda.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    agregar(p, "[Espacio para imagen]", negrita=True, tam=10, color=GRIS)
    p2 = celda.add_paragraph()
    p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
    agregar(p2, descripcion, cursiva=True, tam=9.5, color=GRIS)


def espacio_imagen(descripcion, pie, alto_cm=6.0, ancho_cm=12.0):
    """Recuadro gris donde el autor pega una captura o una foto."""
    t = doc.add_table(rows=1, cols=1)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    fila = t.rows[0]
    fila.height = Cm(alto_cm)
    fila.height_rule = WD_ROW_HEIGHT_RULE.EXACTLY
    c = t.cell(0, 0)
    c.width = Cm(ancho_cm)
    bordes_celda(c, estilo="dashed")
    sombra_celda(c, "F2F2F2")
    _texto_espacio(c, descripcion)
    return pie_figura(pie)


def espacios_pareja(items, alto_cm=5.5):
    """Dos recuadros lado a lado, cada uno con su pie de figura."""
    w = (ancho_util() - 0.6) / 2
    t = doc.add_table(rows=2, cols=2)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    sin_bordes(t)
    t.rows[0].height = Cm(alto_cm)
    t.rows[0].height_rule = WD_ROW_HEIGHT_RULE.EXACTLY
    for k, (desc, pie) in enumerate(items):
        c = t.cell(0, k)
        c.width = Cm(w)
        bordes_celda(c, estilo="dashed")
        sombra_celda(c, "F2F2F2")
        _texto_espacio(c, desc)
        n_fig[0] += 1
        cp = t.cell(1, k)
        cp.width = Cm(w)
        p = cp.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        agregar(p, "Figura {}. ".format(n_fig[0]), negrita=True, tam=9.5)
        agregar(p, pie, tam=9.5)
    parrafo(despues=2)


def tabla(encabezado, filas, anchos, tam=9.5, izq=(0,)):
    """izq: columnas alineadas a la izquierda; las demás van centradas."""
    t = doc.add_table(rows=1 + len(filas), cols=len(encabezado))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    for j, a in enumerate(anchos):
        t.columns[j].width = Cm(a)
    for i, fila in enumerate([encabezado] + filas):
        for j, valor in enumerate(fila):
            c = t.cell(i, j)
            c.width = Cm(anchos[j])
            c.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            p = c.paragraphs[0]
            p.paragraph_format.space_after = Pt(0)
            p.alignment = WD_ALIGN_PARAGRAPH.LEFT if (i > 0 and j in izq) else WD_ALIGN_PARAGRAPH.CENTER
            agregar(p, str(valor), negrita=(i == 0), tam=tam)
            if i == 0:
                sombra_celda(c, "DAE8FC")
    parrafo(despues=4)
    return t


# ----------------------------------------------------------------------------- figuras partidas
def cortar_carta(archivo, partes):
    """Parte una carta ASM alta en franjas, cortando solo entre cajas."""
    im = Image.open(os.path.join(FIG, archivo)).convert("RGB")
    w, h = im.size
    rgb = im.load()
    # centro de la columna de la carta: donde más se repite el relleno de las cajas de estado
    relleno = (0xda, 0xe8, 0xfc)
    cuenta = [sum(1 for y in range(0, h, 2) if rgb[x, y] == relleno) for x in range(w)]
    tope = max(cuenta)
    llenas = [x for x in range(w) if cuenta[x] >= 0.99 * tope]
    cx = (llenas[0] + llenas[-1]) // 2
    px = im.convert("L").load()
    zona = [x for x in range(cx - 110, cx + 111) if abs(x - cx) > 6 and 0 <= x < w]

    def libre(y):
        return all(px[x, yy] > 245 for yy in range(max(0, y - 6), min(h, y + 7)) for x in zona)

    cortes = [0]
    for k in range(1, partes):
        meta = h * k // partes
        for d in range(0, h // partes):
            if meta - d > cortes[-1] and libre(meta - d):
                cortes.append(meta - d)
                break
            if meta + d < h and libre(meta + d):
                cortes.append(meta + d)
                break
    cortes.append(h)
    salida = []
    for a, b in zip(cortes, cortes[1:]):
        buf = io.BytesIO()
        im.crop((0, a, w, b)).save(buf, "PNG")
        buf.seek(0)
        salida.append((buf, b - a, w))
    return salida


def carta_en_columnas(archivo, partes, pie, por_pagina=2):
    franjas = cortar_carta(archivo, partes)
    w_col = (ancho_util() - 0.8) / por_pagina
    alto_max = max(hh for _, hh, _ in franjas)
    ancho_px = franjas[0][2]
    # que la franja más alta quepa en la página con su pie
    w_col = min(w_col, 21.5 * ancho_px / alto_max)
    paginas = [franjas[i:i + por_pagina] for i in range(0, len(franjas), por_pagina)]
    numero = n_fig[0] + 1
    for k, grupo in enumerate(paginas):
        t = doc.add_table(rows=1, cols=por_pagina)
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        t.autofit = False
        sin_bordes(t)
        for j in range(por_pagina):
            c = t.cell(0, j)
            c.width = Cm(w_col + 0.4)
            c.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.TOP
            if j < len(grupo):
                p = c.paragraphs[0]
                p.alignment = WD_ALIGN_PARAGRAPH.CENTER
                p.add_run().add_picture(grupo[j][0], width=Cm(w_col))
        p = parrafo(alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=6)
        if k == 0:
            n_fig[0] += 1
            agregar(p, "Figura {}. ".format(numero), negrita=True, tam=9.5)
            agregar(p, pie + (" (parte 1 de {}; se lee de arriba abajo, primero la columna izquierda)."
                              .format(len(paginas)) if len(paginas) > 1 else "."), tam=9.5)
        else:
            agregar(p, "Figura {} (continuación, parte {} de {}).".format(numero, k + 1, len(paginas)),
                    negrita=True, tam=9.5)
        if k < len(paginas) - 1:
            doc.add_page_break()
    return numero


def seccion(horizontal):
    s = doc.add_section(WD_SECTION.NEW_PAGE)
    ancho, alto = Cm(21.59), Cm(27.94)
    s.orientation = WD_ORIENT.LANDSCAPE if horizontal else WD_ORIENT.PORTRAIT
    s.page_width, s.page_height = (alto, ancho) if horizontal else (ancho, alto)
    s.left_margin = s.right_margin = s.top_margin = s.bottom_margin = Cm(2)
    return s


def figura_horizontal(archivo, pie):
    """Figura ancha en una página horizontal propia."""
    seccion(True)
    im = Image.open(os.path.join(FIG, archivo))
    w, h = im.size
    ancho_cm = min(ancho_util(), 16.0 * w / h)
    figura(archivo, pie, ancho_cm)
    seccion(False)


# ----------------------------------------------------------------------------- contenido
def portada():
    parrafo("PROCESADOR K-MEDOIDES CON CARTA ASM EN VHDL Y VISUALIZACIÓN EN LCD", negrita=True, tam=15,
            alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=6)
    parrafo("Proyecto final", tam=11, alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=2)
    parrafo("[Nombre del estudiante] – [código]      [Nombre del estudiante] – [código]", tam=11,
            alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=2)
    parrafo("Laboratorio de Análisis y Diseño de Microprocesadores – Prof. Andrés Gaona", tam=10.5,
            cursiva=True, alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=2)
    parrafo("Universidad Distrital Francisco José de Caldas – 9 de diciembre de 2026", tam=10.5,
            cursiva=True, alinear=WD_ALIGN_PARAGRAPH.CENTER, despues=10)

    p = parrafo()
    agregar(p, "Resumen — ", negrita=True)
    agregar(p, "Se diseñó un procesador que agrupa m puntos de D dimensiones en k grupos con el algoritmo "
               "K-medoides y la distancia Manhattan. El procesador se describió en VHDL como una carta ASM de "
               "17 estados, con 5 memorias RAM bipuerto y 5 sumadores/restadores, usando solo std_logic y "
               "std_logic_vector en complemento a 2. Lee los datos de una ROM, escribe los centros en una RAM "
               "de salida y cuenta los ciclos de reloj del proceso. Un visualizador de 4 estados muestra en la "
               "LCD de la tarjeta Spartan-3A/3AN los centros y el número de ciclos. El sistema ocupa 446 slices "
               "(7 %) del XC3S700AN, funciona a 50 MHz y resuelve la ROM de prueba (64 puntos, D = 8, k = 4) "
               "en 13 473 ciclos (0,27 ms).")
    p = parrafo(despues=8)
    agregar(p, "Palabras clave — ", negrita=True)
    agregar(p, "K-medoides, carta ASM, VHDL, FPGA, Spartan-3A, LCD.", cursiva=True)


def introduccion():
    titulo("I. INTRODUCCIÓN")
    parrafo("El agrupamiento K-medoides divide un conjunto de puntos en k grupos y elige como centro de cada "
            "grupo a uno de sus propios puntos, el medoide [1]. A diferencia de K-means, el centro siempre es un "
            "dato real, y con la distancia Manhattan todos los cálculos son sumas y restas de enteros, lo que lo "
            "hace adecuado para hardware.")
    parrafo("En este proyecto el algoritmo se implementa como un procesador dedicado, descrito en alto nivel con "
            "una carta ASM, siguiendo el estilo de los ejemplos de clase. Cada estado de la carta dura un ciclo "
            "de reloj, así que el número de ciclos del proceso (T) se puede contar y comparar entre diseños.")

    titulo("II. OBJETIVOS")
    p = parrafo()
    agregar(p, "General: ", negrita=True)
    agregar(p, "diseñar e implementar en la FPGA de la tarjeta Spartan-3A/3AN un procesador K-medoides "
               "modelado con carta ASM.")
    parrafo("Específicos:", negrita=True, despues=2)
    vinetas([
        "Plantear el pseudoalgoritmo y la carta ASM del procesador y del visualizador.",
        "Describir el diseño en VHDL con máximo 10 RAM bipuerto y 5 sumadores/restadores, solo con "
        "std_logic y std_logic_vector.",
        "Verificar el diseño por simulación con varios juegos de datos.",
        "Mostrar en la LCD los centros encontrados y el número de ciclos.",
    ])


def marco():
    titulo("III. MARCO TEÓRICO")
    titulo("A. K-medoides", 2)
    parrafo("El algoritmo parte de k centros iniciales y repite dos pasos hasta que nada cambie: (1) asignar "
            "cada punto al centro más cercano y (2) elegir en cada grupo el medoide, que es el miembro con menor "
            "suma de distancias a los demás miembros. La distancia entre dos puntos a y b es la Manhattan:")
    parrafo("d(a, b) = Σ |aᵣ − bᵣ|,   r = 1 … D", cursiva=True, alinear=WD_ALIGN_PARAGRAPH.CENTER)
    titulo("B. Carta ASM", 2)
    parrafo("Una carta ASM (Algorithmic State Machine) describe un sistema digital con tres tipos de caja: la "
            "caja de estado (rectángulo, un ciclo de reloj, con sus transferencias de registros), la caja de "
            "decisión (rombo) y la caja de salida condicional (óvalo), que solo actúa si se toma ese camino. "
            "En VHDL cada estado es una opción de un case dentro de un proceso con reloj.")
    titulo("C. Memorias en la Spartan-3A", 2)
    parrafo("La FPGA tiene bloques RAMB16 de 18 Kbit con dos puertos y lectura síncrona: el dato sale en el "
            "ciclo siguiente a la dirección [3], [4]. Las memorias pequeñas pueden armarse con LUT (RAM "
            "distribuida), que se leen en el mismo ciclo.")
    titulo("D. LCD de la tarjeta", 2)
    parrafo("La tarjeta tiene una pantalla de 2 líneas por 16 caracteres con controlador compatible con el "
            "HD44780, manejada con un bus de 8 bits (LCD_DB) y las señales E, RS y RW [2], [5]. Antes de "
            "escribir se configura con las órdenes 38h, 06h, 0Ch y 01h.")


def diseno():
    titulo("IV. DISEÑO")
    titulo("A. Especificaciones", 2)
    pie_tabla("Requisitos de la guía y cómo se cumplen.")
    tabla(["Requisito", "Diseño"], [
        ["Máximo 10 memorias RAM bipuerto", "5: X, G, L, banco C y RAM de salida"],
        ["Máximo 5 sumadores/restadores", "5: U1 … U5 (confirmado en el reporte de XST)"],
        ["Solo std_logic / std_logic_vector, complemento a 2",
         "Sin variables, constantes, genéricos, unsigned ni signed"],
        ["Datos en una ROM con puertos x (dirección) e y (dato)",
         "Palabra 0: k (17:14), D (13:10), m (9:0); luego las coordenadas"],
        ["RAM de salida con habilitador, un bus de datos E/S y uno de direcciones",
         "hab_ram, we_ram, dir_ram = 16·j + r, datos_ram (inout)"],
        ["Contar los ciclos del proceso", "T cuenta los ciclos con hab_ram = 1"],
    ], [7.5, 9.0], izq=(0, 1))

    titulo("B. Caja negra", 2)
    parrafo("La Fig. 1 muestra las entradas y salidas del procesador. Al recibir el pulso de inicio, el "
            "procesador lee la ROM (leer_rom = 1), calcula los centros y los escribe en la RAM de salida. "
            "hab_ram queda en 1 desde la primera lectura hasta la última escritura, y t_ciclos cuenta esos ciclos.")
    figura("caja_negra.png", "Caja negra del procesador K-medoides.", 12.5)

    titulo("C. Diagrama de bloques del sistema", 2)
    parrafo("El sistema en la tarjeta (Fig. 2) une el procesador con la ROM de datos, la RAM de salida, el "
            "visualizador de la LCD y un antirrebote para los botones. Mientras el procesador trabaja "
            "(hab_ram = 1) él pone la dirección de la RAM; al terminar, la pone el visualizador.")
    figura("sistema.png", "Diagrama de bloques del sistema (top_kmedoides).", 16.5)

    titulo("D. Caja gris", 2)
    parrafo("La Fig. 3 muestra el camino de datos. Las cinco operaciones aritméticas se escriben una sola vez "
            "(Tabla 2) y los estados toman su resultado. U3 cuenta varios índices a la vez: cuando un campo "
            "llega a su límite, la máscara lo llena de unos, el +1 lo vuelve 0 y el acarreo pasa al campo siguiente.")
    figura("caja_gris.png", "Caja gris: unidad de control y camino de datos del procesador.", 14.5)
    pie_tabla("Sumadores y restadores del procesador.")
    tabla(["Unidad", "Operación", "Bits", "Uso"], [
        ["U1", "t + 1", "27", "Conteo de ciclos T"],
        ["U2", "aux + 1 o j + 1", "14", "Dirección de la ROM, último de la lista L, grupo j"],
        ["U3", "(cnt or masc) + 1", "25", "Índices {i, h, r}, q, {u, t, r} y r de la salida"],
        ["U4", "qa − qb", "11", "Diferencia de coordenadas"],
        ["U5", "acc + |dif|", "24", "Acumula distancias y costos; |d| = (d xor s) + s"],
    ], [1.6, 3.4, 1.2, 10.3], izq=(3,))

    titulo("E. Pseudoalgoritmo", 2)
    parrafo("El pseudoalgoritmo (Fig. 4) tiene cuatro partes: carga de la ROM y semillas (rosado), asignación "
            "de cada punto al centro más cercano (rojo, con el cálculo de la distancia en azul), cálculo del "
            "medoide de cada grupo (verde: lista de miembros en amarillo y costo de cada candidato en café) y "
            "escritura de los centros en la RAM de salida (morado). En un empate gana el grupo de menor índice "
            "y, en el medoide, el centro anterior.")
    figura_horizontal("pseudoalgoritmo.png", "Pseudo algoritmo propuesto para la solución del problema planteado.")

    titulo("F. Carta ASM del procesador", 2)
    parrafo("La carta (Fig. 5) tiene 17 estados, S0 … S16. Los estados en azul son ciclos de reloj, los rombos "
            "amarillos son decisiones y los óvalos verdes son asignaciones condicionales. La Tabla 3 relaciona "
            "cada estado con su nombre en kmedoides.vhd.")
    pie_tabla("Estados de la carta ASM y su nombre en el VHDL.")
    tabla(["Estado", "VHDL", "Función"], [
        ["S0", "s0", "Espera el pulso de inicio"],
        ["S1, S2", "s_cab1, s_cab2", "Lee la cabecera de la ROM: k, D y m"],
        ["S3, S4", "s_lee1, s_lee2", "Copia las coordenadas a la RAM X; semillas C[i] = i"],
        ["S5, S6", "s_cer, s_cerf", "Centro más cercano de cada punto; guarda G[i]"],
        ["S7, S8", "s_lis, s_scan", "Arma la lista L de miembros del grupo j"],
        ["S9 … S12", "s_mc0, s_med, s_md1, s_md2", "Costo de cada candidato a medoide, con poda"],
        ["S13", "s_gf", "Guarda el medoide C[j] y decide la siguiente fase"],
        ["S14, S15", "s_sal1, s_sal2", "Escribe los centros en la RAM de salida"],
        ["S16", "s_fin", "Fin (final = 1); espera un nuevo inicio"],
    ], [2.2, 5.0, 9.3], izq=(0, 1, 2))
    doc.add_page_break()
    carta_en_columnas("asm_kmedoides.png", 4, "Diagrama ASM del algoritmo de solución propuesto")

    titulo("G. Visualizador", 2)
    parrafo("El visualizador (Fig. 6 y Fig. 7) es una carta ASM de 4 estados: espera de arranque, órdenes de "
            "configuración, dirección de línea y caracteres. Un contador hace de habilitador, así que no se "
            "necesita divisor de frecuencia. Un solo convertidor binario a BCD (doble dabble, 32 "
            "desplazamientos) convierte la coordenada al empezar la línea 1 y T al empezar la línea 2. "
            "SW3 … SW0 eligen el centro y BTN_EAST la coordenada.")
    figura_horizontal("pseudo_visualizador.png", "Pseudo algoritmo del visualizador.")
    carta_en_columnas("asm_visualizador.png", 2, "Diagrama ASM del visualizador")


def simulacion():
    titulo("V. SIMULACIÓN")
    parrafo("El banco de prueba tb_kmedoides conecta el procesador con la RAM de salida real, lee los k·D "
            "valores escritos y los compara con un modelo de referencia en Python. También revisa que T empiece "
            "con leer_rom y termine con la última escritura.")
    espacio_imagen("Simulación en ISim de tb_kmedoides con el caso «tablero»: clk, inicio, leer_rom, "
                   "hab_ram, we_ram, dir_ram, datos_ram, final y t_ciclos.",
                   "Simulación del procesador con el caso «tablero».", alto_cm=6.5, ancho_cm=16.5)
    espacio_imagen("Detalle del final de la simulación: escrituras en la RAM de salida, final = 1 y "
                   "t_ciclos = 224.", "Final de la simulación del caso «tablero».", alto_cm=5.0, ancho_cm=16.5)

    titulo("A. Prueba de escritorio", 2)
    parrafo("Juego «tablero»: puntos (0,0), (2,0), (4,0), (5,0) y (6,0), con k = 2.")
    pie_tabla("Prueba de escritorio del caso «tablero».")
    tabla(["Paso", "Centros", "Grupos G", "Detalle"], [
        ["Semillas", "(0,0), (2,0)", "0, 1, –, –, –", "Los primeros k puntos"],
        ["Asignación", "", "0, 1, 1, 1, 1", "(4,0), (5,0), (6,0) quedan más cerca de (2,0)"],
        ["Medoides 1", "(0,0), (4,0)", "", "Grupo 1: costos 9, 5, 5, 7; gana (4,0)"],
        ["Reasignación 1", "", "0, 0, 1, 1, 1", "(2,0) empata y queda en el grupo 0"],
        ["Medoides 2", "(0,0), (5,0)", "", "Grupo 1 = {(4,0), (5,0), (6,0)}: costos 3, 2, 3"],
        ["Reasignación 2", "", "0, 0, 1, 1, 1", "Sin cambios: termina"],
        ["Salida", "(0,0), (5,0)", "", "La simulación da lo mismo con T = 224"],
    ], [2.8, 2.8, 3.0, 7.9], izq=(0, 3))

    titulo("B. Casos de prueba", 2)
    parrafo("Se simularon 53 casos (los del documento, casos de borde y 40 aleatorios) y 300 casos de estrés; "
            "todos dieron los centros del modelo de referencia. La Tabla 5 resume algunos.")
    pie_tabla("Ciclos de reloj (T) por caso.")
    tabla(["Caso", "m", "D", "k", "T (ciclos)", "Tiempo a 50 MHz"], [
        ["tablero", "5", "2", "2", "224", "4,5 µs"],
        ["separados (ROM de la tarjeta)", "64", "8", "4", "13 473", "0,27 ms"],
        ["dispersos", "64", "10", "6", "46 985", "0,94 ms"],
        ["d10_k15", "40", "10", "15", "22 612", "0,45 ms"],
        ["grande_agrupado", "1024", "4", "8", "1 162 226", "23 ms"],
        ["grande_aleatorio", "1024", "10", "15", "1 929 818", "39 ms"],
    ], [5.2, 1.4, 1.2, 1.2, 3.0, 3.2], izq=(0,))


def implementacion():
    titulo("VI. IMPLEMENTACIÓN")
    parrafo("El diseño se sintetizó en ISE 14.7 para el XC3S700AN-FGG484, velocidad −5, con Optimization "
            "Goal = Area. La Tabla 6 muestra los recursos del sistema completo.")
    pie_tabla("Recursos del sistema completo (ISE 14.7, Area).")
    tabla(["Recurso", "Usado", "Disponible", "%"], [
        ["Slices", "446", "5 888", "7"],
        ["Flip-flops", "297", "11 776", "2"],
        ["LUT de 4 entradas", "789", "11 776", "6"],
        ["RAMB16", "14", "20", "70"],
        ["IOB", "27", "372", "7"],
        ["Sumadores/restadores", "5", "máx. 5", ""],
        ["Mejor periodo tras Place & Route", "18,09 ns", "20 ns (50 MHz)", ""],
    ], [6.0, 3.0, 3.5, 1.5], izq=(0,))
    espacio_imagen("Resumen de utilización del diseño en ISE (Design Summary) o reporte de MAP.",
                   "Resumen de recursos en ISE.", alto_cm=6.0, ancho_cm=15.0)
    espacio_imagen("Esquema RTL de top_kmedoides (View RTL Schematic).",
                   "Esquema RTL del sistema.", alto_cm=6.0, ancho_cm=15.0)
    espacios_pareja([
        ("Foto de la tarjeta con la LCD mostrando «C00 x01 = -399».", "Centro 0, coordenada 1 en la LCD."),
        ("Foto de la LCD mostrando «T=000013473».", "Número de ciclos en la LCD."),
    ])


def analisis():
    titulo("VII. ANÁLISIS DE RESULTADOS")
    parrafo("El número de ciclos crece con m·k·D en la asignación y con el tamaño de cada grupo en el cálculo "
            "de los medoides: la carga toma 2·m·D + 1 ciclos y cada punto se asigna en k·D + 2 ciclos. La poda "
            "descarta un candidato apenas su costo parcial deja de ser menor que el mejor, sin cambiar el "
            "resultado. En el caso más grande (1024 puntos, D = 10, k = 15) el proceso tarda 39 ms.")
    parrafo("Los 14 bloques RAMB16 son 10 de la RAM X (16 384 × 10 bits), 1 de G, 1 de L, 1 de la RAM de "
            "salida y 1 de la ROM de prueba. Para que XST use estos bloques, la lectura de las memorias va "
            "dentro del flanco de reloj; con lectura asíncrona la RAM X quedaría en LUT y no cabría en la FPGA. "
            "El banco C es pequeño y sí se lee en el mismo ciclo.")
    parrafo("Con Area el sistema usa 446 slices, 16 menos que con Speed. El camino crítico va del registro de "
            "estado, pasa por la lectura del banco C y el comparador de 25 bits, y llega al registro best: "
            "18,09 ns tras Place & Route, dentro de los 20 ns del reloj de 50 MHz.")


def conclusiones():
    titulo("VIII. CONCLUSIONES")
    vinetas([
        "La carta ASM se tradujo directamente a VHDL: cada caja de estado es una opción del case y dura un "
        "ciclo, lo que permitió contar los ciclos exactos del proceso.",
        "Escribir cada operación una sola vez y compartirla entre estados dejó el diseño en 5 "
        "sumadores/restadores; el contador con máscara cuenta tres índices con un solo sumador.",
        "La lectura síncrona de las memorias fue necesaria para usar los bloques RAMB16 de la FPGA.",
        "El sistema ocupa el 7 % de los slices y cumple 50 MHz, y los 53 casos de prueba y los 300 de estrés "
        "dieron los mismos centros que el modelo de referencia.",
        "El visualizador de 4 estados muestra los centros y T en la LCD sin divisor de frecuencia y con un "
        "solo convertidor binario a BCD.",
    ])


def referencias():
    titulo("REFERENCIAS")
    for r in [
        "[1] L. Kaufman y P. J. Rousseeuw, Finding Groups in Data: An Introduction to Cluster Analysis. "
        "Nueva York: Wiley, 1990.",
        "[2] Xilinx, Spartan-3A/3AN FPGA Starter Kit Board User Guide, UG334 (v1.1), 2008.",
        "[3] Xilinx, Spartan-3 Generation FPGA User Guide, UG331.",
        "[4] Xilinx, XST User Guide for Virtex-4, Virtex-5, Spartan-3, and Newer CPLD Devices, UG627.",
        "[5] Hitachi, HD44780U (LCD-II) Dot Matrix Liquid Crystal Display Controller/Driver, hoja de datos.",
        "[6] A. Gaona, guía del proyecto final y ejemplos de clase, Laboratorio de Análisis y Diseño de "
        "Microprocesadores, Universidad Distrital, 2026.",
    ]:
        p = parrafo(r, tam=10, alinear=WD_ALIGN_PARAGRAPH.LEFT, despues=2)
        p.paragraph_format.left_indent = Cm(0.8)
        p.paragraph_format.first_line_indent = Cm(-0.8)


if __name__ == "__main__":
    preparar()
    portada()
    introduccion()
    marco()
    diseno()
    simulacion()
    implementacion()
    analisis()
    conclusiones()
    referencias()
    doc.save(SALIDA)
    print("escrito:", SALIDA, "-", n_fig[0], "figuras,", n_tab[0], "tablas")
