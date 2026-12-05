library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.std_logic_arith.conv_std_logic_vector;
use work.km_tipos.all;
use work.vectores_km.all;

entity tb_algoritmo is
  generic (ROM_SINCRONA : std_logic := '0');
end tb_algoritmo;

architecture banco of tb_algoritmo is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal inicio, termina : std_logic := '0';
  signal prueba : natural range CASOS'range := 0;
  signal fallo : std_logic_vector(1 downto 0) := "00";
  signal x : dirrom_t;
  signal y, y_directo, y_reg : palabra_t;
  signal leer, hab, pulso, fin, error_rom, limite, valido, hab_d : std_logic;
  signal d, dim, sel, dir : grupo_t;
  signal dato : centro_t;
  signal t, observado, retenido : ciclos_t;
begin
  clk <= not clk after 5 ns when termina = '0' else '0';
  d <= CASOS(prueba).dim_in;
  y_directo <= "00010000101" when fallo = "01" else
               "00100000000" when fallo = "10" and x = "00000000000000" else
               "10000000100" when fallo = "10" else
               "00100000000" when fallo = "11" and x = "00000000000000" else
               "00000000100" when fallo = "11" and x = "00000000000001" else
               "00000001010" when fallo = "11" else
               CASOS(prueba).rom(conv_integer(x)) when leer = '1' else (others => '0');
  y <= y_reg when ROM_SINCRONA = '1' else y_directo;

  dut: entity work.asm_k_medoides
    generic map (ROM_SINCRONA => ROM_SINCRONA)
    port map (clk, rst, inicio, y, d, x, leer, sel, hab, pulso, fin, error_rom,
              limite, dir, dato, valido, dim, t);
  process(clk)
  begin
    if rising_edge(clk) then
      if leer = '1' then y_reg <= y_directo; end if;
      if rst = '1' then
        observado <= (others => '0');
        hab_d <= '0';
      else
        hab_d <= hab;
        if hab = '1' then observado <= observado + 1; end if;
        if hab = '1' and hab_d = '0' then
          assert leer = '1' and x = "00000000000000"
            report "T no arranca al solicitar la cabecera" severity failure;
        end if;
        if pulso = '1' then
          assert hab = '1' and fin = '0' report "Escritura fuera de Hab_RAM" severity failure;
        end if;
      end if;
    end if;
  end process;

  process
  begin
    for n in CASOS'range loop
      prueba <= n;
      rst <= '1';
      sel <= x"0";
      wait until falling_edge(clk);
      rst <= '0';
      inicio <= '1';
      wait until falling_edge(clk);
      inicio <= '0';
      for j in 0 to CASOS(n).k - 1 loop
        wait until rising_edge(clk) and pulso = '1';
        assert dir = conv_std_logic_vector(j, 4) and dato = CASOS(n).esperado(j)
          report CASOS(n).nombre & " escritura o centro incorrecto" severity failure;
      end loop;
      wait until falling_edge(clk);
      assert fin = '1' and hab = '0' and pulso = '0' and error_rom = '0' and limite = '0'
        report CASOS(n).nombre & " cierre incorrecto" severity failure;
      assert t = observado and dim = conv_std_logic_vector(CASOS(n).d-1, 4)
        report CASOS(n).nombre & " T o dimension incorrecta" severity failure;
      retenido <= t;
      report "CICLOS " & CASOS(n).nombre & " " & integer'image(conv_integer(t(29 downto 0)));
      for j in 0 to CASOS(n).k - 1 loop
        sel <= conv_std_logic_vector(j, 4);
        wait until falling_edge(clk);
        assert dir = sel and valido = '1' and dato = CASOS(n).esperado(j) and t = retenido
          report CASOS(n).nombre & " consulta incorrecta" severity failure;
      end loop;
      sel <= x"F";
      wait until falling_edge(clk);
      assert valido = '0' and pulso = '0' and fin = '1'
        report "Grupo fuera de rango" severity failure;
    end loop;
    for n in 1 to 3 loop
      rst <= '1';
      fallo <= conv_std_logic_vector(n, 2);
      wait until falling_edge(clk);
      rst <= '0'; inicio <= '1';
      wait until falling_edge(clk);
      inicio <= '0';
      wait until error_rom = '1';
      wait until falling_edge(clk);
      assert hab = '0' and fin = '0' and pulso = '0' and t = observado
        report "Cabecera invalida aceptada" severity failure;
    end loop;
    report "Algoritmo, RAM y T verificados";
    termina <= '1';
    wait;
  end process;

  process
  begin
    wait for 100 ms;
    assert termina = '1' report "Tiempo de espera agotado" severity failure;
    wait;
  end process;
end banco;
