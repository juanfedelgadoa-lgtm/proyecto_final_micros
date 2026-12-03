-- =============================================================================
-- tb_sistema.vhd
-- Prueba del sistema de la tarjeta (top_de2_115) con la ROM generada
-- (juego "separados": m = 64, D = 8, k = 4; centros X[4], X[5], X[6], X[7]).
--   * Un modelo de la LCD HD44780 reconstruye la pantalla a partir de las
--     escrituras (flanco de bajada de E) y se compara con el texto esperado.
--   * Una segunda instancia de presentacion, con un centro armado a mano,
--     comprueba el formato de números pequeños, negativos y extremos.
-- Los tiempos de la LCD se reducen para acortar la simulación.
-- T se lee de los displays HEX7..HEX0 (el banco de pruebas es VHDL-93).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.kmed_pkg.all;

entity tb_sistema is
end entity tb_sistema;

architecture tb of tb_sistema is

  constant PER : time := 20 ns;
  signal clk     : std_logic := '0';
  signal fin_sim : boolean := false;

  signal KEY  : std_logic_vector(3 downto 0) := "1110";   -- KEY[0] = reset presionado
  signal SW   : std_logic_vector(17 downto 0) := (others => '0');
  signal LEDG : std_logic_vector(8 downto 0);
  signal LEDR : std_logic_vector(17 downto 0);
  signal HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7 : std_logic_vector(6 downto 0);
  signal LCD_DATA : std_logic_vector(7 downto 0);
  signal LCD_EN, LCD_RS, LCD_RW, LCD_ON, LCD_BLON : std_logic;

  -- modelo de la LCD
  type t_ddram is array (0 to 127) of character;
  signal ddram : t_ddram := (others => ' ');
  signal escrituras : natural := 0;

  -- presentación con datos armados
  signal p_idx    : std_logic_vector(4 downto 0) := (others => '0');
  signal p_codigo : std_logic_vector(7 downto 0);
  signal p_centro : t_centro;
  signal p_pagina : std_logic_vector(2 downto 0) := "000";

  function c2 (v : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_signed(v, 10));
  end function;

  -- 7 segmentos (activo en bajo) -> dígito hexadecimal
  function hex_de (seg : std_logic_vector(6 downto 0)) return natural is
  begin
    case seg is
      when "1000000" => return 0;  when "1111001" => return 1;
      when "0100100" => return 2;  when "0110000" => return 3;
      when "0011001" => return 4;  when "0010010" => return 5;
      when "0000010" => return 6;  when "1111000" => return 7;
      when "0000000" => return 8;  when "0010000" => return 9;
      when "0001000" => return 10; when "0000011" => return 11;
      when "1000110" => return 12; when "0100001" => return 13;
      when "0000110" => return 14; when others    => return 15;
    end case;
  end function;

