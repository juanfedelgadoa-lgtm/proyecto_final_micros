-- =============================================================================
-- unidad_control.vhd   (UC del procesador K-medoides, diseño v3)
--
-- Una FSM de 15 estados más la lógica de decisión del motor de flujo.
--
--   E_REPOSO  espera Inicio
--   E_CAB0    presenta la dirección 0 de la ROM
--   E_CAB     captura k-1, D-1, m-1
--   E_CARGA   escribe X[i,r]; siembra C[j] = j, G[j] = j en la misma pasada
--   E_CER     Cercano en flujo continuo para todos los puntos de la pasada
--   E_B_ANT   pide G[C[j]] (¿el centro anterior sigue en el grupo?)
--   E_B_ANT2  escribe el anterior en L[0] si pertenece; empieza el barrido
--   E_B_SCAN  barre G y escribe en L los demás miembros del grupo j
--   E_B_FIN   grupo vacío / unitario / inicia la búsqueda del medoide
--   E_MED     Medoide en flujo continuo sobre los candidatos de L
--   E_S_LEE0  pide la coordenada 0 del centro j
--   E_S_LEE   pide la coordenada r y guarda la r-1
--   E_S_CAP   guarda la última coordenada
--   E_S_ESC   escribe la palabra en RAM[j] (Pulso_RAM)
--   E_FIN     Final = 1, Hab_RAM = 0, consulta por switches
--
-- Decisiones de E2 (todas combinacionales, ver docs/01_diseno.md, sección 5):
--   corte    = v2 Y hay_mejor Y (suma >= mejor)
--   completo = v2 Y último Y no corte          (mejora estricta garantizada)
--   cero     = completo Y suma = 0
--   fin_busq = (v2 Y (corte O último) Y última_unidad) O cero
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity unidad_control is
  port (
    clk, rst  : in  std_logic;
    inicio    : in  std_logic;
    -- salidas externas
    leer_rom  : out std_logic;
    hab_ram   : out std_logic;
    pulso_ram : out std_logic;
    final     : out std_logic;
    -- control hacia el CD
    t_clr, contar      : out std_logic;
    x_clr, x_inc       : out std_logic;
    cab_ld             : out std_logic;
    sel_e2             : out std_logic_vector(1 downto 0);
    sel_inc            : out std_logic_vector(2 downto 0);
    salto              : out std_logic;
    cnt_op             : out std_logic_vector(1 downto 0);
    i_op               : out std_logic_vector(1 downto 0);
    ie_op              : out std_logic_vector(1 downto 0);
    sp_tog             : out std_logic;
    emit_set, emit_clr : out std_logic;
    pf_set, pf_clr     : out std_logic;
    modo_med           : out std_logic;
    iss_v              : out std_logic;
    kill1              : out std_logic;
    acc_ld             : out std_logic;
    completo           : out std_logic;
    bestv_set          : out std_logic;
    bestv_clr          : out std_logic;
    primera_set, primera_clr : out std_logic;
    cambio_set, cambio_clr   : out std_logic;
    mov_set, mov_clr         : out std_logic;
    seed_set, seed_clr       : out std_logic;
    we_x               : out std_logic;
    sel_xa             : out std_logic_vector(1 downto 0);
    g_we               : out std_logic;
    sel_gw             : out std_logic;
    sel_gr             : out std_logic_vector(1 downto 0);
    c_we               : out std_logic;
    sel_cw             : out std_logic;
    sel_res            : out std_logic;
    build_clr          : out std_logic;
    q_inc              : out std_logic;
    l_wr               : out std_logic;
    sel_ld             : out std_logic;
    sel_la             : out std_logic;
    med_ini            : out std_logic;
    cand_adv           : out std_logic;
    j_clr, j_inc       : out std_logic;
    ronda_clr, ronda_inc : out std_logic;
    word_clr, cap_en   : out std_logic;
    consulta           : out std_logic;
    -- estado desde el CD
    r_eq_u, r_eq_0     : in std_logic;
    t_eq_k, t_eq_m     : in std_logic;
    t_eq_tlast, t_eq_self : in std_logic;
    self_eq_lastl      : in std_logic;
    i_eq_m, ie2_eq_m   : in std_logic;
    j_eq_k             : in std_logic;
    ronda_ult          : in std_logic;
    emit               : in std_logic;
    primera, cambio, mov, seed : in std_logic;
    hay_m, dos_m       : in std_logic;
    bestv              : in std_logic;
    v2, l2, lu2        : in std_logic;
    sp1_eq_sp2, spi_eq_sp2 : in std_logic;
    un1_eq_un2, uni_eq_un2 : in std_logic;
    ge, suma_cero      : in std_logic;
    dif_g, dif_c       : in std_logic;
    g_eq_j, qd_eq_ant, qd_eq_m : in std_logic
  );
