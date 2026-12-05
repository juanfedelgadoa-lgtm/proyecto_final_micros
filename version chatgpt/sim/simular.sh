#!/usr/bin/env bash
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
salida="${1:-$raiz/build/sim}"
ghdl_cmd="${GHDL:-ghdl}"
python_cmd="${PYTHON:-python3}"
opts=(--std=93 --ieee=synopsys -fexplicit)

mkdir -p "$salida"
cd "$salida"
fuentes=()
while IFS= read -r archivo; do
  fuentes+=("$raiz/$archivo")
done < "$raiz/ise/fuentes.txt"

mkdir -p rom_grande
"$python_cmd" "$raiz/sim/generar_vectores.py" vectores_km.vhd --rom-grande rom_grande/rom_km.vhd
"$ghdl_cmd" -a "${opts[@]}" "${fuentes[@]}" vectores_km.vhd \
  "$raiz/sim/receptor_lcd.vhd" "$raiz/sim/tb_algoritmo.vhd" \
  "$raiz/sim/tb_limite.vhd" "$raiz/sim/tb_lcd.vhd" "$raiz/sim/tb_tarjeta.vhd"

"$ghdl_cmd" -r "${opts[@]}" tb_algoritmo --ieee-asserts=disable | tee rom_combinacional.log
"$ghdl_cmd" -r "${opts[@]}" tb_algoritmo "-gROM_SINCRONA='1'" --ieee-asserts=disable | tee rom_registrada.log
for banco in tb_limite tb_lcd tb_tarjeta; do
  "$ghdl_cmd" -r "${opts[@]}" "$banco" --ieee-asserts=disable | tee "$banco.log"
done

"$ghdl_cmd" -a "${opts[@]}" --workdir=rom_grande "${fuentes[@]:0:8}" vectores_km.vhd \
  rom_grande/rom_km.vhd "$raiz/sim/tb_rom_grande.vhd"
"$ghdl_cmd" -r "${opts[@]}" --workdir=rom_grande tb_rom_grande --ieee-asserts=disable |
  tee tb_rom_grande.log
