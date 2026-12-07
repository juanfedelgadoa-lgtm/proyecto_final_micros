-- =============================================================================
-- tb_sistema.vhd   Prueba del sistema completo (top_kmedoides) con la ROM
-- generada (juego "separados": m = 64, D = 8, k = 4).
--   * Modelo de la LCD HD44780: toma órdenes y datos en el flanco de bajada de
--     E, reconstruye las dos líneas y revisa los tiempos (E >= 230 ns en alto,
--     RS y DB estables 40 ns antes de subir E, 15 ms antes de la primera orden)
--     y la secuencia de arranque 38 38 38 38 06 0C 01.
--   * Pulsa inicio, cuenta los ciclos con LED1 (hab_ram) en 1 y compara la
--     pantalla con el texto esperado; luego pulsa "siguiente" y cambia SW.
-- Tiempos reales (sin genéricos): se simulan unos 11 millones de ciclos.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sistema is
end tb_sistema;

architecture tb of tb_sistema is

  constant PER : time := 20 ns;
  signal clk     : std_logic := '0';
  signal fin_sim : boolean := false;

  signal BTN_SOUTH, BTN_NORTH, BTN_EAST : std_logic := '0';
  signal SW     : std_logic_vector(3 downto 0) := "0000";
  signal LED    : std_logic_vector(7 downto 0);
  signal LCD_E, LCD_RS, LCD_RW : std_logic;
  signal LCD_DB : std_logic_vector(7 downto 0);

  type t_ddram is array (0 to 127) of character;
  signal ddram      : t_ddram := (others => ' ');
  signal escrituras : natural := 0;
  signal errores_lcd : natural := 0;
  signal ciclos_hab : natural := 0;

begin

  clk <= not clk after PER / 2 when not fin_sim else '0';

  dut : entity work.top_kmedoides
    port map (CLK_50MHZ => clk, BTN_SOUTH => BTN_SOUTH, BTN_NORTH => BTN_NORTH,
              BTN_EAST => BTN_EAST, SW => SW, LED => LED, LCD_E => LCD_E,
              LCD_RS => LCD_RS, LCD_RW => LCD_RW, LCD_DB => LCD_DB);

  process (clk)
  begin
    if rising_edge(clk) then
      if LED(1) = '1' then
        ciclos_hab <= ciclos_hab + 1;
      end if;
    end if;
  end process;

  lcd_modelo : process (LCD_E)
    variable ac      : natural range 0 to 127 := 0;
    variable t_subida : time := 0 ns;
    variable n_orden : natural := 0;
    type t_ini is array (0 to 6) of std_logic_vector(7 downto 0);
    constant INI : t_ini := (x"38", x"38", x"38", x"38", x"06", x"0C", x"01");
  begin
    if rising_edge(LCD_E) then
      t_subida := now;
      if LCD_RS'last_event < 40 ns or LCD_DB'last_event < 40 ns then
        report "LCD: RS/DB cambiaron menos de 40 ns antes de subir E" severity error;
        errores_lcd <= errores_lcd + 1;
      end if;
      if escrituras = 0 and now < 15 ms then
        report "LCD: primera orden antes de 15 ms" severity error;
        errores_lcd <= errores_lcd + 1;
      end if;
    elsif falling_edge(LCD_E) then
      if now - t_subida < 230 ns then
        report "LCD: pulso E de menos de 230 ns" severity error;
        errores_lcd <= errores_lcd + 1;
      end if;
      if LCD_RW /= '0' then
        report "LCD: RW no está en 0" severity error;
        errores_lcd <= errores_lcd + 1;
      end if;
      escrituras <= escrituras + 1;
      if n_orden < 7 then
        if LCD_RS /= '0' or LCD_DB /= INI(n_orden) then
          report "LCD: orden de arranque " & integer'image(n_orden) & " incorrecta" severity error;
          errores_lcd <= errores_lcd + 1;
        end if;
        n_orden := n_orden + 1;
      end if;
      if LCD_RS = '0' then
        if LCD_DB(7) = '1' then
          ac := to_integer(unsigned(LCD_DB(6 downto 0)));
        elsif LCD_DB = x"01" then
          ddram <= (others => ' ');
          ac := 0;
        end if;
      else
        ddram(ac) <= character'val(to_integer(unsigned(LCD_DB)));
        ac := (ac + 1) mod 128;
      end if;
    end if;
  end process;

  estimulo : process
    variable errores : natural := 0;
    variable linea   : string(1 to 16);
    variable t_txt   : string(1 to 9);
    variable t_val   : natural;

    procedure ciclos (n : natural) is
    begin
      for c in 1 to n loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    procedure pulsar (signal b : out std_logic) is
    begin
      b <= '1';
      ciclos(1200000);      -- 24 ms: dos muestreos del antirrebote
      b <= '0';
      ciclos(1200000);
    end procedure;

    procedure refrescar is   -- dos pantallas completas
      variable e0 : natural;
    begin
      e0 := escrituras;
      while escrituras < e0 + 130 loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    procedure revisar (fila : natural; esperado : string) is
      variable leido : string(1 to 16);
    begin
      for c in 0 to 15 loop
        leido(c + 1) := ddram(fila * 64 + c);
      end loop;
      if leido /= esperado then
        report "LCD línea " & integer'image(fila + 1) & ": """ & leido & """, esperado """ &
               esperado & """" severity error;
        errores := errores + 1;
      else
        report "LCD línea " & integer'image(fila + 1) & ": """ & leido & """";
      end if;
    end procedure;

  begin
    BTN_SOUTH <= '1';
    ciclos(5);
    BTN_SOUTH <= '0';
    ciclos(5);

    pulsar(BTN_NORTH);                       -- inicio
    t_val := 0;
    while LED(0) /= '1' and t_val < 5000000 loop   -- final (máximo 0,1 s)
      wait until rising_edge(clk);
      t_val := t_val + 1;
    end loop;
    if LED(0) /= '1' then
      report "LCD: el procesador no terminó" severity failure;
    end if;
    t_val := ciclos_hab;
    report "Procesador terminó: T = " & integer'image(t_val) & " ciclos";
    for d in 9 downto 1 loop
      t_txt(d) := character'val(character'pos('0') + t_val mod 10);
      t_val := t_val / 10;
    end loop;

    while escrituras < 7 loop                -- fin del arranque de la LCD
      wait until rising_edge(clk);
    end loop;
    refrescar;
    revisar(0, "C00 x01 = -399  ");
    revisar(1, "T=" & t_txt & "     ");

    pulsar(BTN_EAST);                        -- coordenada siguiente
    refrescar;
    revisar(0, "C00 x02 = -398  ");

    SW <= "0011";                            -- centro 3
    refrescar;
    revisar(0, "C03 x02 =  352  ");
    if LED(7 downto 4) /= "0100" then
      report "LED7..4 no muestra k = 4" severity error;
      errores := errores + 1;
    end if;

    errores := errores + errores_lcd;
    if errores = 0 then
      report "LCD: sistema completo OK";
    else
      report "LCD: " & integer'image(errores) & " errores" severity error;
    end if;
    fin_sim <= true;
    wait;
  end process;

end tb;
