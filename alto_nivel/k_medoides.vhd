-- =============================================================================
-- k_medoides.vhd   (versión en alto nivel, diseño v4)
--
-- Descripción comportamental de la carta ASM: cada estado escribe sus
-- transferencias de registros como en la carta (x <- x + 1, acc <- acc + |a-b|,
-- C[j] <- ganador, ...). La herramienta deduce las señales de control.
--
-- Organización del archivo
--   1. Memorias X, G, L (instancias).
--   2. Unidades funcionales U1..U5: las únicas operaciones aritméticas.
--   3. Condiciones con nombre (comparaciones de igualdad y decisiones).
--   4. Proceso "unidades": operandos de U3, U4, U5 en cada estado (tabla de
--      asignación de sumadores) y valor siguiente del contador cnt.
--   5. Proceso "control": registro de estado y estado siguiente (FSM).
--   6. Proceso "datos": transferencias de registros en cada estado.
--
-- Por qué hay unidades con nombre: escribir "x <= x + 1", "q <= q + 1",
-- "j <= j + 1", ... en cada estado haría que la síntesis creara un sumador por
-- línea (unos 12). La guía permite 5, así que cada estado toma el resultado de
-- una de las 5 unidades y el proceso "unidades" elige sus operandos.
--
-- Algoritmo (mismo resultado que el modelo de referencia):
--   * Cercano en flujo continuo, una coordenada por ciclo, con corte cuando la
--     suma parcial alcanza la mejor distancia completa (igual que v3).
--   * Medoide por pares simétricos: cada distancia d(a,b) se calcula una vez y
--     se suma al costo de a (acumulador de fila, U3) y al de b (costo guardado
--     en L, U4). Los candidatos se comparan en el orden de la lista (centro
--     anterior primero) con mejora estricta; un costo 0 termina el grupo.
--   * Grupos de 1 o 2 puntos: gana L[0] sin calcular (en 2 puntos empatan).
--
-- Unidades funcionales (5 sumadores/restadores):
--   U1  T + 1                  contador de ciclos (32 bits)
--   U2  X[a,r] - X[b,r]        etapa E1 (11 bits con signo)
--   U3  A + B + cin            E2: acumulador; también x + 1 y npos + 1 (24 bits)
--   U4  A + B + cin            corte (s3 + ~mejor + 1), costo de columna y
--                              comparación de candidatos (24 bits + acarreo)
--   U5  A + B + 1              índices: {t,r}, i, q, j, ronda (14 bits)
--
-- Solo std_logic y std_logic_vector; sin variables, funciones ni ciclos.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;     -- + y - sobre std_logic_vector

entity k_medoides is
  generic (
    -- '1': la ROM entrega y un ciclo después de presentar x (ROM síncrona, como
    --      rom_datos.vhd). '0': la ROM es combinacional (y cambia en el mismo
    --      ciclo); el procesador registra y para trabajar con la misma latencia.
    ROM_SINCRONA : std_logic := '1'
  );
  port (
    clk       : in    std_logic;
    rst       : in    std_logic;
    inicio    : in    std_logic;
    -- ROM
    x         : out   std_logic_vector(13 downto 0);
    leer_rom  : out   std_logic;
    y         : in    std_logic_vector(17 downto 0);
    -- RAM de salida
    dir_ram   : out   std_logic_vector(3 downto 0);
    hab_ram   : out   std_logic;
    pulso_ram : out   std_logic;
    datos_ram : inout std_logic_vector(99 downto 0);
    -- consulta y estado
    sel_grupo : in    std_logic_vector(3 downto 0);
    final     : out   std_logic;
    t_ciclos  : out   std_logic_vector(31 downto 0);
    k_menos1  : out   std_logic_vector(3 downto 0);
    d_menos1  : out   std_logic_vector(3 downto 0)
  );
end entity k_medoides;

