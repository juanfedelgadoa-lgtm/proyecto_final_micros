-- =============================================================================
-- VARIANTE: lectura de la ROM en 1 ciclo por palabra (16 estados).
-- Reemplaza a vhdl/kmedoides.vhd SOLO si la ROM del profesor es síncrona
-- (entrega y un ciclo después de recibir x). Con una ROM combinacional da
-- resultados equivocados. Ahorra m*D ciclos en la carga.
-- Cambios respecto a vhdl/kmedoides.vhd:
--   * s_lee1 y s_lee2 se juntan en s_lee: cada ciclo pide ROM[x] y guarda en X
--     la palabra pedida el ciclo anterior.
--   * La dirección de la ROM va un paso adelante: x <- 1 ya en s_cab1.
-- =============================================================================
-- kmedoides.vhd   Procesador K-medoides (carta ASM en alto nivel).
--
-- Bloque 1 del proyecto. Lee la ROM (x, y), agrupa los m puntos en k grupos
-- con distancia Manhattan y escribe los k centros en la RAM de salida.
--
-- ROM (palabras de 18 bits):
--   x = 0     : cabecera  [17:14] = k, [13:10] = D, [9:0] = m (1024 se escribe 0)
--   x = 1 ... : coordenadas de 10 bits en complemento a 2, punto por punto.
-- RAM de salida: posición {j, r} (centro j, coordenada r = 1..D).
-- T cuenta los ciclos con hab_ram = '1': sube con leer_rom y baja después de
-- la última escritura en la RAM.
--
-- Unidades funcionales (5 sumadores/restadores, cada uno escrito una vez):
--   U1  t + 1                      contador de ciclos
--   U2  aux + 1  (o j + 1)         dirección de la ROM, tamaño de la lista, grupo
--   U3  (cnt or masc) + 1          contador de lazos anidados {a, b, c}
--   U4  X[A] - X[B]                diferencia de una coordenada (11 bits)
--   U5  base + |dif|               acumulador de distancias y costos
-- Memorias (5 RAM bipuerto): X, G, L, banco C y RAM de salida.
--
-- Contador cnt = {a(11), b(10), c(4)}:
--   carga     a = i, c = r            cercano  a = i, b = h, c = r
--   lista     a = q                   medoide  a = u (candidato), b = t, c = r
--   salida    c = r
-- La máscara masc llena de unos los campos que llegaron a su límite, así un
-- solo incremento hace "r <- 1 y h <- h + 1" (o "i <- i + 1"). r va de 1 a D,
-- por eso el límite es D tal como viene en la cabecera.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity kmedoides is
  port (
    clk       : in    std_logic;
    rst       : in    std_logic;
    inicio    : in    std_logic;
    x         : out   std_logic_vector(13 downto 0);   -- dirección de la ROM
    leer_rom  : out   std_logic;
    y         : in    std_logic_vector(17 downto 0);   -- dato de la ROM
    dir_ram   : out   std_logic_vector(7 downto 0);
    hab_ram   : out   std_logic;
    we_ram    : out   std_logic;
    datos_ram : inout std_logic_vector(9 downto 0);
    final     : out   std_logic;
    t_ciclos  : out   std_logic_vector(26 downto 0);
    num_k     : out   std_logic_vector(3 downto 0);
    num_d     : out   std_logic_vector(3 downto 0)
  );
end kmedoides;

