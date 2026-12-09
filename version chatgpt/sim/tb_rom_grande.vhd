library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_arith.conv_std_logic_vector;
use work.km_tipos.all;
use work.vectores_km.all;

entity tb_rom_grande is
end tb_rom_grande;

architecture banco of tb_rom_grande is
  constant MAXIMO : caso_t := CASOS(8);
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal termina : std_logic := '0';
  signal x : dirrom_t;
  signal y : palabra_t;
  signal leer, hab, pulso, fin, fallo, limite, valido : std_logic;
  signal sel, dir, dim : grupo_t := x"0";
  signal dato : centro_t;
  signal t : ciclos_t;
begin
  clk <= not clk after 5 ns when termina = '0' else '0';

  rom: entity work.rom_km port map (clk, leer, x, y);
  dut: entity work.asm_k_medoides
    generic map (ROM_SINCRONA => '1')
    port map (clk, rst, '1', y, x"1", x, leer, sel, hab, pulso, fin, fallo,
              limite, dir, dato, valido, dim, t);

  process
  begin
    wait for 20 ns;
    rst <= '0';
    wait until fin = '1';
    assert fallo = '0' and limite = '0' and hab = '0' and dim = x"9"
      report "La ROM generada no completo el caso maximo" severity failure;
    for j in 0 to MAXIMO.k - 1 loop
      sel <= conv_std_logic_vector(j, 4);
      wait until falling_edge(clk);
      assert valido = '1' and dato = MAXIMO.esperado(j)
        report "Centro incorrecto en la ROM generada" severity failure;
    end loop;
    report "ROM generada verificada con 1024 puntos, D=10, k=15";
    termina <= '1';
    wait;
  end process;

  process
  begin
    wait for 15 ms;
    assert termina = '1' report "La ROM generada no termina" severity failure;
    wait;
  end process;
end banco;