end entity unidad_control;

architecture rtl of unidad_control is

  -- Codificación binaria de los 15 estados (registro de estado de 4 bits)
  constant E_REPOSO : std_logic_vector(3 downto 0) := "0000";
  constant E_CAB0   : std_logic_vector(3 downto 0) := "0001";
  constant E_CAB    : std_logic_vector(3 downto 0) := "0010";
  constant E_CARGA  : std_logic_vector(3 downto 0) := "0011";
  constant E_CER    : std_logic_vector(3 downto 0) := "0100";
  constant E_B_ANT  : std_logic_vector(3 downto 0) := "0101";
  constant E_B_ANT2 : std_logic_vector(3 downto 0) := "0110";
  constant E_B_SCAN : std_logic_vector(3 downto 0) := "0111";
  constant E_B_FIN  : std_logic_vector(3 downto 0) := "1000";
  constant E_MED    : std_logic_vector(3 downto 0) := "1001";
  constant E_S_LEE0 : std_logic_vector(3 downto 0) := "1010";
  constant E_S_LEE  : std_logic_vector(3 downto 0) := "1011";
  constant E_S_CAP  : std_logic_vector(3 downto 0) := "1100";
  constant E_S_ESC  : std_logic_vector(3 downto 0) := "1101";
  constant E_FIN    : std_logic_vector(3 downto 0) := "1110";
  signal estado, sig : std_logic_vector(3 downto 0) := "0000";

  -- decisiones del motor de flujo
  signal en_flujo  : std_logic;
  signal corte_i, completo_i, udone, cero, sdone : std_logic;
  signal kill1_i, kill_iss, skip : std_logic;

