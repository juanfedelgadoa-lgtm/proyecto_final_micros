-- =============================================================================
-- camino_datos.vhd   (CD del procesador K-medoides, diseño v3)
--
-- Contiene todo lo que almacena o calcula datos; la unidad de control solo
-- tiene el registro de estado y lógica combinacional.
--
-- Memorias internas (3 RAM bipuerto):
--   X : 16384 x 10  dirección = índice(10) & r(4); puerto A escribe (carga) y
--       lee el punto i / candidato p; puerto B lee el centro C[h] / compañero q.
--   G :  1024 x 4   etiqueta de grupo de cada punto.
--   L :  1024 x 10  lista de miembros del grupo en curso (anterior primero).
-- Banco de registros C: 15 x 10 (índice del medoide de cada grupo).
--
-- Unidades aritméticas (5, incluido el comparador):
--   U1  T + 1                         (contador de ciclos, 32 bits)
--   U2  a - b                         (resta de E1, 11 bits con signo)
--   U3  A + B + cin                   (acumulador de E2, 24 bits; también x+1 y npos+1)
--   U4  suma >= mejor                 (comparador de 24 bits)
--   U5  A + B + 1                     (incrementador compartido de 14 bits)
--
-- Tubería de distancia (motor de flujo continuo):
--   emisión -> E1 (|X[a,r]-X[b,r]| como (d xor s), s) -> E2 (acumula, compara)
--   Cada elemento lleva marcas: válido, primero, último, última unidad,
--   unidad (centro h o candidato p) y paridad de búsqueda.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.kmed_pkg.all;

entity camino_datos is
  generic (
    RONDAS_MAX : natural := 255
  );
  port (
    clk          : in    std_logic;
    rst          : in    std_logic;
    -- ROM de entrada
    rom_dir      : out   std_logic_vector(W_DIRROM-1 downto 0);
    rom_dato     : in    std_logic_vector(W_ROM-1 downto 0);
    -- RAM de salida
    ram_dir      : out   std_logic_vector(W_GRP-1 downto 0);
    ram_datos    : inout std_logic_vector(W_CENTRO-1 downto 0);
    hab_ram      : in    std_logic;
    sel_consulta : in    std_logic_vector(W_GRP-1 downto 0);
    -- observación
    t_ciclos     : out   std_logic_vector(W_T-1 downto 0);
    k_menos1     : out   std_logic_vector(W_GRP-1 downto 0);
    d_menos1     : out   std_logic_vector(W_DIM-1 downto 0);

    -- ======================== control (UC -> CD) ========================
    t_clr, contar      : in std_logic;
    x_clr, x_inc       : in std_logic;
    cab_ld             : in std_logic;
    sel_e2             : in std_logic_vector(1 downto 0);  -- 00 flujo, 01 x+1, 10 npos+1
    sel_inc            : in std_logic_vector(2 downto 0);  -- operando del incrementador
    salto              : in std_logic;                     -- suma ~r: pasa a {t+1, 0}
    cnt_op             : in std_logic_vector(1 downto 0);  -- 00 retiene, 01 cero, 10 inc, 11 {1,0}
    i_op               : in std_logic_vector(1 downto 0);  -- 00 retiene, 01 cero, 10 inc
    ie_op              : in std_logic_vector(1 downto 0);  -- 00 retiene, 01 cero, 10 inc, 11 copia i_iss
    sp_tog             : in std_logic;
    emit_set, emit_clr : in std_logic;
    pf_set, pf_clr     : in std_logic;
    modo_med           : in std_logic;
    iss_v              : in std_logic;
    kill1              : in std_logic;
    acc_ld             : in std_logic;
    completo           : in std_logic;
    bestv_set          : in std_logic;
    bestv_clr          : in std_logic;
    primera_set, primera_clr : in std_logic;
    cambio_set, cambio_clr   : in std_logic;
    mov_set, mov_clr         : in std_logic;
    seed_set, seed_clr       : in std_logic;
    we_x               : in std_logic;
    sel_xa             : in std_logic_vector(1 downto 0);  -- 00 cnt, 01 i&r, 10 p&r, 11 C[j]&r
    g_we               : in std_logic;
    sel_gw             : in std_logic;                     -- 0 carga, 1 asignación
    sel_gr             : in std_logic_vector(1 downto 0);  -- 00 i_e2, 01 C[j], 10 q
    c_we               : in std_logic;
    sel_cw             : in std_logic;                     -- 0 carga, 1 resultado
    sel_res            : in std_logic;                     -- 0 primero, 1 ganador
    build_clr          : in std_logic;
    q_inc              : in std_logic;
    l_wr               : in std_logic;
    sel_ld             : in std_logic;                     -- 0 qd, 1 anterior C[j]
    sel_la             : in std_logic;                     -- 0 npos, 1 u
    med_ini            : in std_logic;
    cand_adv           : in std_logic;
    j_clr, j_inc       : in std_logic;
    ronda_clr, ronda_inc : in std_logic;
    word_clr, cap_en   : in std_logic;
    consulta           : in std_logic;

    -- ======================== estado (CD -> UC) =========================
    r_eq_u, r_eq_0     : out std_logic;
    t_eq_k, t_eq_m     : out std_logic;
    t_eq_tlast, t_eq_self : out std_logic;
    self_eq_lastl      : out std_logic;
    i_eq_m, ie2_eq_m   : out std_logic;
    j_eq_k             : out std_logic;
    ronda_ult          : out std_logic;
    emit_o             : out std_logic;
    primera_o, cambio_o, mov_o, seed_o : out std_logic;
    hay_m_o, dos_m_o   : out std_logic;
    bestv_o            : out std_logic;
    v2_o, l2_o, lu2_o  : out std_logic;
    sp1_eq_sp2, spi_eq_sp2 : out std_logic;
    un1_eq_un2, uni_eq_un2 : out std_logic;
    ge, suma_cero      : out std_logic;
    dif_g, dif_c       : out std_logic;
    g_eq_j, qd_eq_ant, qd_eq_m : out std_logic
  );