architecture comportamental of k_medoides is

  -- ------------------------------------------------------------ estados

  -- Registro de estado de 4 bits. Códigos:
  --   0000 REPOSO    0001 CAB0      0010 CAB       0011 CARGA
  --   0100 CER       0101 B_ANT     0110 B_ANT2    0111 B_SCAN
  --   1000 B_FIN     1001 P_PAR     1010 P_CMP     1011 P_ULT
  --   1100 S_LEE0    1101 S_LEE     1110 S_ESC     1111 FIN
  signal estado, sig : std_logic_vector(3 downto 0) := "0000";  -- REPOSO

  -- ------------------------------------------------------------ registros
  -- configuración y tiempo
  signal t_cnt  : std_logic_vector(31 downto 0) := (others => '0');
  signal k_ult  : std_logic_vector(3 downto 0) := (others => '0');          -- k - 1
  signal u_dim  : std_logic_vector(3 downto 0) := (others => '0');          -- D - 1
  signal m_ult  : std_logic_vector(9 downto 0) := (others => '0');          -- m - 1
  signal x_r    : std_logic_vector(13 downto 0) := (others => '0');       -- dirección de la ROM
  -- recorridos
  signal cnt    : std_logic_vector(13 downto 0) := (others => '0');         -- {t, r}
  signal i_iss  : std_logic_vector(9 downto 0) := (others => '0');          -- punto que se emite
  signal i_e2   : std_logic_vector(9 downto 0) := (others => '0');          -- punto que termina en E2
  signal sp_iss : std_logic := '0';                  -- paridad del punto emitido
  signal emit   : std_logic := '0';                  -- hay elementos por emitir
  signal j      : std_logic_vector(3 downto 0) := (others => '0');          -- grupo en curso
  signal ronda  : std_logic_vector(7 downto 0) := (others => '0');
  signal primera, cambio, mov, seed : std_logic := '0';
  -- búsqueda del mínimo
  signal hay    : std_logic := '0';                  -- ya hay un mejor completo
  signal acc    : std_logic_vector(23 downto 0) := (others => '0');         -- suma de E2 / costo de la fila
  signal best   : std_logic_vector(23 downto 0) := (others => '0');         -- mejor distancia o costo
  signal win    : std_logic_vector(9 downto 0) := (others => '0');          -- ganador (grupo o punto)
  signal colacc : std_logic_vector(23 downto 0) := (others => '0');         -- costo de la columna b
  -- tubería: marcas de E1 y E2
  signal v1, f1, l1, lu1, sp1 : std_logic := '0';
  signal v2, f2, l2, lu2, sp2 : std_logic := '0';
  signal un1, un2 : std_logic_vector(9 downto 0) := (others => '0');
  signal mag    : std_logic_vector(9 downto 0) := (others => '0');        -- |a - b| sin el +1 del signo
  signal sg     : std_logic := '0';                  -- signo de a - b
  signal w1, w2 : std_logic_vector(33 downto 0) := (others => '0');  -- palabra L[b]
  -- lista del grupo
  signal q, qd, npos, lastl, primero : std_logic_vector(9 downto 0) := (others => '0');
  signal hay_m, dos_m, tres_m : std_logic := '0';
  -- pares
  signal p, p_next, nxt : std_logic_vector(9 downto 0) := (others => '0');
  signal cost_next : std_logic_vector(23 downto 0) := (others => '0');
  -- salida
  signal word   : std_logic_vector(99 downto 0) := (others => '0');
  signal rod    : std_logic_vector(3 downto 0) := (others => '0');

  -- ------------------------------------------------------------ combinacional
  signal r, h   : std_logic_vector(3 downto 0);
  signal t      : std_logic_vector(9 downto 0);
  signal c_h, c_j : std_logic_vector(9 downto 0);
  signal j_sel  : std_logic_vector(3 downto 0);
  signal c_we   : std_logic;
  signal c_dir  : std_logic_vector(3 downto 0);
  signal c_din  : std_logic_vector(9 downto 0);
  signal xa_dir, xb_dir : std_logic_vector(13 downto 0);
  signal xa_q, xb_q     : std_logic_vector(9 downto 0);
  signal we_x   : std_logic;
  signal g_dir_a, g_dir_b : std_logic_vector(9 downto 0);
  signal g_din, g_qa, g_q : std_logic_vector(3 downto 0);
  signal g_we   : std_logic;
  signal l_dir_a, l_dir_b : std_logic_vector(9 downto 0);
  signal l_din, l_qa, l_qb : std_logic_vector(33 downto 0);
  signal l_we   : std_logic;
  -- unidades funcionales
  signal t_mas  : std_logic_vector(31 downto 0);                                   -- U1
  signal dif    : std_logic_vector(10 downto 0);                                      -- U2
  signal u3_a, u3_b : std_logic_vector(23 downto 0); signal u3_cin : std_logic;      -- U3
  signal u3_ext : std_logic_vector(24 downto 0);
  signal s3     : std_logic_vector(23 downto 0);
  signal u4_a, u4_b : std_logic_vector(23 downto 0); signal u4_cin : std_logic;      -- U4
  signal u4_ext : std_logic_vector(25 downto 0);
  signal s4     : std_logic_vector(23 downto 0);
  signal c4     : std_logic;                                  -- acarreo: A >= B en A + ~B + 1
  signal u5_a, u5_b : std_logic_vector(13 downto 0);                                 -- U5
  signal u5_ext : std_logic_vector(14 downto 0);
  signal s5     : std_logic_vector(13 downto 0);
  signal cnt_sig : std_logic_vector(13 downto 0);
  -- condiciones
  signal r_es_u, r_es_0, t_es_k, t_es_m, t_es_lastl : std_logic;
  signal i_es_m, ie2_es_m, j_es_k, ronda_ult : std_logic;
  signal en_cer, en_par : std_logic;
  signal corte, completo, cero, sdone : std_logic;
  signal kill1, kill_iss : std_logic;
  signal un1_eq_un2, uni_eq_un2 : std_logic;
  signal gan_now : std_logic_vector(9 downto 0);
  signal dif_g, hay_cambio, fin_pasada : std_logic;
  signal ce_kfin, ce_kcorte, ce_avanza_r, ce_avanza_h, ce_fin_punto : std_logic;
  signal ce_sig_punto, ce_para : std_logic;
  signal iss_v, f_iss, l_iss, lu_iss : std_logic;
  signal un_iss : std_logic_vector(9 downto 0);
  signal g_es_j, qd_es_ant, qd_es_m, esc_lista : std_logic;
  signal espia, fin_fila, menor_c, acc_cero, fg_cmp, nxt_es_ult, menor_u : std_logic;
  signal fg, fg_tiene, dif_res, fg_otro, fg_sale : std_logic;
  signal fg_res : std_logic_vector(9 downto 0);
  signal word_ins : std_logic_vector(99 downto 0);
  signal hab_i, contar : std_logic;
  signal y_r, y_int : std_logic_vector(17 downto 0) := (others => '0');   -- palabra de la ROM

