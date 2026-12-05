library ieee;
use ieee.std_logic_1164.all;
use work.km_tipos.all;

entity tb_limite is
end tb_limite;

architecture banco of tb_limite is
  signal clk : std_logic := '0';
  signal rst, inicio : std_logic := '1';
  signal termina : std_logic := '0';
  signal x : dirrom_t;
  signal y : palabra_t;
  signal leer, hab, pulso, fin, error_rom, limite, valido : std_logic;
  signal sel, dir, dim : grupo_t := x"0";
  signal dato : centro_t;
  signal t : ciclos_t;
begin
  clk <= not clk after 10 ns when termina = '0' else '0';

  rom: entity work.rom_km port map (clk, leer, x, y);
  dut: entity work.asm_k_medoides
    generic map (ROM_SINCRONA => '1', MAX_RONDAS => x"01")
    port map (clk, rst, inicio, y, x"1", x, leer, sel, hab, pulso, fin, error_rom,
              limite, dir, dato, valido, dim, t);

  process
  begin
    wait for 40 ns;
    rst <= '0';
    wait until fin = '1';
    wait until falling_edge(clk);
    assert limite = '1' and hab = '0' and error_rom = '0'
      report "El limite de una ronda debe senalizarse" severity failure;
    assert dato = x"0000000000000000000000000" severity failure;
    sel <= x"1";
    wait until falling_edge(clk);
    assert valido = '1' and dato = x"0000000000000000000000004"
      report "Centro al alcanzar el limite" severity failure;
    report "Tope de rondas verificado con resultado parcial";
    termina <= '1';
    wait;
  end process;

  process
  begin
    wait for 10 us;
    assert termina = '1' report "El tope no detuvo el algoritmo" severity failure;
    wait;
  end process;
end banco;