architecture Behavioral of kmedoides is

  type estados_asm is (s0, s_cab1, s_cab2, s_lee,               -- cabecera y carga
                       s_cer, s_cerf,                           -- grupo más cercano
                       s_lis, s_scan, s_mc0, s_med, s_md1, s_md2, s_gf,  -- medoides
                       s_sal1, s_sal2, s_fin);                  -- salida
  signal st : estados_asm;

  -- registros
  signal t      : std_logic_vector(26 downto 0);   -- ciclos
  signal cnt    : std_logic_vector(24 downto 0);   -- {a, b, c}
  signal aux    : std_logic_vector(13 downto 0);   -- x de la ROM / último de la lista
  signal nk, nd : std_logic_vector(3 downto 0);    -- k y D
  signal nm     : std_logic_vector(10 downto 0);   -- m (11 bits)
  signal j      : std_logic_vector(3 downto 0);    -- grupo en curso
  signal acc    : std_logic_vector(23 downto 0);   -- distancia o costo parcial
  signal best   : std_logic_vector(23 downto 0);   -- mejor distancia o costo
  signal win    : std_logic_vector(9 downto 0);    -- ganador (grupo o punto)
  signal h1, h2 : std_logic_vector(3 downto 0);    -- centro en las etapas 1 y 2
  signal v1, f1, l1, l2 : std_logic;               -- válido, primera y última coord.
  signal cambio : std_logic;                       -- la fase cambió algo
  signal poda   : std_logic;                       -- el costo parcial ya no mejora (registrado)

  -- unidades funcionales
  signal t_mas               : std_logic_vector(26 downto 0);
  signal op2, aux_mas        : std_logic_vector(13 downto 0);
  signal masc, cnt_mas, sig  : std_logic_vector(24 downto 0);
  signal dif                 : std_logic_vector(10 downto 0);
  signal mag                 : std_logic_vector(9 downto 0);
  signal base                : std_logic_vector(23 downto 0);
  signal suma_ext            : std_logic_vector(24 downto 0);
  signal suma                : std_logic_vector(23 downto 0);

  -- condiciones
  signal a_es_m, b_es_k, c_es_d, c_es_1, a_es_n, b_es_n, g_es_j : std_logic;
  signal vacio, jmas_es_k, es_ant, menor, salto, mc, mb, medoide, movio : std_logic;
  signal win_now : std_logic_vector(3 downto 0);

  -- memorias
  signal xa_add, xb_add       : std_logic_vector(13 downto 0);
  signal qa, qb, l_qa, l_qb   : std_logic_vector(9 downto 0);
  signal la_add, lb_add, g_add : std_logic_vector(9 downto 0);
  signal c_q, c_data          : std_logic_vector(9 downto 0);
  signal c_rd, c_wr, g_data, g_q : std_logic_vector(3 downto 0);
  signal x_we, l_we, g_we, c_we, hab : std_logic;

  -- componentes (declarados en la arquitectura, como en test_FSM_canonica de clase)
  component ram_x
    port (c     : in  std_logic;
          we    : in  std_logic;
          data  : in  std_logic_vector(9 downto 0);
          add_a : in  std_logic_vector(13 downto 0);
          add_b : in  std_logic_vector(13 downto 0);
          q_a   : out std_logic_vector(9 downto 0);
          q_b   : out std_logic_vector(9 downto 0));
  end component;

  component ram_g
    port (c      : in  std_logic;
          data   : in  std_logic_vector(3 downto 0);
          wr_add : in  std_logic_vector(9 downto 0);
          rd_add : in  std_logic_vector(9 downto 0);
          we     : in  std_logic;
          q      : out std_logic_vector(3 downto 0));
  end component;

  component ram_l
    port (c     : in  std_logic;
          we    : in  std_logic;
          data  : in  std_logic_vector(9 downto 0);
          add_a : in  std_logic_vector(9 downto 0);
          add_b : in  std_logic_vector(9 downto 0);
          q_a   : out std_logic_vector(9 downto 0);
          q_b   : out std_logic_vector(9 downto 0));
  end component;

  component banco_c
    port (c      : in  std_logic;
          data   : in  std_logic_vector(9 downto 0);
          wr_add : in  std_logic_vector(3 downto 0);
          rd_add : in  std_logic_vector(3 downto 0);
          we     : in  std_logic;
          q      : out std_logic_vector(9 downto 0));
  end component;

