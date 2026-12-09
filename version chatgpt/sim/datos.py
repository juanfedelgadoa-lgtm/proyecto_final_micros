"""Referencia directa de K-medoides y codificación de la ROM del proyecto."""


def rom_de(puntos, k, extendida=False):
    m = len(puntos)
    if not 2 <= k <= 15 or not k < m <= 1024:
        raise ValueError("Se requiere 2 <= k <= 15 y k < m <= 1024")
    d = len(puntos[0])
    if not 2 <= d <= 10 or any(len(p) != d for p in puntos):
        raise ValueError("Todos los puntos deben tener la misma dimensión de 2 a 10")
    if any(not -512 <= v <= 511 for p in puntos for v in p):
        raise ValueError("Hay una coordenada fuera de 10 bits con signo")
    cabecera = [k << 7, m - 1, d - 1] if extendida or m > 127 else [(k << 7) | m]
    return cabecera + [v & 1023 for p in puntos for v in p]


def distancia(a, b):
    return sum(abs(x - y) for x, y in zip(a, b))


def referencia(puntos, k, tope=255):
    m = len(puntos)
    centros = list(range(k))

    def asignar(i):
        return min(range(k), key=lambda j: (distancia(puntos[i], puntos[centros[j]]), j))

    g = list(range(k)) + [asignar(i) for i in range(k, m)]
    for _ in range(tope):
        for j in range(k):
            miembros = [i for i in range(m) if g[i] == j]
            if miembros:
                previo = centros[j]
                centros[j] = min(
                    miembros,
                    key=lambda p: (
                        sum(distancia(puntos[p], puntos[q]) for q in miembros),
                        p != previo,
                        p,
                    ),
                )
        siguiente = [asignar(i) for i in range(m)]
        if siguiente == g:
            return [puntos[p] for p in centros], False
        g = siguiente
    return [puntos[p] for p in centros], True


TABLERO = [(0, 0), (2, 0), (4, 0), (5, 0), (6, 0)]