end entity camino_datos;

architecture rtl of camino_datos is

  constant CERO14 : std_logic_vector(13 downto 0) := (others => '0');
  constant CERO24 : std_logic_vector(23 downto 0) := (others => '0');
  constant UNO_T  : std_logic_vector(13 downto 0) := "00000000010000";   -- {t=1, r=0}
  constant RONDA_ULTIMA : std_logic_vector(W_RONDA-1 downto 0) :=
    std_logic_vector(to_unsigned(RONDAS_MAX - 1, W_RONDA));

  -- ------------------------------------------------------------ registros
  signal t_cnt        : std_logic_vector(W_T-1 downto 0) := (others => '0');
  signal k_ult        : std_logic_vector(W_GRP-1 downto 0) := (others => '0');
  signal u_dim        : std_logic_vector(W_DIM-1 downto 0) := (others => '0');
  signal m_ult        : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal x        : std_logic_vector(W_DIRROM-1 downto 0) := (others => '0');
  signal cnt      : std_logic_vector(W_DIRX-1 downto 0) := (others => '0');   -- {t, r}
  signal i_iss    : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal i_e2     : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal sp_iss   : std_logic := '0';
  signal emit     : std_logic := '0';
  signal pend_first : std_logic := '0';
  signal j        : std_logic_vector(W_GRP-1 downto 0) := (others => '0');
  signal p_iss    : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal self_i   : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal u_cand        : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal tlast    : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal q        : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal qd       : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal npos     : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal lastl    : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal prevl    : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal primero  : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal hay_m, dos_m : std_logic := '0';
  signal C        : t_banco_c := (others => (others => '0'));
  signal rod      : std_logic_vector(W_DIM-1 downto 0) := (others => '0');
  signal word     : std_logic_vector(W_CENTRO-1 downto 0) := (others => '0');
  signal primera, cambio, mov, seed, bestv : std_logic := '0';
  signal ronda    : std_logic_vector(W_RONDA-1 downto 0) := (others => '0');
  -- tubería
  signal v1, f1, l1, lu1, sp1 : std_logic := '0';
  signal un1      : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal v2, f2, l2, lu2, sp2 : std_logic := '0';
  signal un2      : std_logic_vector(W_IDX-1 downto 0) := (others => '0');
  signal mag      : std_logic_vector(W_COORD-1 downto 0) := (others => '0');
  signal sg       : std_logic := '0';
  signal acc      : std_logic_vector(W_SUMA-1 downto 0) := (others => '0');
  signal best     : std_logic_vector(W_SUMA-1 downto 0) := (others => '0');
  signal win      : std_logic_vector(W_IDX-1 downto 0) := (others => '0');

  -- ------------------------------------------------------- combinacional
  signal r        : std_logic_vector(W_DIM-1 downto 0);
  signal t_idx        : std_logic_vector(W_IDX-1 downto 0);
  signal c_t, c_j : std_logic_vector(W_IDX-1 downto 0);
  signal xa_dir, xb_dir : std_logic_vector(W_DIRX-1 downto 0);
  signal xa_q, xb_q     : std_logic_vector(W_COORD-1 downto 0);
  signal g_dir_a, g_dir_b : std_logic_vector(W_IDX-1 downto 0);
  signal g_din, g_q, g_qa : std_logic_vector(W_GRP-1 downto 0);
  signal l_dir_a, l_dir_b, l_din, l_qa, l_qb : std_logic_vector(W_IDX-1 downto 0);
  signal c_dir    : std_logic_vector(W_GRP-1 downto 0);
  signal c_din    : std_logic_vector(W_IDX-1 downto 0);
  signal dif      : std_logic_vector(W_COORD downto 0);       -- U2
  signal e2_a, e2_b : std_logic_vector(W_SUMA-1 downto 0);
  signal e2_cin   : std_logic;
  signal e2_ext   : std_logic_vector(W_SUMA downto 0);
  signal s24      : std_logic_vector(W_SUMA-1 downto 0);      -- U3
  signal inc_a, inc_b : std_logic_vector(W_DIRX-1 downto 0);
  signal inc_ext  : std_logic_vector(W_DIRX downto 0);
  signal inc_s    : std_logic_vector(W_DIRX-1 downto 0);      -- U5
  signal cnt_d    : std_logic_vector(W_DIRX-1 downto 0);
  signal gan_now  : std_logic_vector(W_IDX-1 downto 0);
  signal res      : std_logic_vector(W_IDX-1 downto 0);
  signal un_iss   : std_logic_vector(W_IDX-1 downto 0);
  signal f_iss, l_iss, lu_iss : std_logic;
  signal r_eq_u_i, r_eq_0_i, t_eq_k_i, t_eq_tlast_i, self_eq_lastl_i : std_logic;
  signal u_eq_lastl : std_logic;

