-- =============================================================================
-- lcd_hd44780.vhd
-- Controlador de la LCD 16x2 (HD44780, bus de 8 bits, solo escritura).
-- Inicializa la pantalla y la refresca sin fin: pide el carácter idx (0..31)
-- a la presentación y lo escribe en la DDRAM.
--   paso 0-2: 0x38 (8 bits, 2 líneas)   paso 3: 0x0C (pantalla encendida)
--   paso 4  : 0x01 (borrar)              paso 5: 0x06 (avance a la derecha)
--   paso 6  : 0x80 (línea 1)             paso 7: 16 caracteres
--   paso 8  : 0xC0 (línea 2)             paso 9: 16 caracteres, vuelve al 6
-- Cada transferencia: fase 01 prepara el dato, 10 sube E, 11 espera a la LCD.
-- La fase 00 es la espera de encendido.
-- Los tiempos (genéricos) están en ciclos de reloj; los valores por omisión
-- son para 50 MHz: 20 ms, 1 us, 50 us y 2 ms.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;     -- contadores sobre std_logic_vector

entity lcd_hd44780 is
  generic (
    T_ENC    : std_logic_vector(23 downto 0) := x"0F4240";   -- 20 ms
    T_PULSO  : std_logic_vector(23 downto 0) := x"000032";   -- 1 us
    T_ORDEN  : std_logic_vector(23 downto 0) := x"0009C4";   -- 50 us
    T_BORRAR : std_logic_vector(23 downto 0) := x"0186A0"    -- 2 ms
  );
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    idx      : out std_logic_vector(4 downto 0);
    codigo   : in  std_logic_vector(7 downto 0);
    lcd_data : out std_logic_vector(7 downto 0);
    lcd_en   : out std_logic;
    lcd_rs   : out std_logic;
    lcd_rw   : out std_logic
  );
end entity lcd_hd44780;

architecture rtl of lcd_hd44780 is
  signal fase   : std_logic_vector(1 downto 0) := "00";
  signal paso   : std_logic_vector(3 downto 0) := "0000";
  signal ret    : std_logic_vector(23 downto 0) := (others => '0');
  signal car    : std_logic_vector(4 downto 0) := (others => '0');
  signal dato_r : std_logic_vector(7 downto 0) := (others => '0');
  signal dato   : std_logic_vector(7 downto 0);
  signal limite : std_logic_vector(23 downto 0);
  signal fin_ret : std_logic;
begin

  -- ------------------------------------------------- camino de datos
  with paso select dato <=
    x"38"  when "0000" | "0001" | "0010",
    x"0C"  when "0011",
    x"01"  when "0100",
    x"06"  when "0101",
    x"80"  when "0110",
    x"C0"  when "1000",
    codigo when others;                       -- pasos 7 y 9: caracteres

  limite <= T_ENC    when fase = "00" else
            T_PULSO  when fase = "01" or fase = "10" else
            T_BORRAR when paso = "0100" else
            T_ORDEN;
  fin_ret <= '1' when ret = limite else '0';

  -- ------------------------------------------------- FSM (fase y paso)
  process (clk)
  begin
    if rising_edge(clk) then
      if fase = "01" then
        dato_r <= dato;                       -- dato y RS estables antes de subir E
      end if;
      if rst = '1' then
        fase <= "00"; paso <= "0000"; ret <= (others => '0'); car <= "00000";
      elsif fin_ret = '0' then
        ret <= ret + 1;                       -- espera
      else
        ret <= (others => '0');
        case fase is
          when "00"   => fase <= "01";                      -- fin de la espera de encendido
          when "01"   => fase <= "10";                      -- subir E
          when "10"   => fase <= "11";                      -- bajar E: la LCD ejecuta
          when others =>                                    -- orden terminada: siguiente paso
            fase <= "01";
            case paso is
              when "0111" =>                                -- caracteres de la línea 1
                car <= car + 1;
                if car = "01111" then paso <= "1000"; end if;
              when "1001" =>                                -- caracteres de la línea 2
                car <= car + 1;
                if car = "11111" then paso <= "0110"; end if;
              when others =>
                paso <= paso + 1;                           -- 0..6 y 8 avanzan uno
            end case;
        end case;
      end if;
    end if;
  end process;

  idx      <= car;
  lcd_data <= dato_r;
  lcd_rs   <= '1' when paso = "0111" or paso = "1001" else '0';
  lcd_en   <= '1' when fase = "10" else '0';
  lcd_rw   <= '0';

end architecture rtl;
