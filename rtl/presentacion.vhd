-- =============================================================================
-- presentacion.vhd
-- Contenido de la LCD 16x2. El controlador de la pantalla pide el carácter
-- idx (0..15 línea 1, 16..31 línea 2) y este bloque devuelve su código ASCII.
--
-- Pantallas:
--   reposo      "K-medoides FPGA " / "KEY1 = Inicio   "
--   procesando  "Procesando...   " / "                "
--   centro      "C03  x0 =  -512 " / "C03  x1 =  +511 "
--               (SW[3:0] = posición de la RAM, SW[6:4] = página p:
--                coordenadas 2p y 2p+1)
--   fuera       "Grupo 12 no     " / "existe, k = 04  "
--   tiempo      "T (ciclos):     " / "      1854202   " (SW17 = 1)
--
-- Las conversiones a decimal usan bcd_secuencial (sin sumadores). Este bloque
-- es periférico: sus contadores no forman parte del procesador K-medoides.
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
    sel_grupo : in  std_logic_vector(W_GRP-1 downto 0);
    pagina    : in  std_logic_vector(2 downto 0);
    k_menos1  : in  std_logic_vector(W_GRP-1 downto 0);
    d_menos1  : in  std_logic_vector(W_DIM-1 downto 0);
    t_ciclos  : in  std_logic_vector(W_T-1 downto 0);
    centro    : in  std_logic_vector(W_CENTRO-1 downto 0);   -- bus de la RAM
    idx       : in  std_logic_vector(4 downto 0);
    codigo    : out std_logic_vector(7 downto 0)
  );
end entity presentacion;

