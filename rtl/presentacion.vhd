-- =============================================================================
-- presentacion.vhd
-- Texto de la LCD 16x2. El controlador pide el carácter idx (0..15 línea 1,
-- 16..31 línea 2) y este bloque devuelve su código ASCII.
--
--   línea 1:  "C03 x0 -512 +511"   centro de la posición 3 de la RAM, coordenadas
--                                   x0 y x1 (página SW[6:4] = p: x(2p) y x(2p+1))
--   línea 2:  "T=0001862942    "   ciclos de procesamiento (cuenta en vivo y
--                                   queda fijo al terminar)
-- Una coordenada que no existe (r >= D) o un grupo que no existe (j >= k) se
-- muestran en blanco.
--
-- Las tres cifras (coordenada A, coordenada B y T) se convierten a decimal por
-- turnos con un solo bcd_secuencial. Periférico: no usa sumadores.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;     -- comparaciones sobre std_logic_vector

entity presentacion is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    sel_grupo : in  std_logic_vector(3 downto 0);
    pagina    : in  std_logic_vector(2 downto 0);
    k_menos1  : in  std_logic_vector(3 downto 0);
    d_menos1  : in  std_logic_vector(3 downto 0);
    t_ciclos  : in  std_logic_vector(31 downto 0);
    centro    : in  std_logic_vector(99 downto 0);   -- bus de la RAM de salida
    idx       : in  std_logic_vector(4 downto 0);
    codigo    : out std_logic_vector(7 downto 0)
  );
end entity presentacion;

architecture rtl of presentacion is

  signal ra, rb      : std_logic_vector(3 downto 0);   -- coordenadas de la página
  signal va, vb, v   : std_logic_vector(9 downto 0);
  signal or_v, mag   : std_logic_vector(9 downto 0);
  signal turno       : std_logic_vector(1 downto 0) := "00";   -- 00 A, 01 B, 10 T
  signal ocupado     : std_logic := '0';
  signal bcd_ini, bcd_listo : std_logic;
  signal bcd_in      : std_logic_vector(31 downto 0) := (others => '0');
  signal bcd_out     : std_logic_vector(39 downto 0);
  signal bcd_a, bcd_b: std_logic_vector(11 downto 0) := (others => '0');
  signal bcd_t       : std_logic_vector(39 downto 0) := (others => '0');
  signal neg_a, neg_b, neg_v : std_logic := '0';
  signal ok_a, ok_b  : std_logic;                       -- coordenada visible
  signal j_dec, j_uni: std_logic_vector(3 downto 0);   -- grupo en decimal
  signal sa, sb      : std_logic_vector(7 downto 0);   -- '+' o '-'
  signal campo_a, campo_b : std_logic_vector(31 downto 0);   -- 4 caracteres
  signal xr          : std_logic_vector(15 downto 0);   -- "xN"

