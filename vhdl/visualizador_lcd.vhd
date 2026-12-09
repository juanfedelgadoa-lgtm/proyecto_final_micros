-- =============================================================================
-- visualizador_lcd.vhd   Bloque 2: muestra los resultados en la LCD 16x2 de la
-- Spartan-3A Starter Kit (controlador HD44780, bus de 8 bits, solo escritura).
--
--   Línea 1:  C03 x01 = -512     centro j (interruptores), coordenada r (1..D)
--   Línea 2:  T=001927803        ciclos de reloj del procesador
--
-- Carta ASM de 4 estados (docs/pseudoalgoritmo_asm.md, sección 5):
--   s_espera  21 ms después del encendido.
--   s_orden   órdenes de arranque n = 0..6: 38 38 38 38 06 0C 01 (8 bits y
--             2 líneas, avance a la derecha, pantalla encendida, borrar).
--   s_dir     dirección de la línea: 80h (línea 1) o C0h (línea 2). En sus
--             primeros 32 ciclos convierte a decimal el número de esa línea.
--   s_car     carácter de la posición n = {línea, columna}; la LCD avanza sola
--             a la columna siguiente. Al terminar la línea vuelve a s_dir.
-- El valor de la coordenada se lee de la RAM de salida en la posición {j, r}.
--
-- Tiempos con el contador cont (mismo reloj de 50 MHz, sin divisor):
--   cada estado de escritura pone RS y DB al entrar, sube E en los ciclos
--   16..31 (320 ns) y dura 2^11 ciclos (41 us); s_espera y s_orden duran
--   2^20 ciclos (21 ms), más que lo que pide la LCD al arrancar y al borrar.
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

architecture Behavioral of visualizador_lcd is

  type estados_asm is (s_espera, s_orden, s_dir, s_car);
  signal st : estados_asm;

  -- registros
  signal cont : std_logic_vector(20 downto 0);    -- tiempo dentro del estado
  signal n    : std_logic_vector(4 downto 0);     -- orden 0..6, luego {línea, columna}
  signal r    : std_logic_vector(3 downto 0);     -- coordenada mostrada (1..D)
  signal bin  : std_logic_vector(31 downto 0);    -- número que se convierte
  signal bcd  : std_logic_vector(35 downto 0);    -- 9 dígitos decimales
  signal neg  : std_logic;                        -- la coordenada es negativa
  signal e_i  : std_logic;                        -- pulso E

  -- combinacional
  signal pulso, fin, carga, linea2, n_cero, n_mas : std_logic;
  signal adj                : std_logic_vector(35 downto 0);
  signal pre, mag           : std_logic_vector(9 downto 0);
  signal col, v, u, dig     : std_logic_vector(3 downto 0);
  signal c1, c2, car, orden : std_logic_vector(7 downto 0);

  -- componentes (declarados en la arquitectura, como en test_FSM_canonica de clase)
  component ajuste_bcd
    port (d : in  std_logic_vector(3 downto 0);
          q : out std_logic_vector(3 downto 0));
  end component;

