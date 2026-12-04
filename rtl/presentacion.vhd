-- =============================================================================
-- presentacion.vhd
-- Contenido de la LCD 16x2. El controlador de la pantalla pide el carácter
-- idx (0..31: 0..15 línea 1, 16..31 línea 2) y este bloque devuelve su
-- código ASCII. Los textos fijos son tablas (ROM de 32 x 8 bits).
--
-- Pantallas:
--   reposo      "K-medoides FPGA " / "KEY1 = Inicio   "
--   procesando  "Procesando...   " / "                "
--   centro      "C03  x0 = -512  " / "C03  x1 = +511  "
--               (sel_grupo = posición de la RAM; pagina p: coordenadas 2p, 2p+1)
--   fuera       "Grupo 12 no     " / "existe, k = 04  "
--   tiempo      "T (ciclos):     " / "         1854202"
--
-- Organización: FSM que ordena tres conversiones a decimal (coordenada A,
-- coordenada B y T) + registros de resultados + lógica combinacional de texto.
-- Periférico de la LCD (fuera del procesador K-medoides).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.kmed_pkg.all;

entity presentacion is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    final     : in  std_logic;
    procesando: in  std_logic;
    modo_t    : in  std_logic;
    sel_grupo : in  t_grp;
    pagina    : in  std_logic_vector(2 downto 0);
    k_menos1  : in  t_grp;
    d_menos1  : in  t_dim;
    t_ciclos  : in  t_tiempo;
    centro    : in  t_centro;                        -- bus de la RAM de salida
    idx       : in  std_logic_vector(4 downto 0);
    codigo    : out std_logic_vector(7 downto 0)
  );
end entity presentacion;