begin

  -- ------------------------------------------------- coordenadas de la página
  ra <= pagina & '0';
  rb <= pagina & '1';
  with ra select va <=
    centro( 9 downto  0) when "0000",  centro(29 downto 20) when "0010",
    centro(49 downto 40) when "0100",  centro(69 downto 60) when "0110",
    centro(89 downto 80) when others;
  with ra select vb <=
    centro(19 downto 10) when "0000",  centro(39 downto 30) when "0010",
    centro(59 downto 50) when "0100",  centro(79 downto 70) when "0110",
    centro(99 downto 90) when others;
  ok_a <= '1' when ra <= d_menos1 and sel_grupo <= k_menos1 else '0';
  ok_b <= '1' when rb <= d_menos1 and sel_grupo <= k_menos1 else '0';

  -- |v| sin sumador: si v < 0, -v invierte cada bit que tenga un 1 a su derecha
  v      <= va when turno = "00" else vb;
  or_v(0) <= '0';
  or_v(1) <= v(0);
  or_v(2) <= v(1) or or_v(1);
  or_v(3) <= v(2) or or_v(2);
  or_v(4) <= v(3) or or_v(3);
  or_v(5) <= v(4) or or_v(4);
  or_v(6) <= v(5) or or_v(5);
  or_v(7) <= v(6) or or_v(6);
  or_v(8) <= v(7) or or_v(7);
  or_v(9) <= v(8) or or_v(8);
  mag    <= v xor (or_v and (v(9) & v(9) & v(9) & v(9) & v(9) & v(9) & v(9) & v(9) & v(9) & v(9)));
  neg_v  <= v(9);

  -- ------------------------------------------------- conversiones por turnos
  conv : entity work.bcd_secuencial
    port map (clk => clk, rst => rst, inicio => bcd_ini, bin => bcd_in,
              bcd => bcd_out, listo => bcd_listo);

  process (clk)
  begin
    if rising_edge(clk) then
      bcd_ini <= '0';
      if rst = '1' then
        turno <= "00"; ocupado <= '0';
      elsif ocupado = '0' then                            -- lanzar la conversión del turno
        if turno = "10" then
          bcd_in <= t_ciclos;
        else
          bcd_in <= "0000000000000000000000" & mag;
          if turno = "00" then neg_a <= neg_v; else neg_b <= neg_v; end if;
        end if;
        bcd_ini <= '1'; ocupado <= '1';
      elsif bcd_listo = '1' then                          -- guardar y pasar al siguiente
        case turno is
          when "00"   => bcd_a <= bcd_out(11 downto 0); turno <= "01";
          when "01"   => bcd_b <= bcd_out(11 downto 0); turno <= "10";
          when others => bcd_t <= bcd_out;              turno <= "00";
        end case;
        ocupado <= '0';
      end if;
    end if;
  end process;

  -- ------------------------------------------------- texto
  j_dec <= "0001" when sel_grupo >= "1010" else "0000";
  with sel_grupo select j_uni <=
    "0000" when "1010", "0001" when "1011", "0010" when "1100",
    "0011" when "1101", "0100" when "1110", "0101" when "1111",
    sel_grupo when others;
  sa <= x"2D" when neg_a = '1' else x"2B";               -- '-' o '+'
  sb <= x"2D" when neg_b = '1' else x"2B";
  campo_a <= sa & "0011" & bcd_a(11 downto 8) & "0011" & bcd_a(7 downto 4) & "0011" & bcd_a(3 downto 0)
             when ok_a = '1' else x"20202020";
  campo_b <= sb & "0011" & bcd_b(11 downto 8) & "0011" & bcd_b(7 downto 4) & "0011" & bcd_b(3 downto 0)
             when ok_b = '1' else x"20202020";
  xr      <= x"78" & "0011" & ra when ok_a = '1' else x"2020";      -- 'x' y la coordenada

  with idx select codigo <=
    x"43"                     when "00000",   -- 'C'
    "0011" & j_dec            when "00001",
    "0011" & j_uni            when "00010",
    xr(15 downto 8)           when "00100",
    xr(7 downto 0)            when "00101",
    campo_a(31 downto 24)     when "00111",
    campo_a(23 downto 16)     when "01000",
    campo_a(15 downto 8)      when "01001",
    campo_a(7 downto 0)       when "01010",
    campo_b(31 downto 24)     when "01100",
    campo_b(23 downto 16)     when "01101",
    campo_b(15 downto 8)      when "01110",
    campo_b(7 downto 0)       when "01111",
    x"54"                     when "10000",   -- 'T'
    x"3D"                     when "10001",   -- '='
    "0011" & bcd_t(39 downto 36) when "10010",
    "0011" & bcd_t(35 downto 32) when "10011",
    "0011" & bcd_t(31 downto 28) when "10100",
    "0011" & bcd_t(27 downto 24) when "10101",
    "0011" & bcd_t(23 downto 20) when "10110",
    "0011" & bcd_t(19 downto 16) when "10111",
    "0011" & bcd_t(15 downto 12) when "11000",
    "0011" & bcd_t(11 downto 8)  when "11001",
    "0011" & bcd_t(7 downto 4)   when "11010",
    "0011" & bcd_t(3 downto 0)   when "11011",
    x"20"                     when others;    -- ' '

end architecture rtl;
