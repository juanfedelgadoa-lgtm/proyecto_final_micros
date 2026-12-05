-- =============================================================================
-- visualizador_lcd.vhd   Bloque 2: muestra los resultados en la LCD 16x2 de la
-- Spartan-3A Starter Kit (controlador HD44780, bus de 8 bits, solo escritura).
--
--   Línea 1:  C03 x01 = -512     centro j (interruptores), coordenada r (1..D)
--   Línea 2:  T=001927803        ciclos de reloj del procesador
--
-- El valor de la coordenada se lee de la RAM de salida en la posición {j, r}.
-- Pasos (registro n):
--   arranque (corre = '0'): n = 0 espera 21 ms; n = 1..7 escribe 38 38 38 38
--                           06 0C 01 (8 bits y 2 líneas, avance, encendido, borrar)
--   refresco (corre = '1'): n = {línea, columna(4), sub}; sub = 0 escribe la
--                           dirección DDRAM (80h + 40h*línea + columna) y
--                           sub = 1 escribe el carácter. 64 pasos por pantalla.
-- Tiempos con el contador cont (bits, sin constantes): E en alto en los ciclos
-- 16..31 de cada paso (320 ns); paso de arranque = 2^20 ciclos (21 ms);
-- paso de refresco = 2^11 ciclos (41 us).
-- Conversión a decimal: un solo convertidor "doble dabble" (32 desplazamientos)
-- convierte |coordenada| al empezar la línea 1 y T al empezar la línea 2, en
-- los primeros 32 ciclos del paso (mucho antes de escribir esos dígitos).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity visualizador_lcd is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    siguiente : in  std_logic;                      -- pulso: siguiente coordenada
    grupo     : in  std_logic_vector(3 downto 0);   -- centro elegido (SW3..SW0)
    num_d     : in  std_logic_vector(3 downto 0);   -- D
    t_ciclos  : in  std_logic_vector(26 downto 0);
    dato      : in  std_logic_vector(9 downto 0);   -- bus de datos de la RAM
    dir       : out std_logic_vector(7 downto 0);   -- dirección de la RAM
    lcd_e     : out std_logic;
    lcd_rs    : out std_logic;
    lcd_rw    : out std_logic;
    lcd_db    : out std_logic_vector(7 downto 0)
  );
end visualizador_lcd;

architecture asm of visualizador_lcd is
  signal cont  : std_logic_vector(20 downto 0);   -- tiempo dentro del paso
  signal n     : std_logic_vector(5 downto 0);    -- paso
  signal corre : std_logic;                       -- terminó el arranque
  signal r     : std_logic_vector(3 downto 0);    -- coordenada mostrada (1..D)
  signal bin   : std_logic_vector(31 downto 0);   -- número que se convierte
  signal bcd   : std_logic_vector(35 downto 0);   -- 9 dígitos decimales
  signal neg   : std_logic;                       -- la coordenada es negativa

  signal fin_paso, e_i : std_logic;
  signal adj           : std_logic_vector(35 downto 0);
  signal pre, mag      : std_logic_vector(9 downto 0);
  signal col, v, u, dig : std_logic_vector(3 downto 0);
  signal c1, c2, car, orden : std_logic_vector(7 downto 0);