architecture rtl of presentacion is

  type t_texto is array (0 to 31) of character;
  constant TXT_REPOSO : t_texto := "K-medoides FPGA KEY1 = Inicio   ";
  constant TXT_PROC   : t_texto := "Procesando...                   ";
  constant TXT_TIEMPO : t_texto := "T (ciclos):                     ";
  constant TXT_FUERA  : t_texto := "Grupo    no     existe, k =     ";
  constant TXT_CENTRO : t_texto := "C    x  =       C    x  =       ";

  -- ------------------------------------------------------------ utilidades
  function ascii (c : character) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(character'pos(c), 8));
  end function;

  function digito (d : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    return "0011" & d;                               -- '0' + d
  end function;

  -- 0..15 en dos dígitos ASCII (decenas & unidades)
  function dos_digitos (v : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    case v is
      when "1010" => return x"3130";
      when "1011" => return x"3131";
      when "1100" => return x"3132";
      when "1101" => return x"3133";
      when "1110" => return x"3134";
      when "1111" => return x"3135";
      when others => return x"30" & "0011" & v;
    end case;
  end function;

  -- k = (k-1) + 1 en dos dígitos, por tabla
  function k_texto (v : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    case v is
      when "0000" => return x"3031";
      when "0001" => return x"3032";
      when "0010" => return x"3033";
      when "0011" => return x"3034";
      when "0100" => return x"3035";
      when "0101" => return x"3036";
      when "0110" => return x"3037";
      when "0111" => return x"3038";
      when "1000" => return x"3039";
      when "1001" => return x"3130";
      when "1010" => return x"3131";
      when "1011" => return x"3132";
      when "1100" => return x"3133";
      when "1101" => return x"3134";
      when others => return x"3135";
    end case;
  end function;

  function coordenada (w : std_logic_vector(W_CENTRO-1 downto 0);
                       r : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    case r is
      when "0000" => return w( 9 downto  0);
      when "0001" => return w(19 downto 10);
      when "0010" => return w(29 downto 20);
      when "0011" => return w(39 downto 30);
      when "0100" => return w(49 downto 40);
      when "0101" => return w(59 downto 50);
      when "0110" => return w(69 downto 60);
      when "0111" => return w(79 downto 70);
      when "1000" => return w(89 downto 80);
      when others => return w(99 downto 90);
    end case;
  end function;

  -- ------------------------------------------------------------ conversiones
  type t_conv is (C_A, C_A_ESP, C_B, C_B_ESP, C_T, C_T_ESP);
  signal fase     : t_conv := C_A;
  signal bcd_ini  : std_logic := '0';
  signal bcd_in   : std_logic_vector(31 downto 0) := (others => '0');
  signal bcd_out  : std_logic_vector(39 downto 0);
  signal bcd_listo: std_logic;
  signal bcd_a, bcd_b : std_logic_vector(11 downto 0) := (others => '0');
  signal neg_a, neg_b : std_logic := '0';
  signal bcd_t    : std_logic_vector(39 downto 0) := (others => '0');

  signal ra, rb   : std_logic_vector(3 downto 0);
  signal va, vb   : std_logic_vector(9 downto 0);
  signal mag_a, mag_b : std_logic_vector(9 downto 0);

  -- ------------------------------------------------------------ composición
  signal p        : std_logic_vector(3 downto 0);      -- posición dentro de la línea
  signal linea2   : std_logic;
  signal r_lin    : std_logic_vector(3 downto 0);
  signal r_ok     : std_logic;
  signal bcd_lin  : std_logic_vector(11 downto 0);
  signal neg_lin  : std_logic;
  signal signo    : std_logic_vector(7 downto 0);
  signal campo    : std_logic_vector(31 downto 0);     -- 4 caracteres del valor
  signal mostrar  : std_logic_vector(9 downto 0);      -- dígitos de T visibles
  signal fuera    : std_logic;
  signal c_fijo, c_centro, c_tiempo, c_fuera : std_logic_vector(7 downto 0);
  signal i_int    : std_logic_vector(4 downto 0);
  signal jj, kk    : std_logic_vector(15 downto 0);
  signal nz       : std_logic_vector(9 downto 0);

begin

  ra <= pagina & '0';
  rb <= pagina & '1';
  va <= coordenada(centro, ra);
  vb <= coordenada(centro, rb);
  mag_a <= std_logic_vector(unsigned(not va) + 1) when va(9) = '1' else va;
  mag_b <= std_logic_vector(unsigned(not vb) + 1) when vb(9) = '1' else vb;

  conv : entity work.bcd_secuencial
    port map (clk => clk, rst => rst, inicio => bcd_ini, bin => bcd_in,
              bcd => bcd_out, listo => bcd_listo);

  -- convierte en ciclo: coordenada A, coordenada B y T
  process (clk)
  begin
    if rising_edge(clk) then
      bcd_ini <= '0';
      if rst = '1' then
        fase <= C_A;
      else
        case fase is
          when C_A =>
            bcd_in <= "0000000000000000000000" & mag_a;  neg_a <= va(9);
            bcd_ini <= '1'; fase <= C_A_ESP;
          when C_A_ESP =>
            if bcd_listo = '1' then bcd_a <= bcd_out(11 downto 0); fase <= C_B; end if;
          when C_B =>
            bcd_in <= "0000000000000000000000" & mag_b;  neg_b <= vb(9);
            bcd_ini <= '1'; fase <= C_B_ESP;
          when C_B_ESP =>
            if bcd_listo = '1' then bcd_b <= bcd_out(11 downto 0); fase <= C_T; end if;
          when C_T =>
            bcd_in <= t_ciclos;
            bcd_ini <= '1'; fase <= C_T_ESP;
          when C_T_ESP =>
            if bcd_listo = '1' then bcd_t <= bcd_out; fase <= C_A; end if;
        end case;
      end if;
    end if;
  end process;

  -- ---------------------------------------------------------------- texto
  i_int  <= idx;
  jj     <= dos_digitos(sel_grupo);
  kk     <= k_texto(k_menos1);
  p      <= idx(3 downto 0);
  linea2 <= idx(4);
  fuera  <= '1' when unsigned(sel_grupo) > unsigned(k_menos1) else '0';

  c_fijo <= ascii(TXT_REPOSO(to_integer(unsigned(i_int)))) when final = '0' and procesando = '0' else
            ascii(TXT_PROC(to_integer(unsigned(i_int))));

  -- línea de un centro
  r_lin   <= rb when linea2 = '1' else ra;
  r_ok    <= '1' when unsigned(r_lin) <= unsigned(d_menos1) else '0';
  bcd_lin <= bcd_b when linea2 = '1' else bcd_a;
  neg_lin <= neg_b when linea2 = '1' else neg_a;
  signo   <= ascii('-') when neg_lin = '1' else ascii('+');
  campo   <= ascii(' ') & ascii(' ') & signo & digito(bcd_lin(3 downto 0))
               when bcd_lin(11 downto 4) = "00000000" else
             ascii(' ') & signo & digito(bcd_lin(7 downto 4)) & digito(bcd_lin(3 downto 0))
               when bcd_lin(11 downto 8) = "0000" else
             signo & digito(bcd_lin(11 downto 8)) & digito(bcd_lin(7 downto 4)) & digito(bcd_lin(3 downto 0));

  process (p, jj, r_lin, r_ok, campo, i_int)
  begin
    c_centro <= ascii(TXT_CENTRO(to_integer(unsigned(i_int))));
    case p is
      when "0001" => c_centro <= jj(15 downto 8);
      when "0010" => c_centro <= jj(7 downto 0);
      when "0101" => if r_ok = '0' then c_centro <= ascii(' '); end if;
      when "0110" => if r_ok = '1' then c_centro <= digito(r_lin); else c_centro <= ascii(' '); end if;
      when "1000" => if r_ok = '0' then c_centro <= ascii(' '); end if;
      when "1010" => if r_ok = '1' then c_centro <= campo(31 downto 24); else c_centro <= ascii(' '); end if;
      when "1011" => if r_ok = '1' then c_centro <= campo(23 downto 16); else c_centro <= ascii(' '); end if;
      when "1100" => if r_ok = '1' then c_centro <= campo(15 downto 8);  else c_centro <= ascii(' '); end if;
      when "1101" => if r_ok = '1' then c_centro <= campo(7 downto 0);   else c_centro <= ascii(' '); end if;
      when others => null;
    end case;
  end process;

  -- pantalla de grupo inexistente
  process (p, linea2, jj, kk, i_int)
  begin
    c_fuera <= ascii(TXT_FUERA(to_integer(unsigned(i_int))));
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

  -- T: diez dígitos a partir de la columna 6, sin ceros a la izquierda
  g_nz : for d in 0 to 9 generate
    nz(d) <= '1' when bcd_t(4*d+3 downto 4*d) /= "0000" else '0';
  end generate;
  mostrar(9) <= nz(9);
  g_mostrar : for d in 8 downto 1 generate
    mostrar(d) <= mostrar(d+1) or nz(d);
  end generate;
  mostrar(0) <= '1';

  process (p, linea2, bcd_t, mostrar, i_int)
  begin
    c_tiempo <= ascii(TXT_TIEMPO(to_integer(unsigned(i_int))));
    if linea2 = '1' then
      case p is
        when "0110" => if mostrar(9) = '1' then c_tiempo <= digito(bcd_t(39 downto 36)); end if;
        when "0111" => if mostrar(8) = '1' then c_tiempo <= digito(bcd_t(35 downto 32)); end if;
        when "1000" => if mostrar(7) = '1' then c_tiempo <= digito(bcd_t(31 downto 28)); end if;
        when "1001" => if mostrar(6) = '1' then c_tiempo <= digito(bcd_t(27 downto 24)); end if;
        when "1010" => if mostrar(5) = '1' then c_tiempo <= digito(bcd_t(23 downto 20)); end if;
        when "1011" => if mostrar(4) = '1' then c_tiempo <= digito(bcd_t(19 downto 16)); end if;
        when "1100" => if mostrar(3) = '1' then c_tiempo <= digito(bcd_t(15 downto 12)); end if;
        when "1101" => if mostrar(2) = '1' then c_tiempo <= digito(bcd_t(11 downto 8)); end if;
        when "1110" => if mostrar(1) = '1' then c_tiempo <= digito(bcd_t(7 downto 4)); end if;
        when "1111" => c_tiempo <= digito(bcd_t(3 downto 0));
        when others => null;
      end case;
    end if;
  end process;

  codigo <= c_fijo   when final = '0' else
            c_tiempo when modo_t = '1' else
            c_fuera  when fuera = '1' else
            c_centro;

end architecture rtl;
