#!/usr/bin/env bash
# =============================================================================
# simular.sh  -  compila el RTL con GHDL y ejecuta el banco de pruebas en cada
#                caso de sim/casos/lista.txt.
#
# Uso:
#   ./sim/simular.sh            todos los casos
#   ./sim/simular.sh tablero    solo los casos indicados
#   GHDL=/ruta/ghdl ./sim/simular.sh
#
# Requisitos: GHDL >= 3 y Python 3 (para generar los casos si no existen).
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SIM="$RAIZ/sim"
GHDL="${GHDL:-ghdl}"
TRABAJO="$SIM/trabajo"
OPC=(--std=08 --workdir="$TRABAJO" -frelaxed)

RTL=(
  "$RAIZ/rtl/kmed_pkg.vhd"
  "$RAIZ/rtl/ram_dp.vhd"
  "$RAIZ/rtl/ram_salida.vhd"
  "$RAIZ/rtl/camino_datos.vhd"
  "$RAIZ/rtl/unidad_control.vhd"
  "$RAIZ/rtl/k_medoides.vhd"
  "$RAIZ/rtl/bcd_secuencial.vhd"
  "$RAIZ/rtl/presentacion.vhd"
  "$RAIZ/rtl/lcd_hd44780.vhd"
  "$RAIZ/rtl/hex7seg.vhd"
  "$RAIZ/rtl/rom_contenido_pkg.vhd"
  "$RAIZ/rtl/rom_datos.vhd"
  "$RAIZ/rtl/top_de2_115.vhd"
)

if [ ! -f "$SIM/casos/lista.txt" ]; then
  python3 "$RAIZ/modelo/generar_casos.py"
fi

rm -rf "$TRABAJO"
mkdir -p "$TRABAJO"

# 1) El RTL debe ser VHDL-93 válido (Quartus II antiguos no aceptan todo VHDL-2008)
echo "== Revisión de sintaxis VHDL-93 del RTL"
mkdir -p "$TRABAJO/v93"
"$GHDL" -a --std=93 --workdir="$TRABAJO/v93" "${RTL[@]}"

# 2) Compilación para simulación
echo "== Compilación"
"$GHDL" -a "${OPC[@]}" "${RTL[@]}" "$SIM/tb_k_medoides.vhd" "$SIM/tb_sistema.vhd"
"$GHDL" -e "${OPC[@]}" tb_k_medoides
"$GHDL" -e "${OPC[@]}" tb_sistema

# 3) Casos
if [ "$#" -gt 0 ]; then
  CASOS=("$@")
else
  mapfile -t CASOS < "$SIM/casos/lista.txt"
fi

: > "$SIM/casos/resultados.txt"
fallas=0
cd "$SIM"
for caso in "${CASOS[@]}"; do
  [ -z "$caso" ] && continue
  repetir=false
  [ "$caso" = "tablero" ] && repetir=true
  if ! "$GHDL" -r "${OPC[@]}" tb_k_medoides -gCASO="$caso" -gCARPETA=casos \
        -gREPETIR=$repetir --assert-level=error --ieee-asserts=disable-at-0 > "$TRABAJO/$caso.log" 2>&1; then
    echo "FALLA  $caso  (ver sim/trabajo/$caso.log)"
    tail -5 "$TRABAJO/$caso.log"
    fallas=$((fallas + 1))
  else
    grep -h "OK, T" "$TRABAJO/$caso.log" | sed 's/.*report note): //'
  fi
done

# 4) Sistema completo: procesador + RAM + presentación + controlador de LCD
echo "== Sistema completo (LCD)"
if ! "$GHDL" -r "${OPC[@]}" tb_sistema --assert-level=error --ieee-asserts=disable-at-0 > "$TRABAJO/sistema.log" 2>&1; then
  echo "FALLA  tb_sistema (ver sim/trabajo/sistema.log)"
  tail -15 "$TRABAJO/sistema.log"
  fallas=$((fallas + 1))
else
  grep -h "LCD" "$TRABAJO/sistema.log" | sed 's/.*report note): //'
fi

echo "== Resultados en sim/casos/resultados.txt"
column -t "$SIM/casos/resultados.txt" 2>/dev/null || cat "$SIM/casos/resultados.txt"
if [ "$fallas" -ne 0 ]; then
  echo "$fallas caso(s) con fallas"
  exit 1
fi
echo "Todos los casos coinciden con el modelo de referencia."
