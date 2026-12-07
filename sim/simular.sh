#!/usr/bin/env bash
# =============================================================================
# simular.sh  -  compila vhdl/ con GHDL y corre el banco de pruebas del
#                procesador en cada caso de sim/casos/lista.txt, luego el
#                sistema completo (LCD).
#
# Uso:
#   ./sim/simular.sh                 todos los casos
#   ./sim/simular.sh tablero extremos  solo esos casos
#   CARPETA=casos_estres ./sim/simular.sh   casos de estrés (generar_casos.py --estres N)
#   GHDL=/ruta/ghdl ./sim/simular.sh
#
# Los T quedan en sim/<CARPETA>/resultados.txt.
# Requisitos: GHDL >= 3 y Python 3.
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SIM="$RAIZ/sim"
V="$RAIZ/vhdl"
GHDL="${GHDL:-ghdl}"
CARPETA="${CARPETA:-casos}"
TRABAJO="$SIM/trabajo"
# --std=93c: VHDL-93 con las reglas de enlace de ISE (un componente declarado en un
# paquete se enlaza con la entidad del mismo nombre en work). -fsynopsys: std_logic_unsigned.
OPC=(--std=93c -fsynopsys -fexplicit --workdir="$TRABAJO")
EJEC=(--assert-level=error --ieee-asserts=disable)

FUENTES=(
  "$V/pack_kmedoides.vhd"
  "$V/ram_x.vhd" "$V/ram_g.vhd" "$V/ram_l.vhd" "$V/banco_c.vhd" "$V/ram_salida.vhd"
  "$V/kmedoides.vhd"
  "$V/antirrebote.vhd" "$V/ajuste_bcd.vhd" "$V/visualizador_lcd.vhd" "$V/rom_datos.vhd"
  "$V/top_kmedoides.vhd"
)

[ -f "$SIM/casos/lista.txt" ] || python3 "$RAIZ/modelo/generar_casos.py"

rm -rf "$TRABAJO"
mkdir -p "$TRABAJO"

echo "== Reglas de codificación"
python3 "$SIM/revisar_reglas.py"

echo "== Compilación (VHDL-93, como ISE)"
"$GHDL" -a "${OPC[@]}" "${FUENTES[@]}" "$SIM/tb_kmedoides.vhd" "$SIM/tb_sistema.vhd"
"$GHDL" -e "${OPC[@]}" tb_kmedoides
"$GHDL" -e "${OPC[@]}" tb_sistema

if [ "$#" -gt 0 ]; then
  CASOS=("$@")
else
  mapfile -t CASOS < "$SIM/$CARPETA/lista.txt"
fi

: > "$SIM/$CARPETA/resultados.txt"
fallas=0
cd "$SIM"
for caso in "${CASOS[@]}"; do
  [ -z "$caso" ] && continue
  repetir=false
  [ "$caso" = "tablero" ] && repetir=true
  if ! "$GHDL" -r "${OPC[@]}" tb_kmedoides -gCASO="$caso" -gCARPETA="$CARPETA" \
        -gREPETIR=$repetir "${EJEC[@]}" > "$TRABAJO/$caso.log" 2>&1; then
    echo "FALLA  $caso  (ver sim/trabajo/$caso.log)"
    tail -5 "$TRABAJO/$caso.log"
    fallas=$((fallas + 1))
  else
    grep -h "OK, T" "$TRABAJO/$caso.log" | sed 's/.*report note): //'
  fi
done

if [ "$CARPETA" = "casos" ] && [ "$#" -eq 0 ]; then
  echo "== ROM combinacional"
  for caso in tablero extremos dispersos d10_k15; do
    if ! "$GHDL" -r "${OPC[@]}" tb_kmedoides -gCASO="$caso" -gCARPETA=casos "-gROM_SINC='0'" \
          "${EJEC[@]}" > "$TRABAJO/$caso.comb.log" 2>&1; then
      echo "FALLA  $caso con ROM combinacional (ver sim/trabajo/$caso.comb.log)"
      fallas=$((fallas + 1))
    else
      grep -h "OK, T" "$TRABAJO/$caso.comb.log" | sed 's/.*report note): /ROM combinacional: /'
    fi
  done
  # el último caso sobrescribió resultados.txt con la ROM combinacional: se quitan esas líneas
  head -n "${#CASOS[@]}" "$SIM/casos/resultados.txt" > "$TRABAJO/r.txt"
  cp "$TRABAJO/r.txt" "$SIM/casos/resultados.txt"

  echo "== Sistema completo (procesador + RAM + visualizador + LCD)"
  if ! "$GHDL" -r "${OPC[@]}" tb_sistema "${EJEC[@]}" > "$TRABAJO/sistema.log" 2>&1; then
    echo "FALLA  tb_sistema (ver sim/trabajo/sistema.log)"
    tail -15 "$TRABAJO/sistema.log"
    fallas=$((fallas + 1))
  else
    grep -h "LCD" "$TRABAJO/sistema.log" | sed 's/.*report note): //'
  fi
fi

if [ "$fallas" -ne 0 ]; then
  echo "$fallas prueba(s) con fallas"
  exit 1
fi
echo "Todo coincide con el modelo de referencia."