begin

  -- ------------------------------------------------------------- |coordenada|
  -- complemento a 2 sin sumador: se invierten los bits por encima del primer 1
  pre(0)          <= '0';
  pre(9 downto 1) <= pre(8 downto 0) or dato(8 downto 0);
  mag             <= dato xor (pre and (9 downto 0 => dato(9)));

  -- ------------------------------------------------------------- doble dabble
  -- un paso: si un dígito vale 5 o más se le suma 3 (tabla), luego se desplaza
  a0 : ajuste_bcd port map (bcd( 3 downto  0), adj( 3 downto  0));
  a1 : ajuste_bcd port map (bcd( 7 downto  4), adj( 7 downto  4));
  a2 : ajuste_bcd port map (bcd(11 downto  8), adj(11 downto  8));
  a3 : ajuste_bcd port map (bcd(15 downto 12), adj(15 downto 12));
  a4 : ajuste_bcd port map (bcd(19 downto 16), adj(19 downto 16));
  a5 : ajuste_bcd port map (bcd(23 downto 20), adj(23 downto 20));
  a6 : ajuste_bcd port map (bcd(27 downto 24), adj(27 downto 24));
  a7 : ajuste_bcd port map (bcd(31 downto 28), adj(31 downto 28));
  a8 : ajuste_bcd port map (bcd(35 downto 32), adj(35 downto 32));

  -- ------------------------------------------------------------- caracteres
  col <= n(3 downto 0);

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

  car <= c2 when n(4) = '1' else c1;

  -- órdenes de arranque
  with n(2 downto 0) select orden <=
    x"06" when "100",
    x"0C" when "101",
    x"01" when "110",
    x"38" when others;

  -- ------------------------------------------------------------- salidas (Moore)
  lcd_db <= orden            when st = s_orden else
            '1' & n(4) & "000000" when st = s_dir else   -- 80h o C0h
            car;
  lcd_rs <= '1' when st = s_car else '0';
  lcd_rw <= '0';
  lcd_e  <= e_i;
  dir    <= grupo & r;

  -- condiciones de tiempo
  pulso  <= '1' when cont(20 downto 5) = "0000000000000000" and cont(4) = '1' else '0';
  fin    <= cont(20) when st = s_espera or st = s_orden else    -- 2^20 ciclos = 21 ms
            cont(11);                                           -- 2^11 ciclos = 41 us
  -- empieza una línea: se carga el número que se va a convertir
  carga  <= '1' when fin = '1' and ((st = s_orden and n(2 downto 0) = "110") or
                                    (st = s_car and n(3 downto 0) = "1111")) else '0';
  linea2 <= '1' when st = s_car and n(4) = '0' else '0';        -- la que sigue es la 2
  -- índice n: contador con borrado (XST lo infiere como contador, no como sumador)
  n_cero <= '1' when st = s_espera or
                     (st = s_orden and fin = '1' and n(2 downto 0) = "110") else '0';
  n_mas  <= '1' when fin = '1' and (st = s_orden or st = s_car) else '0';

  -- ------------------------------------------------------------- carta ASM
  process (clk, rst)
  begin
    if rst = '1' then
      st   <= s_espera;
      cont <= (others => '0');
      n    <= "00000";
      r    <= "0001";
      e_i  <= '0';
    elsif clk'event and clk = '1' then

      if fin = '1' then                           -- fin del estado
        cont <= (others => '0');
      else
        cont <= cont + 1;
      end if;

      -- E en alto en los ciclos 16..31 de cada escritura
      if st /= s_espera and pulso = '1' then
        e_i <= '1';
      else
        e_i <= '0';
      end if;

      -- N <- 0 o N <- N + 1
      if n_cero = '1' then
        n <= "00000";
      elsif n_mas = '1' then
        n <= n + 1;
      end if;

      -- BTN_EAST: coordenada siguiente (1..D)
      if siguiente = '1' then
        if r >= num_d then
          r <= "0001";
        else
          r <= r + 1;
        end if;
      end if;

      -- convertidor: 32 desplazamientos en los primeros ciclos de s_dir
      if carga = '1' then
        bcd <= (others => '0');
        if linea2 = '1' then
          bin <= "00000" & t_ciclos;              -- línea 2: T
        else
          bin <= "0000000000000000000000" & mag;  -- línea 1: |coordenada|
          neg <= dato(9);
        end if;
      elsif st = s_dir and cont(11 downto 5) = "0000000" then
        bcd <= adj(34 downto 0) & bin(31);
        bin <= bin(30 downto 0) & '0';
      end if;

      case st is
        when s_espera =>                          -- espera de encendido
          if fin = '1' then
            st <= s_orden;
          end if;
        when s_orden =>                           -- orden de arranque n
          if fin = '1' and n(2 downto 0) = "110" then   -- última orden
            st <= s_dir;
          end if;
        when s_dir =>                             -- dirección de la línea
          if fin = '1' then
            st <= s_car;
          end if;
        when s_car =>                             -- carácter de la posición n
          if fin = '1' and n(3 downto 0) = "1111" then  -- fin de la línea
            st <= s_dir;
          end if;
      end case;
    end if;
  end process;

end Behavioral;
