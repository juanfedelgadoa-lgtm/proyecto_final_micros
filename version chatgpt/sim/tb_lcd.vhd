library ieee;
use ieee.std_logic_1164.all;
use work.km_tipos.all;

entity tb_lcd is
end tb_lcd;

architecture banco of tb_lcd is
  signal clk : std_logic := '0';
  signal rst, valida : std_logic := '1';
  signal tiempo, limite, fallo, termina : std_logic := '0';
  signal sel : grupo_t := x"E";
  signal e, rs, cuadro : std_logic;
  signal db : std_logic_vector(3 downto 0);
  signal linea1, linea2 : string(1 to 16);
  type lineas_t is array(1 to 10) of string(1 to 16);
  constant TITULOS : lineas_t := (
    "G=14   DIM=01   ", "G=14   DIM=02   ", "G=14   DIM=03   ", "G=14   DIM=04   ",
    "G=14   DIM=05   ", "G=14   DIM=06   ", "G=14   DIM=07   ", "G=14   DIM=08   ",
    "G=14   DIM=09   ", "G=14   DIM=10   "
  );
  constant VALORES : lineas_t := (
    "X = -512        ", "X = +511        ", "X = +000        ", "X = -001        ",
    "X = +042        ", "X = +005        ", "X = -100        ", "X = +100        ",
    "X = -099        ", "X = +097        "
  );
  constant RAPIDO : espera_t := (others => '0');
begin
  clk <= not clk after 10 ns when termina = '0' else '0';

  dut: entity work.visualizador_lcd
    generic map (RAPIDO, RAPIDO, RAPIDO, RAPIDO, RAPIDO, RAPIDO, "00" & x"0001FF")
    port map (clk, rst, '0', '1', fallo, limite, valida, tiempo, sel, x"9",
              x"1879D1939C0142AFFC007FE00", x"FFFFFFFF", db, e, rs);
  receptor: entity work.receptor_lcd port map (rst, e, rs, db, linea1, linea2, cuadro);

  process
  begin
    wait for 50 ns;
    rst <= '0';
    for i in TITULOS'range loop
      wait on cuadro;
      wait for 1 ns;
      assert linea1 = TITULOS(i) and linea2 = VALORES(i)
        report "Dimension " & integer'image(i) & " " & linea1 & " " & linea2 severity failure;
    end loop;
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = TITULOS(1) and linea2 = VALORES(1)
      report "No volvio a la primera dimension" severity failure;

    valida <= '0'; sel <= x"F";
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "GRUPO INVALIDO  " severity failure;

    tiempo <= '1'; limite <= '1';
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "T (ciclos)     *" and linea2 = "      4294967295"
      report "Representacion decimal de T" severity failure;

    fallo <= '1'; limite <= '0';
    wait on cuadro;
    wait for 1 ns;
    assert linea1 = "ERROR DE ROM    " severity failure;
    report "LCD verificada con diez dimensiones, signos y T de 32 bits";
    termina <= '1';
    wait;
  end process;

  process
  begin
    wait for 1 ms;
    assert termina = '1' report "LCD sin respuesta" severity failure;
    wait;
  end process;
end banco;