begin

  r <= cnt(W_DIM-1 downto 0);
  t_idx <= cnt(W_DIRX-1 downto W_DIM);

  -- ===================================================== memorias internas
  c_t <= C(to_integer(unsigned(cnt(W_DIM+W_GRP-1 downto W_DIM))));
  c_j <= C(to_integer(unsigned(j)));

  xa_dir <= cnt                when sel_xa = "00" else
            i_iss & r          when sel_xa = "01" else
            p_iss & r          when sel_xa = "10" else
            c_j & r;
  xb_dir <= l_qb & r when modo_med = '1' else c_t & r;

  mem_x : entity work.ram_dp
    generic map (W_DIR => W_DIRX, W_DAT => W_COORD)
    port map (clk => clk, we_a => we_x, dir_a => xa_dir,
              din_a => rom_dato(W_COORD-1 downto 0), dout_a => xa_q,
              dir_b => xb_dir, dout_b => xb_q);

  g_dir_a <= t_idx when sel_gw = '0' else i_e2;
  g_din   <= cnt(W_DIM+W_GRP-1 downto W_DIM) when sel_gw = '0' else gan_now(W_GRP-1 downto 0);
  g_dir_b <= i_e2 when sel_gr = "00" else
             c_j  when sel_gr = "01" else
             q;

  mem_g : entity work.ram_dp
    generic map (W_DIR => W_IDX, W_DAT => W_GRP)
    port map (clk => clk, we_a => g_we, dir_a => g_dir_a, din_a => g_din,
              dout_a => g_qa, dir_b => g_dir_b, dout_b => g_q);

  l_dir_a <= npos when sel_la = '0' else u_cand;
  l_din   <= qd when sel_ld = '0' else c_j;
  l_dir_b <= cnt_d(W_DIRX-1 downto W_DIM);       -- t del próximo elemento

  mem_l : entity work.ram_dp
    generic map (W_DIR => W_IDX, W_DAT => W_IDX)
    port map (clk => clk, we_a => l_wr, dir_a => l_dir_a, din_a => l_din,
              dout_a => l_qa, dir_b => l_dir_b, dout_b => l_qb);

  -- ===================================================== unidades aritméticas
  -- U1: contador de ciclos (en el proceso de registros)

  -- U2: resta de E1 con extensión de signo
  dif <= std_logic_vector(resize(signed(xa_q), W_COORD+1) - resize(signed(xb_q), W_COORD+1));

  -- U3: A + B + cin con el acarreo como bit menos significativo
  --     (A & '1') + (B & cin) = 2(A + B + cin) + ...  -> un solo sumador
  e2_a <= (CERO24)                                when sel_e2 = "00" and f2 = '1' else
          acc                                     when sel_e2 = "00" else
          std_logic_vector(resize(unsigned(x), W_SUMA))    when sel_e2 = "01" else
          std_logic_vector(resize(unsigned(npos), W_SUMA));
  e2_b <= std_logic_vector(resize(unsigned(mag), W_SUMA)) when sel_e2 = "00" else CERO24;
  e2_cin <= sg when sel_e2 = "00" else '1';
  e2_ext <= std_logic_vector(unsigned(e2_a & '1') + unsigned(e2_b & e2_cin));
  s24    <= e2_ext(W_SUMA downto 1);

  -- U4: comparador
  ge        <= '1' when unsigned(s24) >= unsigned(best) else '0';
  suma_cero <= '1' when s24 = CERO24 else '0';

  -- U5: incrementador compartido. Con salto = '1' y operando cnt suma ~r + 1,
  --     es decir, pasa de {t, r} a {t+1, 0} con el mismo sumador.
  inc_a <= cnt                                            when sel_inc = "000" else
           std_logic_vector(resize(unsigned(i_iss), W_DIRX)) when sel_inc = "001" else
           std_logic_vector(resize(unsigned(k_ult), W_DIRX))     when sel_inc = "010" else
           std_logic_vector(resize(unsigned(u_cand), W_DIRX))     when sel_inc = "011" else
           std_logic_vector(resize(unsigned(q), W_DIRX))     when sel_inc = "100" else
           std_logic_vector(resize(unsigned(j), W_DIRX))     when sel_inc = "101" else
           std_logic_vector(resize(unsigned(ronda), W_DIRX));
  inc_b <= "0000000000" & (not r) when salto = '1' else CERO14;
  inc_ext <= std_logic_vector(unsigned(inc_a & '1') + unsigned(inc_b & '1'));
  inc_s   <= inc_ext(W_DIRX downto 1);

  -- ===================================================== multiplexores varios
  cnt_d <= cnt    when cnt_op = "00" else
           CERO14 when cnt_op = "01" else
           inc_s  when cnt_op = "10" else
           UNO_T;

  gan_now <= un2 when completo = '1' else win;
  res     <= primero when sel_res = '0' else gan_now;

  c_dir <= cnt(W_DIM+W_GRP-1 downto W_DIM) when sel_cw = '0' else j;
  c_din <= t_idx when sel_cw = '0' else res;

  -- marcas del elemento que se emite
  r_eq_u_i        <= '1' when r = u_dim else '0';
  r_eq_0_i        <= '1' when r = "0000" else '0';
  t_eq_k_i        <= '1' when t_idx = std_logic_vector(resize(unsigned(k_ult), W_IDX)) else '0';
  t_eq_tlast_i    <= '1' when t_idx = tlast else '0';
  self_eq_lastl_i <= '1' when self_i = lastl else '0';
  u_eq_lastl      <= '1' when u_cand = lastl else '0';

  f_iss  <= pend_first when modo_med = '1' else r_eq_0_i;
  l_iss  <= (r_eq_u_i and t_eq_tlast_i) when modo_med = '1' else r_eq_u_i;
  lu_iss <= self_eq_lastl_i when modo_med = '1' else t_eq_k_i;
  un_iss <= p_iss when modo_med = '1' else
            std_logic_vector(resize(unsigned(cnt(W_DIM+W_GRP-1 downto W_DIM)), W_IDX));

  -- ===================================================== registros
  process (clk)
  begin
    if rising_edge(clk) then
      -- U1: tiempo de procesamiento
      if t_clr = '1' then
        t_cnt <= (others => '0');
      elsif contar = '1' then
        t_cnt <= std_logic_vector(unsigned(t_cnt) + 1);
      end if;

      -- configuración desde la cabecera
      if cab_ld = '1' then
        k_ult <= rom_dato(CAB_K_ALTO downto CAB_K_BAJO);
        u_dim <= rom_dato(CAB_D_ALTO downto CAB_D_BAJO);
        m_ult <= rom_dato(CAB_M_ALTO downto CAB_M_BAJO);
      end if;

      -- dirección de la ROM
      if x_clr = '1' then
        x <= (others => '0');
      elsif x_inc = '1' then
        x <= s24(W_DIRROM-1 downto 0);
      end if;

      -- contador combinado {t, r}
      cnt <= cnt_d;

      -- índices de punto en emisión y en E2
      case i_op is
        when "01"   => i_iss <= (others => '0');
        when "10"   => i_iss <= inc_s(W_IDX-1 downto 0);
        when others => null;
      end case;
      case ie_op is
        when "01"   => i_e2 <= (others => '0');
        when "10"   => i_e2 <= inc_s(W_IDX-1 downto 0);
        when "11"   => i_e2 <= i_iss;
        when others => null;
      end case;
      if sp_tog = '1' then
        sp_iss <= not sp_iss;
      end if;

      if emit_clr = '1' then
        emit <= '0';
      elsif emit_set = '1' then
        emit <= '1';
      end if;
      if pf_set = '1' then
        pend_first <= '1';
      elsif pf_clr = '1' then
        pend_first <= '0';
      end if;

      -- grupo actual
      if j_clr = '1' then
        j <= (others => '0');
      elsif j_inc = '1' then
        j <= inc_s(W_GRP-1 downto 0);
      end if;

      -- candidatos de Medoide
      if med_ini = '1' then
        p_iss  <= primero;
        self_i <= (others => '0');
        u_cand      <= std_logic_vector(to_unsigned(1, W_IDX));
        tlast  <= lastl;
      elsif cand_adv = '1' then
        p_iss  <= l_qa;
        self_i <= u_cand;
        u_cand      <= inc_s(W_IDX-1 downto 0);
        if u_eq_lastl = '1' then
          tlast <= prevl;
        else
          tlast <= lastl;
        end if;
      end if;

      -- construcción de la lista L
      qd <= q;
      if build_clr = '1' then
        q     <= (others => '0');
        npos  <= (others => '0');
        hay_m <= '0';
        dos_m <= '0';
      else
        if q_inc = '1' then
          q <= inc_s(W_IDX-1 downto 0);
        end if;
        if l_wr = '1' then
          npos  <= s24(W_IDX-1 downto 0);
          prevl <= lastl;
          lastl <= npos;
          if hay_m = '0' then
            primero <= l_din;
          end if;
          dos_m <= dos_m or hay_m;
          hay_m <= '1';
        end if;
      end if;

      -- banco de centros C
      if c_we = '1' then
        C(to_integer(unsigned(c_dir))) <= c_din;
      end if;

      -- banderas del algoritmo
      if primera_clr = '1' then primera <= '0'; elsif primera_set = '1' then primera <= '1'; end if;
      if cambio_clr  = '1' then cambio  <= '0'; elsif cambio_set  = '1' then cambio  <= '1'; end if;
      if mov_clr     = '1' then mov     <= '0'; elsif mov_set     = '1' then mov     <= '1'; end if;
      if seed_clr    = '1' then seed    <= '0'; elsif seed_set    = '1' then seed    <= '1'; end if;
      if bestv_clr   = '1' then bestv   <= '0'; elsif bestv_set   = '1' then bestv   <= '1'; end if;

      if ronda_clr = '1' then
        ronda <= (others => '0');
      elsif ronda_inc = '1' then
        ronda <= inc_s(W_RONDA-1 downto 0);
      end if;

      -- tubería: E1 y E2
      v1  <= iss_v;
      f1  <= f_iss;
      l1  <= l_iss;
      lu1 <= lu_iss;
      un1 <= un_iss;
      sp1 <= sp_iss;
      v2  <= v1 and not kill1;
      f2  <= f1;
      l2  <= l1;
      lu2 <= lu1;
      un2 <= un1;
      sp2 <= sp1;
      mag <= dif(W_COORD-1 downto 0) xor (W_COORD-1 downto 0 => dif(W_COORD));
      sg  <= dif(W_COORD);

      if acc_ld = '1' then
        acc <= s24;
      end if;
      if completo = '1' then
        best <= s24;
        win  <= un2;
      end if;

      -- palabra de salida
      rod <= r;
      if word_clr = '1' then
        word <= (others => '0');
      elsif cap_en = '1' then
        case rod is
          when "0000" => word( 9 downto  0) <= xa_q;
          when "0001" => word(19 downto 10) <= xa_q;
          when "0010" => word(29 downto 20) <= xa_q;
          when "0011" => word(39 downto 30) <= xa_q;
          when "0100" => word(49 downto 40) <= xa_q;
          when "0101" => word(59 downto 50) <= xa_q;
          when "0110" => word(69 downto 60) <= xa_q;
          when "0111" => word(79 downto 70) <= xa_q;
          when "1000" => word(89 downto 80) <= xa_q;
          when "1001" => word(99 downto 90) <= xa_q;
          when others => null;
        end case;
      end if;

      -- reinicio síncrono de lo que gobierna la secuencia
      if rst = '1' then
        emit  <= '0';
        v1    <= '0';
        v2    <= '0';
        bestv <= '0';
        t_cnt     <= (others => '0');
      end if;
    end if;
  end process;

  -- ===================================================== salidas
  rom_dir   <= x;
  ram_dir   <= sel_consulta when consulta = '1' else j;
  ram_datos <= word when hab_ram = '1' else (others => 'Z');
  t_ciclos  <= t_cnt;
  k_menos1  <= k_ult;
  d_menos1  <= u_dim;

  r_eq_u        <= r_eq_u_i;
  r_eq_0        <= r_eq_0_i;
  t_eq_k        <= t_eq_k_i;
  t_eq_m        <= '1' when t_idx = m_ult else '0';
  t_eq_tlast    <= t_eq_tlast_i;
  t_eq_self     <= '1' when t_idx = self_i else '0';
  self_eq_lastl <= self_eq_lastl_i;
  i_eq_m        <= '1' when i_iss = m_ult else '0';
  ie2_eq_m      <= '1' when i_e2 = m_ult else '0';
  j_eq_k        <= '1' when j = k_ult else '0';
  ronda_ult     <= '1' when ronda = RONDA_ULTIMA else '0';
  emit_o        <= emit;
  primera_o     <= primera;
  cambio_o      <= cambio;
  mov_o         <= mov;
  seed_o        <= seed;
  hay_m_o       <= hay_m;
  dos_m_o       <= dos_m;
  bestv_o       <= bestv;
  v2_o          <= v2;
  l2_o          <= l2;
  lu2_o         <= lu2;
  sp1_eq_sp2    <= sp1 xnor sp2;
  spi_eq_sp2    <= sp_iss xnor sp2;
  un1_eq_un2    <= '1' when un1 = un2 else '0';
  uni_eq_un2    <= '1' when un_iss = un2 else '0';
  dif_g         <= '1' when gan_now(W_GRP-1 downto 0) /= g_q else '0';
  dif_c         <= '1' when res /= c_j else '0';
  g_eq_j        <= '1' when g_q = j else '0';
  qd_eq_ant     <= '1' when qd = c_j else '0';
  qd_eq_m       <= '1' when qd = m_ult else '0';

end architecture rtl;