architecture rtl of presentacion is

  type t_texto is array (0 to 31) of std_logic_vector(7 downto 0);
  -- reposo: "K-medoides FPGA " / "KEY1 = Inicio   "
  constant TXT_REPOSO : t_texto := (
    x"4B", x"2D", x"6D", x"65", x"64", x"6F", x"69", x"64",
    x"65", x"73", x"20", x"46", x"50", x"47", x"41", x"20",
    x"4B", x"45", x"59", x"31", x"20", x"3D", x"20", x"49",
    x"6E", x"69", x"63", x"69", x"6F", x"20", x"20", x"20");
  -- procesando: "Procesando...   " / "                "
  constant TXT_PROC : t_texto := (
    x"50", x"72", x"6F", x"63", x"65", x"73", x"61", x"6E",
    x"64", x"6F", x"2E", x"2E", x"2E", x"20", x"20", x"20",
    x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20",
    x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20");
  -- tiempo: "T (ciclos):     " / "                "
  constant TXT_TIEMPO : t_texto := (
    x"54", x"20", x"28", x"63", x"69", x"63", x"6C", x"6F",
    x"73", x"29", x"3A", x"20", x"20", x"20", x"20", x"20",
    x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20",
    x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20");
  -- grupo inexistente: "Grupo    no     " / "existe, k =     "
  constant TXT_FUERA : t_texto := (
    x"47", x"72", x"75", x"70", x"6F", x"20", x"20", x"20",
    x"20", x"6E", x"6F", x"20", x"20", x"20", x"20", x"20",
    x"65", x"78", x"69", x"73", x"74", x"65", x"2C", x"20",
    x"6B", x"20", x"3D", x"20", x"20", x"20", x"20", x"20");
  -- plantilla de centro: "C    x  =       " / "C    x  =       "
  constant TXT_CENTRO : t_texto := (
    x"43", x"20", x"20", x"20", x"20", x"78", x"20", x"20",
    x"3D", x"20", x"20", x"20", x"20", x"20", x"20", x"20",
    x"43", x"20", x"20", x"20", x"20", x"78", x"20", x"20",
    x"3D", x"20", x"20", x"20", x"20", x"20", x"20", x"20");

  constant C_ESP   : std_logic_vector(7 downto 0) := x"20";   -- ' '
  constant C_MAS   : std_logic_vector(7 downto 0) := x"2B";   -- '+'
  constant C_MENOS : std_logic_vector(7 downto 0) := x"2D";   -- '-'

  -- FSM de conversiones
  constant S_A     : std_logic_vector(2 downto 0) := "000";
  constant S_A_ESP : std_logic_vector(2 downto 0) := "001";
  constant S_B     : std_logic_vector(2 downto 0) := "010";
  constant S_B_ESP : std_logic_vector(2 downto 0) := "011";
  constant S_T     : std_logic_vector(2 downto 0) := "100";
  constant S_T_ESP : std_logic_vector(2 downto 0) := "101";
  signal est, sig_est : std_logic_vector(2 downto 0) := S_A;
  signal ld_a, ld_b, ld_t, gd_a, gd_b, gd_t : std_logic;

  -- registros y conversor
  signal bcd_ini  : std_logic := '0';
  signal bcd_in   : std_logic_vector(31 downto 0) := (others => '0');
  signal bcd_out  : std_logic_vector(39 downto 0);
  signal bcd_listo: std_logic;
  signal bcd_a, bcd_b : std_logic_vector(11 downto 0) := (others => '0');
  signal neg_a, neg_b : std_logic := '0';
  signal bcd_t    : std_logic_vector(39 downto 0) := (others => '0');

  -- combinacional
  signal ra, rb   : t_dim;
  signal va, vb   : t_coord;
  signal mag_a, mag_b : t_coord;
  signal or_a, or_b : t_coord;            -- OR de los bits de la derecha
  signal p        : std_logic_vector(3 downto 0);   -- columna dentro de la línea
  signal linea2   : std_logic;
  signal r_lin    : t_dim;
  signal r_ok     : std_logic;
  signal bcd_lin  : std_logic_vector(11 downto 0);
  signal neg_lin  : std_logic;
  signal signo    : std_logic_vector(7 downto 0);
  signal campo    : std_logic_vector(31 downto 0);  -- 4 caracteres del valor
  signal nz       : std_logic_vector(9 downto 0);   -- dígito de T distinto de 0
  signal mostrar  : std_logic_vector(9 downto 0);   -- dígitos de T visibles
  signal fuera    : std_logic;
  signal jj, kk   : std_logic_vector(15 downto 0);
  signal c_fijo, c_centro, c_tiempo, c_fuera : std_logic_vector(7 downto 0);
  signal t_reposo, t_proc, t_centro, t_tiempo, t_fuera : std_logic_vector(7 downto 0);

begin

  -- ================================================= coordenadas a mostrar
  ra <= pagina & '0';
  rb <= pagina & '1';
  with ra select va <=
    centro(9 downto 0) when "0000",
    centro(19 downto 10) when "0001",
    centro(29 downto 20) when "0010",
    centro(39 downto 30) when "0011",
    centro(49 downto 40) when "0100",
    centro(59 downto 50) when "0101",
    centro(69 downto 60) when "0110",
    centro(79 downto 70) when "0111",
    centro(89 downto 80) when "1000",
    centro(99 downto 90) when others;
  with rb select vb <=
    centro(9 downto 0) when "0000",
    centro(19 downto 10) when "0001",
    centro(29 downto 20) when "0010",
    centro(39 downto 30) when "0011",
    centro(49 downto 40) when "0100",
    centro(59 downto 50) when "0101",
    centro(69 downto 60) when "0110",
    centro(79 downto 70) when "0111",
    centro(89 downto 80) when "1000",
    centro(99 downto 90) when others;

  -- |v| sin sumador: para v negativo, -v invierte cada bit que tenga algún 1 a
  -- su derecha (-v = not v + 1). or_a(i) = v(i-1) or ... or v(0).
  or_a(0) <= '0';
  or_a(1) <= va(0);
  or_a(2) <= va(1) or or_a(1);
  or_a(3) <= va(2) or or_a(2);
  or_a(4) <= va(3) or or_a(3);
  or_a(5) <= va(4) or or_a(4);
  or_a(6) <= va(5) or or_a(5);
  or_a(7) <= va(6) or or_a(6);
  or_a(8) <= va(7) or or_a(7);
  or_a(9) <= va(8) or or_a(8);
  or_b(0) <= '0';
  or_b(1) <= vb(0);
  or_b(2) <= vb(1) or or_b(1);
  or_b(3) <= vb(2) or or_b(2);
  or_b(4) <= vb(3) or or_b(3);
  or_b(5) <= vb(4) or or_b(4);
  or_b(6) <= vb(5) or or_b(5);
  or_b(7) <= vb(6) or or_b(6);
  or_b(8) <= vb(7) or or_b(7);
  or_b(9) <= vb(8) or or_b(8);
  mag_a <= va xor (or_a and (9 downto 0 => va(9)));
  mag_b <= vb xor (or_b and (9 downto 0 => vb(9)));

  conv : entity work.bcd_secuencial
    port map (clk => clk, rst => rst, inicio => bcd_ini, bin => bcd_in,
              bcd => bcd_out, listo => bcd_listo);

  -- ================================================= FSM de conversiones
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        est <= S_A;
      else
        est <= sig_est;
      end if;
    end if;
  end process;

  process (est, bcd_listo)
  begin
    sig_est <= est;
    ld_a <= '0'; ld_b <= '0'; ld_t <= '0';
    gd_a <= '0'; gd_b <= '0'; gd_t <= '0';
    case est is
      when S_A     => ld_a <= '1'; sig_est <= S_A_ESP;
      when S_A_ESP => if bcd_listo = '1' then gd_a <= '1'; sig_est <= S_B; end if;
      when S_B     => ld_b <= '1'; sig_est <= S_B_ESP;
      when S_B_ESP => if bcd_listo = '1' then gd_b <= '1'; sig_est <= S_T; end if;
      when S_T     => ld_t <= '1'; sig_est <= S_T_ESP;
      when S_T_ESP => if bcd_listo = '1' then gd_t <= '1'; sig_est <= S_A; end if;
      when others  => sig_est <= S_A;
    end case;
  end process;

  -- ================================================= registros de resultados
  process (clk)
  begin
    if rising_edge(clk) then
      bcd_ini <= ld_a or ld_b or ld_t;
      if ld_a = '1' then
        bcd_in <= "0000000000000000000000" & mag_a;
        neg_a  <= va(9);
      elsif ld_b = '1' then
        bcd_in <= "0000000000000000000000" & mag_b;
        neg_b  <= vb(9);
      elsif ld_t = '1' then
        bcd_in <= t_ciclos;
      end if;
      if gd_a = '1' then bcd_a <= bcd_out(11 downto 0); end if;
      if gd_b = '1' then bcd_b <= bcd_out(11 downto 0); end if;
      if gd_t = '1' then bcd_t <= bcd_out; end if;
    end if;
  end process;

  -- ================================================= texto
  p      <= idx(3 downto 0);
  linea2 <= idx(4);
  fuera  <= '1' when unsigned(sel_grupo) > unsigned(k_menos1) else '0';
  with sel_grupo select jj <=
    x"3030" when "0000",
    x"3031" when "0001",
    x"3032" when "0010",
    x"3033" when "0011",
    x"3034" when "0100",
    x"3035" when "0101",
    x"3036" when "0110",
    x"3037" when "0111",
    x"3038" when "1000",
    x"3039" when "1001",
    x"3130" when "1010",
    x"3131" when "1011",
    x"3132" when "1100",
    x"3133" when "1101",
    x"3134" when "1110",
    x"3135" when others;
  with k_menos1 select kk <=
    x"3031" when "0000",
    x"3032" when "0001",
    x"3033" when "0010",
    x"3034" when "0011",
    x"3035" when "0100",
    x"3036" when "0101",
    x"3037" when "0110",
    x"3038" when "0111",
    x"3039" when "1000",
    x"3130" when "1001",
    x"3131" when "1010",
    x"3132" when "1011",
    x"3133" when "1100",
    x"3134" when "1101",
    x"3135" when others;

  -- tablas de texto fijo
  t_reposo <= TXT_REPOSO(to_integer(unsigned(idx)));
  t_proc   <= TXT_PROC(to_integer(unsigned(idx)));
  t_centro <= TXT_CENTRO(to_integer(unsigned(idx)));
  t_tiempo <= TXT_TIEMPO(to_integer(unsigned(idx)));
  t_fuera  <= TXT_FUERA(to_integer(unsigned(idx)));

  c_fijo <= t_reposo when final = '0' and procesando = '0' else t_proc;

  -- línea de un centro: "Cjj  xr = svvv  "
  r_lin   <= rb when linea2 = '1' else ra;
  r_ok    <= '1' when unsigned(r_lin) <= unsigned(d_menos1) else '0';
  bcd_lin <= bcd_b when linea2 = '1' else bcd_a;
  neg_lin <= neg_b when linea2 = '1' else neg_a;
  signo   <= C_MENOS when neg_lin = '1' else C_MAS;
  campo   <= C_ESP & C_ESP & signo & "0011" & bcd_lin(3 downto 0)
               when bcd_lin(11 downto 4) = "00000000" else
             C_ESP & signo & "0011" & bcd_lin(7 downto 4) & "0011" & bcd_lin(3 downto 0)
               when bcd_lin(11 downto 8) = "0000" else
             signo & "0011" & bcd_lin(11 downto 8) & "0011" & bcd_lin(7 downto 4) &
               "0011" & bcd_lin(3 downto 0);

  process (p, jj, r_lin, r_ok, campo, t_centro)
  begin
    c_centro <= t_centro;
    case p is
      when "0001" => c_centro <= jj(15 downto 8);
      when "0010" => c_centro <= jj(7 downto 0);
      when "0101" => if r_ok = '0' then c_centro <= C_ESP; end if;
      when "0110" => if r_ok = '1' then c_centro <= "0011" & r_lin; else c_centro <= C_ESP; end if;
      when "1000" => if r_ok = '0' then c_centro <= C_ESP; end if;
      when "1010" => if r_ok = '1' then c_centro <= campo(31 downto 24); else c_centro <= C_ESP; end if;
      when "1011" => if r_ok = '1' then c_centro <= campo(23 downto 16); else c_centro <= C_ESP; end if;
      when "1100" => if r_ok = '1' then c_centro <= campo(15 downto 8);  else c_centro <= C_ESP; end if;
      when "1101" => if r_ok = '1' then c_centro <= campo(7 downto 0);   else c_centro <= C_ESP; end if;
      when others => null;
    end case;
  end process;

  -- pantalla de grupo inexistente
  process (p, linea2, jj, kk, t_fuera)
  begin
    c_fuera <= t_fuera;
    if linea2 = '0' and p = "0110" then
      c_fuera <= jj(15 downto 8);
    elsif linea2 = '0' and p = "0111" then
      c_fuera <= jj(7 downto 0);
    elsif linea2 = '1' and p = "1100" then
      c_fuera <= kk(15 downto 8);
    elsif linea2 = '1' and p = "1101" then
      c_fuera <= kk(7 downto 0);
    end if;
  end process;

  -- T: diez dígitos en las columnas 6..15, sin ceros a la izquierda
  nz(0) <= '0' when bcd_t(3 downto 0) = "0000" else '1';
  nz(1) <= '0' when bcd_t(7 downto 4) = "0000" else '1';
  nz(2) <= '0' when bcd_t(11 downto 8) = "0000" else '1';
  nz(3) <= '0' when bcd_t(15 downto 12) = "0000" else '1';
  nz(4) <= '0' when bcd_t(19 downto 16) = "0000" else '1';
  nz(5) <= '0' when bcd_t(23 downto 20) = "0000" else '1';
  nz(6) <= '0' when bcd_t(27 downto 24) = "0000" else '1';
  nz(7) <= '0' when bcd_t(31 downto 28) = "0000" else '1';
  nz(8) <= '0' when bcd_t(35 downto 32) = "0000" else '1';
  nz(9) <= '0' when bcd_t(39 downto 36) = "0000" else '1';
  mostrar(9) <= nz(9);
  mostrar(8) <= mostrar(9) or nz(8);
  mostrar(7) <= mostrar(8) or nz(7);
  mostrar(6) <= mostrar(7) or nz(6);
  mostrar(5) <= mostrar(6) or nz(5);
  mostrar(4) <= mostrar(5) or nz(4);
  mostrar(3) <= mostrar(4) or nz(3);
  mostrar(2) <= mostrar(3) or nz(2);
  mostrar(1) <= mostrar(2) or nz(1);
  mostrar(0) <= '1';

  process (p, linea2, bcd_t, mostrar, t_tiempo)
  begin
    c_tiempo <= t_tiempo;
    if linea2 = '1' then
      case p is
        when "0110" => if mostrar(9) = '1' then c_tiempo <= "0011" & bcd_t(39 downto 36); end if;
        when "0111" => if mostrar(8) = '1' then c_tiempo <= "0011" & bcd_t(35 downto 32); end if;
        when "1000" => if mostrar(7) = '1' then c_tiempo <= "0011" & bcd_t(31 downto 28); end if;
        when "1001" => if mostrar(6) = '1' then c_tiempo <= "0011" & bcd_t(27 downto 24); end if;
        when "1010" => if mostrar(5) = '1' then c_tiempo <= "0011" & bcd_t(23 downto 20); end if;
        when "1011" => if mostrar(4) = '1' then c_tiempo <= "0011" & bcd_t(19 downto 16); end if;
        when "1100" => if mostrar(3) = '1' then c_tiempo <= "0011" & bcd_t(15 downto 12); end if;
        when "1101" => if mostrar(2) = '1' then c_tiempo <= "0011" & bcd_t(11 downto 8); end if;
        when "1110" => if mostrar(1) = '1' then c_tiempo <= "0011" & bcd_t(7 downto 4); end if;
        when "1111" => c_tiempo <= "0011" & bcd_t(3 downto 0);
        when others => null;
      end case;
    end if;
  end process;

  codigo <= c_fijo   when final = '0' else
            c_tiempo when modo_t = '1' else
            c_fuera  when fuera = '1' else
            c_centro;

end architecture rtl;