begin

  -- =================================================================== 1. memorias
  -- ROM: con ROM combinacional se registra y para igualar la latencia de una ROM síncrona
  process (clk)
  begin
    if rising_edge(clk) then
      y_r <= y;
    end if;
  end process;
  y_int <= y when ROM_SINCRONA = '1' else y_r;

  mem_x : entity work.ram_x
    port map (clk => clk, we_a => we_x, dir_a => xa_dir, din_a => y_int(9 downto 0),
              dout_a => xa_q, dir_b => xb_dir, dout_b => xb_q);

  mem_g : entity work.ram_g
    port map (clk => clk, we_a => g_we, dir_a => g_dir_a, din_a => g_din,
              dout_a => g_qa, dir_b => g_dir_b, dout_b => g_q);

  mem_l : entity work.ram_lc
    port map (clk => clk, we_a => l_we, dir_a => l_dir_a, din_a => l_din,
              dout_a => l_qa, dir_b => l_dir_b, dout_b => l_qb);

  r <= cnt(3 downto 0);
  t <= cnt(13 downto 4);
  h <= cnt(7 downto 4);
  -- banco C: dos lecturas (C[h] y C[j]) y una escritura
  -- (en S_ESC, C[j] apunta al centro siguiente, j + 1, que se empieza a leer)
  j_sel <= s5(3 downto 0) when estado = "1110" else j;  -- S_ESC
  banco : entity work.banco_c
    port map (clk => clk, we => c_we, dir_w => c_dir, din => c_din,
              dir_1 => h, q_1 => c_h, dir_2 => j_sel, q_2 => c_j);
  c_we  <= '1' when (estado = "0011" and seed = '1') or (fg = '1' and fg_tiene = '1') else '0';  -- CARGA
  c_dir <= h when estado = "0011" else j;  -- CARGA
  c_din <= t when estado = "0011" else fg_res;  -- CARGA

  -- X: carga, punto i y centro C[h] (Cercano), candidato p y compañero L[b]
  -- (pares), centro que se escribe (salida)
  we_x   <= '1' when estado = "0011" else '0';  -- CARGA
  xa_dir <= cnt          when estado = "0011" else  -- CARGA
            i_iss & r    when estado = "0100" else  -- CER
            p & r        when estado = "1001" else  -- P_PAR
            c_j & "0000" when estado = "1110" else  -- S_ESC
            c_j & r;
  xb_dir <= l_qb(33 downto 24) & r when estado = "1001" else c_h & r;  -- P_PAR

  -- G: semillas en la carga, etiqueta nueva en Cercano; lectura de la etiqueta
  -- previa (Cercano), de G[C[j]] y del barrido (lista)
  g_we    <= '1' when (estado = "0011" and seed = '1') or (en_cer = '1' and sdone = '1') else '0';  -- CARGA
  g_dir_a <= t when estado = "0011" else i_e2;  -- CARGA
  g_din   <= h when estado = "0011" else gan_now(3 downto 0);  -- CARGA
  g_dir_b <= i_e2 when estado = "0100" else  -- CER
             c_j  when estado = "0101" else  -- B_ANT
             q;

  -- L: escritura de la lista {índice, costo 0} y de los costos de columna
  l_we    <= esc_lista or (en_par and v2 and l2);
  l_dir_a <= un2 when estado = "1001" else npos;  -- P_PAR
  l_din   <= w2(33 downto 24) & s4 when estado = "1001" else  -- P_PAR
             c_j & "000000000000000000000000"          when estado = "0110" else  -- B_ANT2
             qd & "000000000000000000000000";
  l_dir_b <= cnt_sig(13 downto 4);               -- lectura anticipada de L[t]

  -- =================================================================== 2. unidades funcionales
  t_mas  <= t_cnt + 1;                                                         -- U1
  dif    <= (xa_q(9) & xa_q) - (xb_q(9) & xb_q);                               -- U2 (11 bits)
  u3_ext <= (u3_a & '1') + (u3_b & u3_cin);                                    -- U3
  s3     <= u3_ext(24 downto 1);
  u4_ext <= ('0' & u4_a & '1') + ('0' & u4_b & u4_cin);                        -- U4
  s4     <= u4_ext(24 downto 1);
  c4     <= u4_ext(25);
  u5_ext <= (u5_a & '1') + (u5_b & '1');                                       -- U5
  s5     <= u5_ext(14 downto 1);

  -- =================================================================== 3. condiciones
  r_es_u     <= '1' when r = u_dim else '0';
  r_es_0     <= '1' when r = "0000" else '0';
  t_es_k     <= '1' when t = ("000000" & k_ult) else '0';
  t_es_m     <= '1' when t = m_ult else '0';
  t_es_lastl <= '1' when t = lastl else '0';
  i_es_m     <= '1' when i_iss = m_ult else '0';
  ie2_es_m   <= '1' when i_e2 = m_ult else '0';
  j_es_k     <= '1' when j = k_ult else '0';
  ronda_ult  <= '1' when ronda = "11111110" else '0';     -- ronda 255
  en_cer     <= '1' when estado = "0100" else '0';  -- CER
  en_par     <= '1' when estado = "1001" else '0';  -- P_PAR

  -- Cercano: decisiones de E2 (U4 calcula s3 + ~mejor + 1; acarreo = s3 >= mejor)
  un1_eq_un2 <= '1' when un1 = un2 else '0';
  uni_eq_un2 <= '1' when un_iss = un2 else '0';
  corte    <= en_cer and v2 and hay and c4;
  completo <= en_cer and v2 and l2 and not corte;              -- mejora estricta
  cero     <= completo when s3 = "000000000000000000000000" else '0';
  sdone    <= (en_cer and v2 and (corte or l2) and lu2) or cero;
  kill1    <= en_cer and v2 and (sp1 xnor sp2) and
              (sdone or (corte and un1_eq_un2));
  kill_iss <= en_cer and emit and v2 and (sp_iss xnor sp2) and
              (sdone or (corte and uni_eq_un2));
  gan_now  <= un2 when completo = '1' else win;
  dif_g    <= '1' when gan_now(3 downto 0) /= g_q else '0';
  hay_cambio <= primera or cambio or dif_g;
  fin_pasada <= sdone and ie2_es_m;

  -- Cercano: lado de emisión (casos excluyentes)
  ce_kfin      <= kill_iss and sdone;                 -- terminó el punto que se emite
  ce_kcorte    <= kill_iss and not sdone;             -- se cortó el centro que se emite
  ce_avanza_r  <= not kill_iss and emit and not r_es_u;
  ce_avanza_h  <= not kill_iss and emit and r_es_u and not t_es_k;
  ce_fin_punto <= not kill_iss and emit and r_es_u and t_es_k;
  ce_sig_punto <= (ce_kfin or ce_fin_punto) and not i_es_m;
  ce_para      <= (ce_kfin or ce_fin_punto) and i_es_m;

  -- marcas del elemento que se emite
  iss_v  <= (emit and not kill_iss) when estado = "0100" else  -- CER
            emit                    when estado = "1001" else '0';  -- P_PAR
  f_iss  <= r_es_0;
  l_iss  <= r_es_u;
  lu_iss <= (r_es_u and t_es_lastl) when estado = "1001" else t_es_k;  -- P_PAR
  un_iss <= t;

  -- lista del grupo
  g_es_j    <= '1' when g_q = j else '0';
  qd_es_ant <= '1' when qd = c_j else '0';
  qd_es_m   <= '1' when qd = m_ult else '0';
  esc_lista <= '1' when (estado = "0110" and g_es_j = '1') or  -- B_ANT2
                        (estado = "0111" and g_es_j = '1' and qd_es_ant = '0') else '0';  -- B_SCAN

  -- pares
  espia      <= '1' when en_par = '1' and v2 = '1' and l2 = '1' and un2 = nxt else '0';
  fin_fila   <= en_par and v2 and lu2;
  menor_c    <= not hay or not c4;                    -- P_CMP: U4 = acc + ~mejor + 1
  acc_cero   <= '1' when acc = "000000000000000000000000" else '0';
  fg_cmp     <= menor_c and acc_cero;                 -- costo 0: nadie lo mejora
  nxt_es_ult <= '1' when nxt = lastl else '0';
  menor_u    <= not c4;                               -- P_ULT: U4 = costo + ~mejor + 1

  -- fin de grupo (B_FIN con 0, 1 o 2 miembros; P_CMP con costo 0; P_ULT)
  fg <= '1' when (estado = "1000" and tres_m = '0') or  -- B_FIN
                 (estado = "1010" and fg_cmp = '1') or  -- P_CMP
                 estado = "1011" else '0';  -- P_ULT
  fg_tiene <= hay_m when estado = "1000" else '1';  -- B_FIN
  fg_res   <= primero when estado = "1000" else  -- B_FIN
              p       when estado = "1010" else  -- P_CMP
              p_next  when menor_u = '1' else
              win;
  dif_res  <= '1' when fg_tiene = '1' and fg_res /= c_j else '0';
  fg_otro  <= fg and not j_es_k;
  fg_sale  <= fg and j_es_k and ((not primera and not mov and not dif_res) or ronda_ult);

  -- salida: palabra con la coordenada que llega de X insertada en el campo rod
  word_ins( 9 downto  0) <= xa_q when rod = "0000" else word( 9 downto  0);
  word_ins(19 downto 10) <= xa_q when rod = "0001" else word(19 downto 10);
  word_ins(29 downto 20) <= xa_q when rod = "0010" else word(29 downto 20);
  word_ins(39 downto 30) <= xa_q when rod = "0011" else word(39 downto 30);
  word_ins(49 downto 40) <= xa_q when rod = "0100" else word(49 downto 40);
  word_ins(59 downto 50) <= xa_q when rod = "0101" else word(59 downto 50);
  word_ins(69 downto 60) <= xa_q when rod = "0110" else word(69 downto 60);
  word_ins(79 downto 70) <= xa_q when rod = "0111" else word(79 downto 70);
  word_ins(89 downto 80) <= xa_q when rod = "1000" else word(89 downto 80);
  word_ins(99 downto 90) <= xa_q when rod = "1001" else word(99 downto 90);

  -- =================================================================== 4. unidades por estado
  unidades : process (estado, x_r, cnt, r_es_u, t_es_m, k_ult, f2, acc, mag, sg, s3, best,
                      ce_sig_punto, ce_kcorte, ce_avanza_h, ce_avanza_r, fin_pasada,
                      hay_cambio, i_iss, npos, q, tres_m, fg, fg_otro, j, ronda, w2,
                      colacc, emit, t_es_lastl, fg_cmp, nxt_es_ult, nxt, cost_next, s5)
  begin
    -- por omisión: U3 = x + 1, U4 = s3 + ~mejor + 1, U5 = cnt + 1, cnt se conserva
    u3_a <= "0000000000" & x_r;  u3_b <= "000000000000000000000000";  u3_cin <= '1';
    u4_a <= s3;  u4_b <= not best;  u4_cin <= '1';
    u5_a <= cnt; u5_b <= "00000000000000";
    cnt_sig <= cnt;

    case estado is
      when "0010" => -- CAB
        cnt_sig <= "00000000000000";                                   -- {i, r} = {0, 0}

      when "0011" => -- CARGA
        if r_es_u = '1' and t_es_m = '1' then
          u5_a <= "0000000000" & k_ult;                      -- i <- k
          cnt_sig <= "00000000000000";
        else
          if r_es_u = '1' then
            u5_b <= "0000000000" & not r;                    -- {i, r} <- {i+1, 0}
          end if;
          cnt_sig <= s5;                                     -- r <- r+1
        end if;

      when "0100" => -- CER
        if f2 = '1' then                                     -- acc <- (0 | acc) + |a-b|
          u3_a <= "000000000000000000000000";
        else
          u3_a <= acc;
        end if;
        u3_b <= "00000000000000" & mag;  u3_cin <= sg;
        if ce_sig_punto = '1' then
          u5_a <= "0000" & i_iss;                            -- i <- i+1
          cnt_sig <= "00000000000000";
        elsif ce_kcorte = '1' or ce_avanza_h = '1' then
          u5_b <= "0000000000" & not r;                      -- {h, r} <- {h+1, 0}
          cnt_sig <= s5;
        elsif ce_avanza_r = '1' then
          cnt_sig <= s5;                                     -- r <- r+1
        end if;
        if fin_pasada = '1' and hay_cambio = '0' then
          cnt_sig <= "00000000000000";
        end if;

      when "0110" | "0111" => -- B_ANT2 | B_SCAN
        u3_a <= "00000000000000" & npos;                     -- npos <- npos+1
        u5_a <= "0000" & q;                                  -- q <- q+1

      when "1001" => -- P_PAR
        u3_a <= acc;                                         -- costo de la fila
        u3_b <= "00000000000000" & mag;  u3_cin <= sg;
        if f2 = '1' then                                     -- costo de la columna b
          u4_a <= w2(23 downto 0);
        else
          u4_a <= colacc;
        end if;
        u4_b <= "00000000000000" & mag;  u4_cin <= sg;
        if emit = '1' and r_es_u = '0' then
          cnt_sig <= s5;                                     -- r <- r+1
        elsif emit = '1' and t_es_lastl = '0' then
          u5_b <= "0000000000" & not r;                      -- {b, r} <- {b+1, 0}
          cnt_sig <= s5;
        end if;

      when "1010" => -- P_CMP
        u4_a <= acc;                                         -- acc >= mejor ?
        if fg_cmp = '0' and nxt_es_ult = '0' then
          u5_a <= nxt & "1111";                              -- {b, r} <- {nxt+1, 0}
          cnt_sig <= s5;
        end if;

      when "1011" => -- P_ULT
        u4_a <= cost_next;                                   -- costo del último >= mejor ?

      when "1100" => -- S_LEE0
        cnt_sig <= s5;                                       -- r <- r+1

      when "1101" => -- S_LEE
        if r_es_u = '0' then
          cnt_sig <= s5;
        end if;

      when "1110" => -- S_ESC
        u5_a <= "0000000000" & j;                            -- j <- j+1
        cnt_sig <= "00000000000001";

      when others =>
        null;
    end case;

    -- fin de grupo: U5 avanza j o la ronda
    if fg = '1' then
      if fg_otro = '1' then
        u5_a <= "0000000000" & j;
      else
        u5_a <= "000000" & ronda;
        cnt_sig <= "00000000000000";
      end if;
    end if;

    -- inicio de la primera fila de pares
    if estado = "1000" and tres_m = '1' then  -- B_FIN
      cnt_sig <= "00000000010000";                                      -- {b, r} <- {1, 0}
    end if;
  end process;

  -- =================================================================== 5. control (FSM)
  reg_estado : process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        estado <= "0000";  -- REPOSO
      else
        estado <= sig;
      end if;
    end if;
  end process;

  siguiente : process (estado, inicio, r_es_u, t_es_m, fin_pasada, hay_cambio, qd_es_m,
                       tres_m, fin_fila, fg_cmp, nxt_es_ult, j_es_k, fg, fg_otro, fg_sale)
  begin
    sig <= estado;
    case estado is
      when "0000" => if inicio = '1' then sig <= "0001"; end if;  -- REPOSO
      when "0001" => sig <= "0010";  -- CAB0
      when "0010" => sig <= "0011";  -- CAB
      when "0011" => if r_es_u = '1' and t_es_m = '1' then sig <= "0100"; end if;  -- CARGA
      when "0100" => -- CER
        if fin_pasada = '1' then
          if hay_cambio = '1' then sig <= "0101"; else sig <= "1100"; end if;  -- B_ANT, S_LEE0
        end if;
      when "0101" => sig <= "0110";  -- B_ANT
      when "0110" => sig <= "0111";  -- B_ANT2
      when "0111" => if qd_es_m = '1' then sig <= "1000"; end if;  -- B_SCAN
      when "1000" => if tres_m = '1' then sig <= "1001"; end if;  -- B_FIN
      when "1001" => if fin_fila = '1' then sig <= "1010"; end if;  -- P_PAR
      when "1010" => -- P_CMP
        if fg_cmp = '0' then
          if nxt_es_ult = '1' then sig <= "1011"; else sig <= "1001"; end if;  -- P_ULT, P_PAR
        end if;
      when "1100" => sig <= "1101";  -- S_LEE0
      when "1101" => if r_es_u = '1' then sig <= "1110"; end if;  -- S_LEE
      when "1110" => if j_es_k = '1' then sig <= "1111"; else sig <= "1101"; end if;  -- S_ESC
      when "1111" => if inicio = '1' then sig <= "0001"; end if;  -- FIN
      when others   => null;                                 -- "1011": fin de grupo
    end case;
    if fg = '1' then
      if fg_otro = '1' then
        sig <= "0101";                                      -- siguiente grupo
      elsif fg_sale = '1' then
        sig <= "1100";                                     -- centros estables: escribir
      else
        sig <= "0100";                                        -- otra reasignación
      end if;
    end if;
  end process;

  hab_i     <= '0' when estado = "0000" or estado = "1111" else '1';  -- REPOSO, FIN
  contar    <= hab_i;
  hab_ram   <= hab_i;
  leer_rom  <= '1' when estado = "0001" or estado = "0010" or estado = "0011" else '0';  -- CAB0, CAB, CARGA
  pulso_ram <= '1' when estado = "1110" else '0';  -- S_ESC
  final     <= '1' when estado = "1111" else '0';  -- FIN

  -- =================================================================== 6. datos
  datos : process (clk)
  begin
    if rising_edge(clk) then

      -- ----------------------------------------------- en todos los estados
      cnt <= cnt_sig;
      qd  <= q;
      rod <= r;
      if contar = '1' then
        t_cnt <= t_mas;                                      -- T <- T + 1
      end if;
      -- tubería: E1 <- emisión, E2 <- E1
      v1 <= iss_v;  f1 <= f_iss;  l1 <= l_iss;  lu1 <= lu_iss;  un1 <= un_iss;  sp1 <= sp_iss;
      v2 <= v1 and not kill1;  f2 <= f1;  l2 <= l1;  lu2 <= lu1;  un2 <= un1;  sp2 <= sp1;
      mag <= dif(9 downto 0) xor (9 downto 0 => dif(10));    -- |a-b| = mag + sg
      sg  <= dif(10);
      w1  <= l_qb;
      w2  <= w1;

      -- ----------------------------------------------- por estado
      case estado is

        when "0000" | "1111" => -- REPOSO | FIN
          if inicio = '1' then
            t_cnt <= (others => '0');
            x_r   <= (others => '0');
          end if;

        when "0001" => -- CAB0
          x_r <= s3(13 downto 0);                            -- x <- 1

        when "0010" => -- CAB
          k_ult <= y_int(17 downto 14);                      -- cabecera: k-1, D-1, m-1
          u_dim <= y_int(13 downto 10);
          m_ult <= y_int(9 downto 0);
          x_r   <= s3(13 downto 0);                          -- x <- 2
          seed <= '1';  primera <= '1';  cambio <= '0';  mov <= '0';
          hay  <= '0';  emit <= '0';     ronda <= (others => '0');

        when "0011" => -- CARGA
          x_r <= s3(13 downto 0);                            -- X[i,r] <- ROM[x]; x <- x+1
          -- semillas: C[i] <- i y G[i] <- i (escrituras de c_we y g_we)
          if r_es_u = '1' and t_es_k = '1' then
            seed <= '0';
          end if;
          if r_es_u = '1' and t_es_m = '1' then
            i_iss <= s5(9 downto 0);                         -- primera asignación desde i = k
            i_e2  <= s5(9 downto 0);
            emit  <= '1';
            hay   <= '0';
          end if;

        when "0100" => -- CER
          if v2 = '1' then
            acc <= s3;                                       -- acc <- acc + |a-b|
          end if;
          if completo = '1' then
            best <= s3;                                      -- mejor <- distancia; ganador <- h
            win  <= un2;
          end if;
          if sdone = '1' then
            hay <= '0';
          elsif completo = '1' then
            hay <= '1';
          end if;
          -- emisión
          if ce_sig_punto = '1' then
            i_iss  <= s5(9 downto 0);                        -- siguiente punto
            sp_iss <= not sp_iss;
            if ce_kfin = '1' then
              i_e2 <= s5(9 downto 0);
            end if;
          end if;
          if ce_para = '1' then
            emit <= '0';
          end if;
          -- fin de la búsqueda de un punto: G[i] <- ganador (en la RAM)
          if sdone = '1' then
            if primera = '0' and dif_g = '1' then
              cambio <= '1';
            end if;
            if sp_iss /= sp2 then
              i_e2 <= i_iss;                                 -- la emisión va en el siguiente
            end if;
            if ie2_es_m = '1' then                           -- fin de la pasada
              emit <= '0';
              j    <= (others => '0');
              if hay_cambio = '1' then
                mov  <= '0';
              end if;
            end if;
          end if;

        when "0101" =>                                      -- B_ANT: lee G[C[j]]
          q <= (others => '0');  npos <= (others => '0');
          hay_m <= '0';  dos_m <= '0';  tres_m <= '0';  hay <= '0';

        when "0110" | "0111" =>                          -- B_ANT2 | B_SCAN: L[npos] <- {miembro, 0}
          q <= s5(9 downto 0);
          if esc_lista = '1' then
            npos  <= s3(9 downto 0);
            lastl <= npos;
            if hay_m = '0' then
              primero <= l_din(33 downto 24);
            end if;
            tres_m <= tres_m or dos_m;
            dos_m  <= dos_m or hay_m;
            hay_m  <= '1';
          end if;

        when "1000" => -- B_FIN
          if tres_m = '1' then                               -- fila 0: candidato L[0]
            p    <= primero;
            acc  <= (others => '0');
            nxt  <= "0000000001";
            emit <= '1';
            hay  <= '0';
          end if;

        when "1001" => -- P_PAR
          if v2 = '1' then
            acc    <= s3;                                    -- costo(a) <- costo(a) + |a-b|
            colacc <= s4;                                    -- costo(b) <- costo(b) + |a-b|
          end if;
          if espia = '1' then                                -- primer par: datos de la fila siguiente
            cost_next <= s4;
            p_next    <= w2(33 downto 24);
          end if;
          if emit = '1' and r_es_u = '1' and t_es_lastl = '1' then
            emit <= '0';
          end if;

        when "1010" => -- P_CMP
          if menor_c = '1' then                              -- mejora estricta
            best <= acc;
            win  <= p;
            hay  <= '1';
          end if;
          if fg_cmp = '0' and nxt_es_ult = '0' then          -- siguiente fila
            acc  <= cost_next;
            p    <= p_next;
            nxt  <= s5(13 downto 4);
            emit <= '1';
          end if;

        when "1100" => -- S_LEE0
          -- la palabra se borra aquí y no en las transiciones que llegan a S_LEE0:
          -- esas condiciones salen de las cadenas de acarreo de U3/U4 y la síntesis
          -- las replicaría en los 100 bits del registro
          word <= (others => '0');

        when "1101" => -- S_LEE
          word <= word_ins;                                  -- palabra[r-1] <- X[C[j], r-1]

        when "1110" =>                                      -- S_ESC: RAM[j] <- palabra (Pulso_RAM)
          rod <= "0000";
          if j_es_k = '0' then
            j    <= s5(3 downto 0);
            word <= (others => '0');
          end if;

        when others =>
          null;
      end case;

      -- ----------------------------------------------- fin de grupo
      if fg = '1' then
        if dif_res = '1' then                                -- C[j] <- ganador (c_we)
          mov <= '1';
        end if;
        if fg_otro = '1' then
          j <= s5(3 downto 0);
        else
          ronda <= s5(7 downto 0);
          if fg_sale = '1' then
            j    <= (others => '0');
          else                                               -- otra reasignación
            primera <= '0';  cambio <= '0';
            i_iss <= (others => '0');  i_e2 <= (others => '0');
            emit  <= '1';  hay <= '0';
          end if;
        end if;
      end if;

      -- ----------------------------------------------- reset
      if rst = '1' then
        emit  <= '0';
        v1    <= '0';
        v2    <= '0';
        hay   <= '0';
        t_cnt <= (others => '0');
      end if;
    end if;
  end process;

  -- =================================================================== salidas
  x         <= x_r;
  dir_ram   <= sel_grupo when estado = "1111" else j;  -- FIN
  datos_ram <= word_ins when hab_i = '1' else (others => 'Z');
  t_ciclos  <= t_cnt;
  k_menos1  <= k_ult;
  d_menos1  <= u_dim;

end architecture comportamental;
