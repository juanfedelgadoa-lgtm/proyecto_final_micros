-- =============================================================================
-- lcd_hd44780.vhd
-- Controlador de LCD de caracteres 16x2 (HD44780, bus de 8 bits, solo
-- escritura). Inicializa la pantalla y la refresca sin fin: pide el carácter
-- idx (0..31) a la presentación y lo escribe en la DDRAM.
--   Secuencia: espera de encendido (20 ms), 0x38 x3, 0x0C, 0x01, 0x06;
--   luego 0x80, 16 caracteres, 0xC0, 16 caracteres, y vuelve a 0x80.
-- Tiempos a partir de CLK_HZ: pulso E de 1 us, 50 us por orden, 2 ms para
-- borrar. Periférico de la LCD (fuera del procesador K-medoides).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_hd44780 is
  generic (
    CLK_HZ : natural := 50000000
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

  constant W_RET : natural := 22;
  function ciclos (n : natural) return std_logic_vector is
  begin
    if n < 1 then
      return std_logic_vector(to_unsigned(1, W_RET));
    end if;
    return std_logic_vector(to_unsigned(n, W_RET));
  end function;

  constant T_ENC    : std_logic_vector(W_RET-1 downto 0) := ciclos(CLK_HZ / 50);      -- 20 ms
  constant T_PULSO  : std_logic_vector(W_RET-1 downto 0) := ciclos(CLK_HZ / 1000000); -- 1 us
  constant T_ORDEN  : std_logic_vector(W_RET-1 downto 0) := ciclos(CLK_HZ / 20000);   -- 50 us
  constant T_BORRAR : std_logic_vector(W_RET-1 downto 0) := ciclos(CLK_HZ / 500);     -- 2 ms

  type t_fase is (F_ENCENDIDO, F_PREP, F_ALTO, F_BAJO);
  -- paso: 0..5 inicialización; 6 = 0x80; 7 = caracteres de la línea 1;
  --       8 = 0xC0; 9 = caracteres de la línea 2
  type t_paso is (P_INI0, P_INI1, P_INI2, P_INI3, P_INI4, P_INI5,
                  P_LIN1, P_CAR1, P_LIN2, P_CAR2);
  signal fase  : t_fase := F_ENCENDIDO;
  signal paso  : t_paso := P_INI0;
  signal ret   : std_logic_vector(W_RET-1 downto 0) := (others => '0');
  signal car   : std_logic_vector(4 downto 0) := (others => '0');
  signal dato  : std_logic_vector(7 downto 0);
  signal dato_r: std_logic_vector(7 downto 0) := (others => '0');
  signal rs    : std_logic;
  signal espera: std_logic_vector(W_RET-1 downto 0);

begin

  with paso select dato <=
    x"38"  when P_INI0 | P_INI1 | P_INI2,
    x"0C"  when P_INI3,
    x"01"  when P_INI4,
    x"06"  when P_INI5,
    x"80"  when P_LIN1,
    x"C0"  when P_LIN2,
    codigo when others;

  rs     <= '1' when paso = P_CAR1 or paso = P_CAR2 else '0';
  espera <= T_BORRAR when paso = P_INI4 else T_ORDEN;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fase <= F_ENCENDIDO;
        paso <= P_INI0;
        ret  <= (others => '0');
        car  <= (others => '0');
      else
        ret <= std_logic_vector(unsigned(ret) + 1);
        case fase is
          when F_ENCENDIDO =>
            if ret = T_ENC then
              ret <= (others => '0'); fase <= F_PREP;
            end if;
          when F_PREP =>                              -- datos estables antes de E
            dato_r <= dato;
            if ret = T_PULSO then
              ret <= (others => '0'); fase <= F_ALTO;
            end if;
          when F_ALTO =>                              -- E en alto
            if ret = T_PULSO then
              ret <= (others => '0'); fase <= F_BAJO;
            end if;
          when F_BAJO =>                              -- E en bajo: la LCD ejecuta
            if ret = espera then
              ret  <= (others => '0');
              fase <= F_PREP;
              case paso is
                when P_INI0 => paso <= P_INI1;
                when P_INI1 => paso <= P_INI2;
                when P_INI2 => paso <= P_INI3;
                when P_INI3 => paso <= P_INI4;
                when P_INI4 => paso <= P_INI5;
                when P_INI5 => paso <= P_LIN1;
                when P_LIN1 => paso <= P_CAR1; car <= "00000";
                when P_CAR1 =>
                  if car = "01111" then paso <= P_LIN2; end if;
                  car <= std_logic_vector(unsigned(car) + 1);
                when P_LIN2 => paso <= P_CAR2; car <= "10000";
                when P_CAR2 =>
                  if car = "11111" then paso <= P_LIN1; end if;
                  car <= std_logic_vector(unsigned(car) + 1);
              end case;
            end if;
        end case;
      end if;
    end if;
  end process;

  idx      <= car;
  lcd_data <= dato_r;
  lcd_rs   <= rs;
  lcd_en   <= '1' when fase = F_ALTO else '0';
  lcd_rw   <= '0';

end architecture rtl;