begin

  -- ------------------------------------------------------------- memorias
  mem_x : ram_x
    port map (c => clk, we => x_we, data => y(9 downto 0), add_a => xa_add,
              add_b => xb_add, q_a => qa, q_b => qb);
  mem_g : ram_g
    port map (c => clk, data => g_data, wr_add => g_add, rd_add => g_add,
              we => g_we, q => g_q);
  mem_l : ram_l
    port map (c => clk, we => l_we, data => cnt(23 downto 14), add_a => la_add,
              add_b => lb_add, q_a => l_qa, q_b => l_qb);
  mem_c : banco_c
    port map (c => clk, data => c_data, wr_add => c_wr, rd_add => c_rd,
              we => c_we, q => c_q);

  medoide <= '1' when st = s_mc0 or st = s_med or st = s_md1 or st = s_md2 or st = s_gf else '0';

  -- X: A = punto i (carga, cercano), candidato L[u] (medoide) o centro C[j] (salida)
  --    B = centro C[h] (cercano) o miembro L[t] (medoide)
  xa_add <= l_qa & cnt(3 downto 0)             when st = s_med  else
            c_q & cnt(3 downto 0)              when st = s_sal1 else
            cnt(23 downto 14) & cnt(3 downto 0);
  xb_add <= l_qb & cnt(3 downto 0) when st = s_med else c_q & cnt(3 downto 0);
  -- en el ciclo de salida (i = m) no se escribe X: con m = 1024 la dirección
  -- daría la vuelta a X[0]. G y C sí pueden escribirse (valores sin uso).
  x_we   <= '1' when st = s_lee and a_es_m = '0' else '0';

  -- G: en la lista se lee G[q + 1] para tener G[q] en el ciclo de q
  g_add  <= sig(23 downto 14) when st = s_scan else cnt(23 downto 14);
  g_data <= cnt(17 downto 14) when st = s_lee else win_now;
  g_we   <= '1' when (st = s_lee and c_es_1 = '1') or st = s_cerf else '0';

  -- L: se escribe en L[aux + 1]; en el medoide se lee L[t + 1] por la misma razón
  la_add <= aux_mas(9 downto 0) when st = s_scan else cnt(23 downto 14);
  lb_add <= sig(13 downto 4)    when st = s_med  else cnt(13 downto 4);
  l_we   <= '1' when st = s_scan and a_es_m = '0' and g_es_j = '1' else '0';

  -- C: semillas C[i] = i en la carga; C[j] = ganador al final de cada grupo
  c_rd   <= cnt(7 downto 4) when st = s_cer else j;
  c_wr   <= cnt(17 downto 14) when st = s_lee else j;
  c_data <= cnt(23 downto 14) when st = s_lee else win;
  c_we   <= '1' when (st = s_lee and c_es_1 = '1' and cnt(24 downto 18) = "0000000") or
                     (st = s_gf and vacio = '0') else '0';

  -- ------------------------------------------------------------- unidades funcionales
  t_mas    <= t + 1;                                                    -- U1
  op2      <= "0000000000" & j when st = s_gf or st = s_sal2 else aux;
  aux_mas  <= op2 + 1;                                                  -- U2
  cnt_mas  <= (cnt or masc) + 1;                                        -- U3
  sig      <= cnt_mas(24 downto 1) & (cnt_mas(0) or mc);
  dif      <= (qa(9) & qa) - (qb(9) & qb);                              -- U4
  mag      <= dif(9 downto 0) xor (9 downto 0 => dif(10));              -- |dif| = mag + signo
  base     <= (others => '0') when f1 = '1' else acc;
  suma_ext <= (base & '1') + ("00000000000000" & mag & dif(10));        -- U5 (con acarreo)
  suma     <= suma_ext(24 downto 1);

  -- ------------------------------------------------------------- condiciones
  a_es_m    <= '1' when cnt(24 downto 14) = nm else '0';
  b_es_k    <= '1' when cnt(7 downto 4) = nk else '0';
  c_es_d    <= '1' when cnt(3 downto 0) = nd else '0';
  c_es_1    <= '1' when cnt(3 downto 0) = "0001" else '0';
  a_es_n    <= '1' when cnt(23 downto 14) = aux(9 downto 0) else '0';
  b_es_n    <= '1' when cnt(13 downto 4) = aux(9 downto 0) else '0';
  g_es_j    <= '1' when g_q = j else '0';
  vacio     <= aux(10);                                -- la lista sigue en -1
  jmas_es_k <= '1' when aux_mas(3 downto 0) = nk else '0';
  -- en el medoide el centro anterior gana los empates: compara 2*acc < 2*best + 1
  es_ant    <= '1' when medoide = '1' and l_qa = c_q else '0';
  menor     <= '1' when (acc & '0') < (best & es_ant) else '0';
  win_now   <= h2 when menor = '1' else win(3 downto 0);
  movio     <= '1' when vacio = '0' and win /= c_q else '0';   -- el centro del grupo j cambió

  -- máscara del contador: salto = "siguiente a" (siguiente punto o candidato)
  salto <= '1' when st = s_scan or st = s_cerf or (st = s_med and poda = '1') else '0';
  mc    <= c_es_d or salto;
  mb    <= '1' when salto = '1' or
                    (c_es_d = '1' and (st = s_lee or (medoide = '1' and b_es_n = '1'))) else '0';
  masc  <= "00000000000" & (9 downto 0 => mb) & (3 downto 0 => mc);

  -- ------------------------------------------------------------- carta ASM
  process (clk, rst)
  begin
    if rst = '1' then
      st <= s0;
      t  <= (others => '0');
    elsif clk'event and clk = '1' then

      -- tubería de la distancia (cada ciclo)
      if v1 = '1' then
        acc <= suma;                                   -- acc <- acc + |X[A] - X[B]|
      end if;
      v1 <= '0';  f1 <= '0';  l1 <= '0';  poda <= '0';
      l2 <= l1;   h1 <= cnt(7 downto 4);  h2 <= h1;
      if hab = '1' then
        t <= t_mas;                                    -- T <- T + 1
      end if;

      case st is

        when s0 | s_fin =>
          if inicio = '1' then
            t   <= (others => '0');
            aux <= (others => '0');                    -- x <- 0
            st  <= s_cab1;
          end if;

        -- ---------------------------------------------- cabecera
        when s_cab1 =>                                 -- la ROM recibe x = 0
          aux <= aux_mas;                              -- x <- 1 (se pide ROM[1] ya)
          st  <= s_cab2;

        when s_cab2 =>
          nk <= y(17 downto 14);
          nd <= y(13 downto 10);
          if y(9 downto 0) = "0000000000" then
            nm <= "10000000000";                       -- m = 1024
          else
            nm <= '0' & y(9 downto 0);
          end if;
          aux <= aux_mas;                              -- x <- 2
          cnt <= "0000000000000000000000001";          -- i <- 0, r <- 1
          st  <= s_lee;

        -- ---------------------------------------------- carga: una palabra por ciclo
        -- y trae ROM[x - 1] (pedida el ciclo anterior) mientras la ROM recibe x
        when s_lee =>
          if a_es_m = '1' then                         -- i = m: fin de la carga
            cnt    <= "0000000" & nk & "00000000000001";   -- i <- k, h <- 0, r <- 1
            best   <= (others => '1');
            cambio <= '1';                             -- la asignación inicial cuenta como cambio
            st     <= s_cer;
          else                                         -- X[i, r] <- y ; si r = 1: G[i] <- i, C[i] <- i
            aux <= aux_mas;                            -- x <- x + 1
            cnt <= sig;                                -- r <- r + 1 (o r <- 1, i <- i + 1)
          end if;

        -- ---------------------------------------------- paso 2/4: grupo más cercano
        -- flujo continuo: cada ciclo entra una coordenada de d(X[i], X[C[h]])
        when s_cer =>
          if l2 = '1' and menor = '1' then             -- distancia completa y menor
            best <= acc;
            win  <= "000000" & h2;
          end if;
          if a_es_m = '1' then                         -- i = m: fin de la pasada
            j    <= "0000";
            cnt  <= (others => '0');
            best <= (others => '1');
            if cambio = '0' then
              cnt <= "0000000000000000000000001";
              st  <= s_sal1;                           -- nada cambió: salida
            else
              cambio <= '0';
              st     <= s_lis;                         -- recalcular medoides
            end if;
          elsif b_es_k = '1' then                      -- h = k: se vacía la tubería
            st <= s_cerf;
          else                                         -- emite (i, h, r)
            v1  <= '1';
            f1  <= c_es_1;
            l1  <= c_es_d;
            cnt <= sig;
          end if;

        when s_cerf =>                                 -- G[i] <- ganador; i <- i + 1
          if g_q /= win_now then
            cambio <= '1';
          end if;
          best <= (others => '1');
          cnt  <= sig;
          st   <= s_cer;

        -- ---------------------------------------------- paso 3: medoide de cada grupo
        when s_lis =>                                  -- lista vacía (último = -1)
          aux  <= (others => '1');
          best <= (others => '1');
          st   <= s_scan;

        when s_scan =>                                 -- si G[q] = j: L[último + 1] <- q
          if a_es_m = '1' then
            cnt <= "0000000000000000000000001";        -- u <- 0, t <- 0, r <- 1
            st  <= s_mc0;
          else
            if g_es_j = '1' then
              aux <= aux_mas;
            end if;
            cnt <= sig;                                -- q <- q + 1
          end if;

        when s_mc0 =>                                  -- candidato L[u]: costo <- 0
          acc <= (others => '0');
          if vacio = '1' then
            st <= s_gf;                                -- grupo vacío: conserva su centro
          else
            st <= s_med;
          end if;

        when s_med =>                                  -- emite (u, t, r): |X[L[u], r] - X[L[t], r]|
          v1   <= '1';
          poda <= not menor;                           -- se registra: corta la ruta crítica
          if poda = '1' then                           -- poda: el costo parcial ya no mejora
            cnt <= sig;                                -- u <- u + 1, t <- 0, r <- 1
            if a_es_n = '1' then
              st <= s_gf;
            else
              st <= s_mc0;
            end if;
          elsif c_es_d = '1' and b_es_n = '1' then     -- último término del costo
            st <= s_md1;
          else
            cnt <= sig;
          end if;

        when s_md1 =>                                  -- entra el último término
          st <= s_md2;

        when s_md2 =>                                  -- costo completo
          if menor = '1' then
            best <= acc;
            win  <= l_qa;
          end if;
          cnt <= sig;                                  -- u <- u + 1
          if a_es_n = '1' then
            st <= s_gf;
          else
            st <= s_mc0;
          end if;

        when s_gf =>                                   -- C[j] <- ganador; j <- j + 1
          if movio = '1' then
            cambio <= '1';
          end if;
          j   <= aux_mas(3 downto 0);
          cnt <= (others => '0');
          st  <= s_lis;
          if jmas_es_k = '1' then                      -- último grupo
            best <= (others => '1');
            if cambio = '0' and movio = '0' then
              cnt <= "0000000000000000000000001";
              j   <= "0000";
              st  <= s_sal1;                           -- ningún centro se movió: salida
            else
              cambio <= '0';
              cnt    <= "0000000000000000000000001";   -- i <- 0, h <- 0, r <- 1
              st     <= s_cer;                         -- reasignar
            end if;
          end if;

        -- ---------------------------------------------- salida: RAM[j, r] <- X[C[j], r]
        when s_sal1 =>
          st <= s_sal2;

        when s_sal2 =>
          cnt <= sig;
          st  <= s_sal1;
          if c_es_d = '1' then
            j <= aux_mas(3 downto 0);
            if jmas_es_k = '1' then
              st <= s_fin;
            end if;
          end if;

      end case;
    end if;
  end process;

  hab       <= '0' when st = s0 or st = s_fin else '1';
  hab_ram   <= hab;
  leer_rom  <= '1' when st = s_cab1 or st = s_cab2 or st = s_lee else '0';
  x         <= aux;
  we_ram    <= '1' when st = s_sal2 else '0';
  dir_ram   <= j & cnt(3 downto 0);
  datos_ram <= qa when hab = '1' else (others => 'Z');
  final     <= '1' when st = s_fin else '0';
  t_ciclos  <= t;
  num_k     <= nk;
  num_d     <= nd;

end Behavioral;