begin

  clk <= not clk after PER / 2 when not fin_sim else '0';

  dut : entity work.top_de2_115
    generic map (LCD_T_ENC => x"004E20", LCD_T_PULSO => x"000001",   -- esperas de la LCD
                 LCD_T_ORDEN => x"000032", LCD_T_BORRAR => x"0007D0")  -- 50 veces más cortas
    port map (CLOCK_50 => clk, KEY => KEY, SW => SW, LEDG => LEDG, LEDR => LEDR,
              HEX0 => HEX0, HEX1 => HEX1, HEX2 => HEX2, HEX3 => HEX3,
              HEX4 => HEX4, HEX5 => HEX5, HEX6 => HEX6, HEX7 => HEX7,
              LCD_DATA => LCD_DATA, LCD_EN => LCD_EN, LCD_RS => LCD_RS, LCD_RW => LCD_RW,
              LCD_ON => LCD_ON, LCD_BLON => LCD_BLON);

  -- HD44780: la orden o el dato se toman en el flanco de bajada de E
  lcd_modelo : process (LCD_EN)
    variable ac : natural range 0 to 127 := 0;
  begin
    if falling_edge(LCD_EN) then
      escrituras <= escrituras + 1;
      if LCD_RS = '0' then
        if LCD_DATA(7) = '1' then
          ac := to_integer(unsigned(LCD_DATA(6 downto 0)));
        elsif LCD_DATA = x"01" then
          ddram <= (others => ' ');
          ac := 0;
        end if;
      else
        ddram(ac) <= character'val(to_integer(unsigned(LCD_DATA)));
        ac := (ac + 1) mod 128;
      end if;
    end if;
  end process;

  -- presentación con un centro de prueba: 5, -7, 0, -512, 42, 511, -99, 100
  p_centro <= "00000000000000000000" & c2(100) & c2(-99) & c2(511) & c2(42) &
              c2(-512) & c2(0) & c2(-7) & c2(5);
  pres_prueba : entity work.presentacion
    port map (clk => clk, rst => '0', final => '1', procesando => '0', modo_t => '0',
              sel_grupo => "0010", pagina => p_pagina, k_menos1 => "0100",
              d_menos1 => "0111", t_ciclos => (others => '0'), centro => p_centro,
              idx => p_idx, codigo => p_codigo);

  estimulo : process
    variable errores : natural := 0;

    procedure ciclos (n : natural) is
    begin
      for c in 1 to n loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    -- espera dos refrescos completos de la pantalla
    procedure refrescar is
      variable e0 : natural;
    begin
      e0 := escrituras;
      while escrituras < e0 + 70 loop
        ciclos(100);
      end loop;
    end procedure;

    function linea (d : t_ddram; base : natural) return string is
      variable s : string(1 to 16);
    begin
      for i in 0 to 15 loop
        s(i + 1) := d(base + i);
      end loop;
      return s;
    end function;

    procedure comprobar (l1, l2 : string) is
    begin
      if linea(ddram, 0) /= l1 or linea(ddram, 64) /= l2 then
        report "LCD: se esperaba [" & l1 & "][" & l2 & "] y se ve [" &
               linea(ddram, 0) & "][" & linea(ddram, 64) & "]" severity error;
        errores := errores + 1;
      else
        report "LCD ok: [" & l1 & "][" & l2 & "]";
      end if;
    end procedure;

    procedure comprobar_prueba (pag : std_logic_vector(2 downto 0); l1, l2 : string) is
      variable s1, s2 : string(1 to 16);
    begin
      p_pagina <= pag;
      ciclos(400);                                   -- deja terminar las conversiones
      for i in 0 to 31 loop
        p_idx <= std_logic_vector(to_unsigned(i, 5));
        ciclos(1);
        if i < 16 then
          s1(i + 1) := character'val(to_integer(unsigned(p_codigo)));
        else
          s2(i - 15) := character'val(to_integer(unsigned(p_codigo)));
        end if;
      end loop;
      if s1 /= l1 or s2 /= l2 then
        report "Formato: se esperaba [" & l1 & "][" & l2 & "] y se obtuvo [" & s1 & "][" & s2 & "]"
          severity error;
        errores := errores + 1;
      else
        report "LCD formato ok: [" & s1 & "][" & s2 & "]";
      end if;
    end procedure;

    variable t_txt : string(1 to 16);
    variable t_val : natural;
    variable resto : natural;

  begin
    -- formato de números con la instancia de prueba (requiere 4 conversiones)
    comprobar_prueba("000", "C02  x0 =   +5  ", "C02  x1 =   -7  ");
    comprobar_prueba("001", "C02  x2 =   +0  ", "C02  x3 = -512  ");
    comprobar_prueba("010", "C02  x4 =  +42  ", "C02  x5 = +511  ");
    comprobar_prueba("011", "C02  x6 =  -99  ", "C02  x7 = +100  ");
    comprobar_prueba("100", "C02             ", "C02             ");

    -- sistema completo
    KEY <= "1110";
    ciclos(10);
    KEY <= "1111";                                    -- suelta el reset
    refrescar;
    comprobar("K-medoides FPGA ", "KEY1 = Inicio   ");

    KEY <= "1101";                                    -- pulsa KEY[1]
    ciclos(10);
    KEY <= "1111";
    while LEDG(0) /= '1' loop
      ciclos(100);
    end loop;
    t_val := hex_de(HEX0) + 16 * (hex_de(HEX1) + 16 * (hex_de(HEX2) + 16 * (hex_de(HEX3) +
             16 * (hex_de(HEX4) + 16 * (hex_de(HEX5) + 16 * (hex_de(HEX6) + 16 * hex_de(HEX7)))))));
    report "Final activo con T = " & integer'image(t_val);

    SW <= (others => '0');                            -- grupo 0, página 0
    refrescar;
    comprobar("C00  x0 = -399  ", "C00  x1 = -398  ");

    SW <= "00" & x"0013";                             -- grupo 3, página 1
    refrescar;
    comprobar("C03  x2 = +353  ", "C03  x3 = +354  ");

    SW <= "00" & x"0032";                             -- grupo 2, página 3
    refrescar;
    comprobar("C02  x6 = +100  ", "C02  x7 = +101  ");

    SW <= "00" & x"0041";                             -- grupo 1, página 4 (no hay x8, x9)
    refrescar;
    comprobar("C01             ", "C01             ");

    SW <= "00" & x"0009";                             -- grupo inexistente
    refrescar;
    comprobar("Grupo 09 no     ", "existe, k = 04  ");

    SW <= "10" & x"0000";                             -- tiempo
    refrescar;
    t_txt := (others => ' ');
    resto := t_val;
    for i in 16 downto 7 loop
      t_txt(i) := character'val(48 + resto mod 10);
      resto := resto / 10;
      exit when resto = 0;
    end loop;
    comprobar("T (ciclos):     ", t_txt);

    if errores = 0 then
      report "LCD: todas las pantallas coinciden";
    else
      report "LCD: " & integer'image(errores) & " pantallas con diferencias" severity error;
    end if;
    fin_sim <= true;
    wait;
  end process;

end architecture tb;
