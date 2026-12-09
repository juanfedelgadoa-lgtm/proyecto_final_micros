library ieee;
use ieee.std_logic_1164.all;
use work.km_tipos.all;

entity tb_tarjeta is
end tb_tarjeta;

architecture banco of tb_tarjeta is
  signal clk : std_logic := '0';
  signal south : std_logic := '1';
  signal east, north, termina : std_logic := '0';
  signal sw : grupo_t := x"0";
  signal led, db : std_logic_vector(7 downto 0);
  signal e, rs, rw, cuadro : std_logic;
  signal linea1, linea2 : string(1 to 16);
begin
  clk <= not clk after 10 ns when termina = '0' else '0';

  dut: entity work.top_spartan3a
    port map (clk, south, east, north, sw, led, db, e, rs, rw);
  receptor: entity work.receptor_lcd
    generic map (MEDIR_TIEMPOS => true)
    port map (south, e, rs, db(7 downto 4), linea1, linea2, cuadro);

  process
  begin
    wait for 100 ns;
    south <= '0';
    wait on cuadro;
    wait for 1 ns;
    assert db(3 downto 0) = x"F" and rw = '0' severity failure;
    assert linea1 = "K-MEDOIDES      " and linea2 = "PULSE INICIO    "
      report "Mensaje de inicio " & linea1 & " " & linea2 severity failure;
    east <= '1';
    wait until led(0) = '1';
    wait until led(1) = '1';
    assert led(3 downto 0) = x"2" report "LED final esperado" severity failure;
    east <= '0';

    wait until cuadro'event and linea1 = "G=00   DIM=01   ";
    wait for 1 ns;
    assert linea2 = "X = +000        " report "Primer centro" severity failure;
    sw <= x"1";
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "G=01   DIM=01   " and linea2 = "X = +005        "
      report "Segundo centro " & linea1 & " " & linea2 severity failure;
    north <= '1';
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "T (ciclos)      " and linea2 = "      0000000228"
      report "T de la tarjeta " & linea1 & " " & linea2 severity failure;
    north <= '0'; sw <= x"F";
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "GRUPO INVALIDO  " report "Selector del grupo" severity failure;
    report "Tarjeta simulada a 50 MHz. T=228 ciclos, centros (0,0) y (5,0)";
    termina <= '1';
    wait;
  end process;

  process
  begin
    wait for 100 ms;
    assert termina = '1' report "Tarjeta sin respuesta" severity failure;
    wait;
  end process;
end banco;
