-- =============================================================================
-- lcd_hd44780.vhd
-- Controlador de LCD de caracteres 16x2 (HD44780, bus de 8 bits, solo
-- escritura). Inicializa la pantalla y la refresca sin fin: pide el carácter
-- idx (0..31) a la presentación y lo escribe en la DDRAM.
--   Secuencia: espera de encendido, 0x38 x3, 0x0C, 0x01, 0x06; luego 0x80,
--   16 caracteres, 0xC0, 16 caracteres, y vuelve a 0x80.
--
-- Organización:  FSM (fase, paso)  +  camino de datos (espera, car, dato).
-- Los tiempos se dan en ciclos de reloj como genéricos std_logic_vector; los
-- valores por omisión corresponden a 50 MHz (20 ms, 1 us, 50 us, 2 ms).
-- Periférico de la LCD (fuera del procesador K-medoides).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_hd44780 is
  generic (
    T_ENC    : std_logic_vector(23 downto 0) := x"0F4240";   -- 20 ms: espera de encendido
    T_PULSO  : std_logic_vector(23 downto 0) := x"000032";   -- 1 us: preparación y pulso E
    T_ORDEN  : std_logic_vector(23 downto 0) := x"0009C4";   -- 50 us: ejecución de una orden
    T_BORRAR : std_logic_vector(23 downto 0) := x"0186A0"    -- 2 ms: borrado de pantalla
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

  -- fases de cada transferencia
  constant F_ENC  : std_logic_vector(1 downto 0) := "00";
  constant F_PREP : std_logic_vector(1 downto 0) := "01";
  constant F_ALTO : std_logic_vector(1 downto 0) := "10";
  constant F_BAJO : std_logic_vector(1 downto 0) := "11";
  -- pasos de la secuencia
  constant P_INI0 : std_logic_vector(3 downto 0) := "0000";
  constant P_INI1 : std_logic_vector(3 downto 0) := "0001";
  constant P_INI2 : std_logic_vector(3 downto 0) := "0010";
  constant P_INI3 : std_logic_vector(3 downto 0) := "0011";
  constant P_INI4 : std_logic_vector(3 downto 0) := "0100";
  constant P_INI5 : std_logic_vector(3 downto 0) := "0101";
  constant P_LIN1 : std_logic_vector(3 downto 0) := "0110";
  constant P_CAR1 : std_logic_vector(3 downto 0) := "0111";
  constant P_LIN2 : std_logic_vector(3 downto 0) := "1000";
  constant P_CAR2 : std_logic_vector(3 downto 0) := "1001";

  -- FSM
  signal fase, sig_fase : std_logic_vector(1 downto 0) := F_ENC;
  signal paso, sig_paso : std_logic_vector(3 downto 0) := P_INI0;
  -- control hacia el camino de datos
  signal ret_clr, car_clr, car_16, car_inc, dato_ld : std_logic;
  -- camino de datos
  signal ret    : std_logic_vector(23 downto 0) := (others => '0');
  signal car    : std_logic_vector(4 downto 0) := (others => '0');
  signal dato_r : std_logic_vector(7 downto 0) := (others => '0');
  signal dato   : std_logic_vector(7 downto 0);
  signal limite : std_logic_vector(23 downto 0);
  signal fin_ret, car_15, car_31 : std_logic;

begin

  -- ------------------------------------------------------- camino de datos
  with paso select dato <=
    x"38"  when P_INI0 | P_INI1 | P_INI2,
    x"0C"  when P_INI3,
    x"01"  when P_INI4,
    x"06"  when P_INI5,
    x"80"  when P_LIN1,
    x"C0"  when P_LIN2,
    codigo when others;

  limite <= T_ENC    when fase = F_ENC else
            T_PULSO  when fase = F_PREP or fase = F_ALTO else
            T_BORRAR when paso = P_INI4 else
            T_ORDEN;

  fin_ret <= '1' when ret = limite else '0';
  car_15  <= '1' when car = "01111" else '0';
  car_31  <= '1' when car = "11111" else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' or ret_clr = '1' then
        ret <= (others => '0');
      else
        ret <= std_logic_vector(unsigned(ret) + "1");
      end if;
      if rst = '1' or car_clr = '1' then
        car <= "00000";
      elsif car_16 = '1' then
        car <= "10000";
      elsif car_inc = '1' then
        car <= std_logic_vector(unsigned(car) + "1");
      end if;
      if dato_ld = '1' then
        dato_r <= dato;
      end if;
    end if;
  end process;

  -- ------------------------------------------------------- FSM: registro
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fase <= F_ENC;
        paso <= P_INI0;
      else
        fase <= sig_fase;
        paso <= sig_paso;
      end if;
    end if;
  end process;

  -- ------------------------------------------------------- FSM: siguiente estado
  process (fase, paso, fin_ret, car_15, car_31)
  begin
    sig_fase <= fase;
    sig_paso <= paso;
    ret_clr  <= '0';
    car_clr  <= '0';
    car_16   <= '0';
    car_inc  <= '0';
    dato_ld  <= '0';

    case fase is
      when F_ENC =>                                  -- espera de encendido
        if fin_ret = '1' then
          ret_clr <= '1'; sig_fase <= F_PREP;
        end if;

      when F_PREP =>                                 -- dato y RS estables antes de E
        dato_ld <= '1';
        if fin_ret = '1' then
          ret_clr <= '1'; sig_fase <= F_ALTO;
        end if;

      when F_ALTO =>                                 -- E en alto
        if fin_ret = '1' then
          ret_clr <= '1'; sig_fase <= F_BAJO;
        end if;

      when others =>                                 -- F_BAJO: la LCD ejecuta
        if fin_ret = '1' then
          ret_clr  <= '1';
          sig_fase <= F_PREP;
          case paso is
            when P_INI0 => sig_paso <= P_INI1;
            when P_INI1 => sig_paso <= P_INI2;
            when P_INI2 => sig_paso <= P_INI3;
            when P_INI3 => sig_paso <= P_INI4;
            when P_INI4 => sig_paso <= P_INI5;
            when P_INI5 => sig_paso <= P_LIN1;
            when P_LIN1 => sig_paso <= P_CAR1; car_clr <= '1';
            when P_CAR1 =>
              car_inc <= '1';
              if car_15 = '1' then sig_paso <= P_LIN2; end if;
            when P_LIN2 => sig_paso <= P_CAR2; car_16 <= '1';
            when P_CAR2 =>
              car_inc <= '1';
              if car_31 = '1' then sig_paso <= P_LIN1; end if;
            when others => sig_paso <= P_INI0;
          end case;
        end if;
    end case;
  end process;

  idx      <= car;
  lcd_data <= dato_r;
  lcd_rs   <= '1' when paso = P_CAR1 or paso = P_CAR2 else '0';
  lcd_en   <= '1' when fase = F_ALTO else '0';
  lcd_rw   <= '0';

end architecture rtl;