begin

  -- ---------------------------------------------------------- registro de estado
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        estado <= E_REPOSO;
      else
        estado <= sig;
      end if;
    end if;
  end process;

  -- ---------------------------------------------------------- decisiones de E2
  en_flujo   <= '1' when estado = E_CER or estado = E_MED else '0';
  corte_i    <= en_flujo and v2 and bestv and ge;
  completo_i <= en_flujo and v2 and l2 and not corte_i;
  udone      <= en_flujo and v2 and (corte_i or l2);
  cero       <= completo_i and suma_cero;
  sdone      <= (udone and lu2) or cero;
  -- se anulan los elementos en vuelo de la unidad cortada o de la búsqueda terminada
  kill1_i    <= en_flujo and v2 and sp1_eq_sp2 and (sdone or (corte_i and un1_eq_un2));
  kill_iss   <= en_flujo and emit and v2 and spi_eq_sp2 and (sdone or (corte_i and uni_eq_un2));
  -- en Medoide el candidato no se compara consigo mismo
  skip       <= emit and r_eq_0 and t_eq_self when estado = E_MED else '0';

  completo <= completo_i;
  kill1    <= kill1_i;

  -- ---------------------------------------------------------- lógica de control
  process (estado, inicio, r_eq_u, r_eq_0, t_eq_k, t_eq_m, t_eq_tlast,
           self_eq_lastl, i_eq_m, ie2_eq_m, j_eq_k, ronda_ult, emit, primera,
           cambio, mov, seed, hay_m, dos_m, v2, spi_eq_sp2, dif_g, dif_c,
           g_eq_j, qd_eq_ant, qd_eq_m, completo_i, sdone, kill_iss, skip)
  begin
    -- valores por omisión
    sig <= estado;
    leer_rom <= '0'; hab_ram <= '0'; pulso_ram <= '0'; final <= '0';
    t_clr <= '0'; contar <= '0'; x_clr <= '0'; x_inc <= '0'; cab_ld <= '0';
    sel_e2 <= "00"; sel_inc <= "000"; salto <= '0';
    cnt_op <= "00"; i_op <= "00"; ie_op <= "00"; sp_tog <= '0';
    emit_set <= '0'; emit_clr <= '0'; pf_set <= '0'; pf_clr <= '0';
    modo_med <= '0'; iss_v <= '0'; acc_ld <= '0';
    bestv_set <= '0'; bestv_clr <= '0';
    primera_set <= '0'; primera_clr <= '0'; cambio_set <= '0'; cambio_clr <= '0';
    mov_set <= '0'; mov_clr <= '0'; seed_set <= '0'; seed_clr <= '0';
    we_x <= '0'; sel_xa <= "00"; g_we <= '0'; sel_gw <= '0'; sel_gr <= "00";
    c_we <= '0'; sel_cw <= '0'; sel_res <= '0';
    build_clr <= '0'; q_inc <= '0'; l_wr <= '0'; sel_ld <= '0'; sel_la <= '0';
    med_ini <= '0'; cand_adv <= '0'; j_clr <= '0'; j_inc <= '0';
    ronda_clr <= '0'; ronda_inc <= '0'; word_clr <= '0'; cap_en <= '0';
    consulta <= '0';

    case estado is

      -- ------------------------------------------------------------- reposo
      when E_REPOSO =>
        if inicio = '1' then
          t_clr <= '1';
          x_clr <= '1';
          sig   <= E_CAB0;
        end if;

      -- ------------------------------------------------------------- cabecera
      when E_CAB0 =>
        leer_rom <= '1'; hab_ram <= '1'; contar <= '1';
        sel_e2 <= "01"; x_inc <= '1';                  -- x = 1
        sig <= E_CAB;

      when E_CAB =>
        leer_rom <= '1'; hab_ram <= '1'; contar <= '1';
        cab_ld <= '1';
        sel_e2 <= "01"; x_inc <= '1';                  -- x = 2
        cnt_op <= "01";                                -- {i, r} = {0, 0}
        seed_set <= '1'; ronda_clr <= '1'; primera_set <= '1';
        cambio_clr <= '1'; mov_clr <= '1'; bestv_clr <= '1'; emit_clr <= '1';
        sig <= E_CARGA;

      -- ------------------------------------------------------------- carga
      when E_CARGA =>
        leer_rom <= '1'; hab_ram <= '1'; contar <= '1';
        we_x <= '1'; sel_xa <= "00";                   -- X[i,r] <= y
        sel_e2 <= "01"; x_inc <= '1';
        if seed = '1' then                             -- semillas: C[i] = i, G[i] = i
          c_we <= '1'; sel_cw <= '0';
          g_we <= '1'; sel_gw <= '0';
        end if;
        if r_eq_u = '1' and t_eq_k = '1' then
          seed_clr <= '1';
        end if;
        if r_eq_u = '1' and t_eq_m = '1' then
          -- último dato: la primera asignación empieza en i = k
          sel_inc <= "010"; i_op <= "10"; ie_op <= "10";
          cnt_op <= "01"; emit_set <= '1'; bestv_clr <= '1';
          sig <= E_CER;
        else
          sel_inc <= "000"; salto <= r_eq_u; cnt_op <= "10";
        end if;

      -- ------------------------------------------------------------- Cercano
      when E_CER =>
        hab_ram <= '1'; contar <= '1';
        sel_xa <= "01"; sel_e2 <= "00"; sel_gr <= "00"; sel_gw <= '1';
        acc_ld <= v2;
        bestv_set <= completo_i and not sdone;
        bestv_clr <= sdone;
        iss_v <= emit and not kill_iss;

        -- lado de emisión
        if kill_iss = '1' and sdone = '1' then
          -- la búsqueda del punto que se emite ya terminó: siguiente punto
          if i_eq_m = '1' then
            emit_clr <= '1';
          else
            sel_inc <= "001"; i_op <= "10"; ie_op <= "10";
            cnt_op <= "01"; sp_tog <= '1';
          end if;
        elsif kill_iss = '1' then
          -- el centro que se emite quedó descartado: saltar a {h+1, 0}
          sel_inc <= "000"; salto <= '1'; cnt_op <= "10";
        elsif emit = '1' then
          if r_eq_u = '0' then
            sel_inc <= "000"; salto <= '0'; cnt_op <= "10";
          elsif t_eq_k = '0' then
            sel_inc <= "000"; salto <= '1'; cnt_op <= "10";
          elsif i_eq_m = '0' then
            sel_inc <= "001"; i_op <= "10"; cnt_op <= "01"; sp_tog <= '1';
          else
            emit_clr <= '1';
          end if;
        end if;

        -- lado de E2: fin de la búsqueda de un punto
        if sdone = '1' then
          g_we <= '1';
          if primera = '0' and dif_g = '1' then
            cambio_set <= '1';
          end if;
          if spi_eq_sp2 = '0' then
            ie_op <= "11";                             -- la emisión ya va en el punto siguiente
          end if;
          if ie2_eq_m = '1' then
            -- fin de la pasada
            emit_clr <= '1';
            if primera = '1' or cambio = '1' or dif_g = '1' then
              j_clr <= '1'; mov_clr <= '1';
              sig <= E_B_ANT;
            else
              j_clr <= '1'; cnt_op <= "01"; word_clr <= '1';
              sig <= E_S_LEE0;
            end if;
          end if;
        end if;

      -- ------------------------------------------------------------- lista del grupo
      when E_B_ANT =>
        hab_ram <= '1'; contar <= '1';
        sel_gr <= "01";                                -- lee G[C[j]]
        build_clr <= '1'; bestv_clr <= '1';
        sig <= E_B_ANT2;

      when E_B_ANT2 =>
        hab_ram <= '1'; contar <= '1';
        sel_gr <= "10";                                -- lee G[0]
        if g_eq_j = '1' then
          l_wr <= '1'; sel_ld <= '1'; sel_la <= '0'; sel_e2 <= "10";
        end if;
        sel_inc <= "100"; q_inc <= '1';
        sig <= E_B_SCAN;

      when E_B_SCAN =>
        hab_ram <= '1'; contar <= '1';
        sel_gr <= "10";
        if g_eq_j = '1' and qd_eq_ant = '0' then
          l_wr <= '1'; sel_ld <= '0'; sel_la <= '0'; sel_e2 <= "10";
        end if;
        sel_inc <= "100"; q_inc <= '1';
        if qd_eq_m = '1' then
          sig <= E_B_FIN;
        end if;

      when E_B_FIN =>
        hab_ram <= '1'; contar <= '1';
        if hay_m = '1' and dos_m = '1' then
          -- al menos dos miembros: candidatos L[0], L[1], ...
          med_ini <= '1'; cnt_op <= "11"; pf_set <= '1';
          emit_set <= '1'; bestv_clr <= '1';
          sig <= E_MED;
        else
          if hay_m = '1' then                          -- grupo unitario
            c_we <= '1'; sel_cw <= '1'; sel_res <= '0';
            if dif_c = '1' then
              mov_set <= '1';
            end if;
          end if;                                      -- grupo vacío: conserva C[j]
          if j_eq_k = '0' then
            sel_inc <= "101"; j_inc <= '1';
            sig <= E_B_ANT;
          else
            sel_inc <= "110"; ronda_inc <= '1';
            if (primera = '0' and mov = '0' and not (hay_m = '1' and dif_c = '1'))
               or ronda_ult = '1' then
              j_clr <= '1'; cnt_op <= "01"; word_clr <= '1';
              sig <= E_S_LEE0;
            else
              primera_clr <= '1'; cambio_clr <= '1';
              i_op <= "01"; ie_op <= "01"; cnt_op <= "01";
              emit_clr <= '0'; emit_set <= '1'; bestv_clr <= '1';
              sig <= E_CER;
            end if;
          end if;
        end if;

      -- ------------------------------------------------------------- Medoide
      when E_MED =>
        hab_ram <= '1'; contar <= '1';
        modo_med <= '1'; sel_xa <= "10"; sel_la <= '1'; sel_e2 <= "00";
        acc_ld <= v2;
        bestv_set <= completo_i and not sdone;
        bestv_clr <= sdone;
        iss_v <= emit and not skip and not kill_iss;
        pf_clr <= emit and not skip and not kill_iss;

        -- lado de emisión
        if kill_iss = '1' and sdone = '1' then
          emit_clr <= '1';
        elsif kill_iss = '1' then
          -- candidato podado: pasar al siguiente
          cand_adv <= '1'; sel_inc <= "011"; cnt_op <= "01"; pf_set <= '1';
        elsif emit = '1' then
          if skip = '1' then
            sel_inc <= "000"; salto <= '1'; cnt_op <= "10";
          elsif r_eq_u = '0' then
            sel_inc <= "000"; salto <= '0'; cnt_op <= "10";
          elsif t_eq_tlast = '0' then
            sel_inc <= "000"; salto <= '1'; cnt_op <= "10";
          elsif self_eq_lastl = '0' then
            cand_adv <= '1'; sel_inc <= "011"; cnt_op <= "01"; pf_set <= '1';
          else
            emit_clr <= '1';
          end if;
        end if;

        -- lado de E2: fin del grupo
        if sdone = '1' then
          emit_clr <= '1';
          c_we <= '1'; sel_cw <= '1'; sel_res <= '1';
          if dif_c = '1' then
            mov_set <= '1';
          end if;
          if j_eq_k = '0' then
            sel_inc <= "101"; j_inc <= '1';
            sig <= E_B_ANT;
          else
            sel_inc <= "110"; ronda_inc <= '1';
            if (primera = '0' and mov = '0' and dif_c = '0') or ronda_ult = '1' then
              j_clr <= '1'; cnt_op <= "01"; word_clr <= '1';
              sig <= E_S_LEE0;
            else
              primera_clr <= '1'; cambio_clr <= '1';
              i_op <= "01"; ie_op <= "01"; cnt_op <= "01";
              emit_clr <= '0'; emit_set <= '1'; bestv_clr <= '1';
              sig <= E_CER;
            end if;
          end if;
        end if;

      -- ------------------------------------------------------------- salida
      when E_S_LEE0 =>
        hab_ram <= '1'; contar <= '1';
        sel_xa <= "11";                                -- X[C[j], 0]
        sel_inc <= "000"; cnt_op <= "10";
        sig <= E_S_LEE;

      when E_S_LEE =>
        hab_ram <= '1'; contar <= '1';
        sel_xa <= "11"; cap_en <= '1';                 -- guarda r-1, pide r
        if r_eq_u = '1' then
          sig <= E_S_CAP;
        else
          sel_inc <= "000"; cnt_op <= "10";
        end if;

      when E_S_CAP =>
        hab_ram <= '1'; contar <= '1';
        cap_en <= '1';                                 -- guarda la coordenada D-1
        sig <= E_S_ESC;

      when E_S_ESC =>
        hab_ram <= '1'; contar <= '1';
        pulso_ram <= '1';                              -- RAM[j] <= palabra
        if j_eq_k = '1' then
          sig <= E_FIN;
        else
          sel_inc <= "101"; j_inc <= '1'; cnt_op <= "01"; word_clr <= '1';
          sig <= E_S_LEE0;
        end if;

      -- ------------------------------------------------------------- final
      when E_FIN =>
        final <= '1'; consulta <= '1';
        if inicio = '1' then
          t_clr <= '1';
          x_clr <= '1';
          sig   <= E_CAB0;
        end if;

      -- código sin usar ("1111"): volver al reposo
      when others =>
        sig <= E_REPOSO;

    end case;
  end process;

end architecture rtl;