begin

  -- ------------------------------------------------------------- |coordenada|
  -- complemento a 2 sin sumador: se invierten los bits por encima del primer 1
  pre(0)          <= '0';
  pre(9 downto 1) <= pre(8 downto 0) or dato(8 downto 0);
  mag             <= dato xor (pre and (9 downto 0 => dato(9)));

  -- ------------------------------------------------------------- doble dabble
  a0 : entity work.ajuste_bcd port map (bcd( 3 downto  0), adj( 3 downto  0));
  a1 : entity work.ajuste_bcd port map (bcd( 7 downto  4), adj( 7 downto  4));
  a2 : entity work.ajuste_bcd port map (bcd(11 downto  8), adj(11 downto  8));
  a3 : entity work.ajuste_bcd port map (bcd(15 downto 12), adj(15 downto 12));
  a4 : entity work.ajuste_bcd port map (bcd(19 downto 16), adj(19 downto 16));
  a5 : entity work.ajuste_bcd port map (bcd(23 downto 20), adj(23 downto 20));
  a6 : entity work.ajuste_bcd port map (bcd(27 downto 24), adj(27 downto 24));
  a7 : entity work.ajuste_bcd port map (bcd(31 downto 28), adj(31 downto 28));
  a8 : entity work.ajuste_bcd port map (bcd(35 downto 32), adj(35 downto 32));

  -- ------------------------------------------------------------- caracteres
  col <= n(4 downto 1);

  -- dos dígitos de j (columnas 1, 2) o de r (columnas 5, 6)
  v <= grupo when col(2) = '0' else r;
  with v select u <=
    "0000" when "1010",
    "0001" when "1011",
    "0010" when "1100",
    "0011" when "1101",
    "0100" when "1110",
    "0101" when "1111",
    v      when others;

  -- dígito de T en la línea 2 (columnas 2..10)
  with col select dig <=
    bcd(35 downto 32) when "0010",
    bcd(31 downto 28) when "0011",
    bcd(27 downto 24) when "0100",
    bcd(23 downto 20) when "0101",
    bcd(19 downto 16) when "0110",
    bcd(15 downto 12) when "0111",
    bcd(11 downto  8) when "1000",
    bcd( 7 downto  4) when "1001",
    bcd( 3 downto  0) when others;

  with col select c1 <=                       -- C03 x01 = -512
    x"43"                  when "0000",
    "0011000" & (v(3) and (v(2) or v(1))) when "0001" | "0101",
    "0011" & u             when "0010" | "0110",
    x"78"                  when "0100",
    x"3D"                  when "1000",
    "0010" & neg & neg & '0' & neg when "1010",   -- '-' (2D) o ' ' (20)
    "0011" & bcd(11 downto 8) when "1011",
    "0011" & bcd( 7 downto 4) when "1100",
    "0011" & bcd( 3 downto 0) when "1101",
    x"20"                  when others;

  with col select c2 <=                       -- T=001927803
    x"54"       when "0000",
    x"3D"       when "0001",
    x"20"       when "1011" | "1100" | "1101" | "1110" | "1111",
    "0011" & dig when others;

  car <= c2 when n(5) = '1' else c1;

  -- órdenes de arranque y de dirección
  with n(2 downto 0) select orden <=
    x"06" when "101",
    x"0C" when "110",
    x"01" when "111",
    x"38" when others;

  lcd_db <= car when corre = '1' and n(0) = '1' else
            '1' & n(5) & "00" & n(4 downto 1) when corre = '1' else
            orden;
  lcd_rs <= corre and n(0);
  lcd_rw <= '0';
  lcd_e  <= e_i;
  dir    <= grupo & r;

  fin_paso <= cont(11) when corre = '1' else cont(20);

  -- ------------------------------------------------------------- carta ASM
  process (clk, rst)
  begin
    if rst = '1' then
      cont  <= (others => '0');
      n     <= "000000";
      corre <= '0';
      r     <= "0001";
      e_i   <= '0';
    elsif clk'event and clk = '1' then

      -- E en alto en los ciclos 16..31 del paso (no en la espera inicial)
      if cont(20 downto 5) = "0000000000000000" and cont(4) = '1' and
         (corre = '1' or n(2 downto 0) /= "000") then
        e_i <= '1';
      else
        e_i <= '0';
      end if;

      -- coordenada siguiente (1..D)
      if siguiente = '1' then
        if r >= num_d then
          r <= "0001";
        else
          r <= r + 1;
        end if;
      end if;

      -- convertidor: 32 desplazamientos al empezar cada línea
      if corre = '1' and n(4 downto 0) = "00000" and cont(11 downto 5) = "0000000" then
        bcd <= adj(34 downto 0) & bin(31);
        bin <= bin(30 downto 0) & '0';
      end if;

      if fin_paso = '1' then
        cont <= (others => '0');
        if corre = '0' and n(2 downto 0) = "111" then
          corre <= '1';
          n     <= "000000";
        else
          n <= n + 1;
        end if;
        if n(4 downto 0) = "11111" or corre = '0' then   -- empieza una línea: cargar
          bcd <= (others => '0');
          if n(5) = '1' or corre = '0' then
            bin <= "0000000000000000000000" & mag;        -- línea 1: |coordenada|
            neg <= dato(9);
          else
            bin <= "00000" & t_ciclos;                    -- línea 2: T
          end if;
        end if;
      else
        cont <= cont + 1;
      end if;
    end if;
  end process;

end asm;
