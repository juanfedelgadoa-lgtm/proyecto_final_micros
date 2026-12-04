-- =============================================================================
-- k_medoides.vhd
-- Procesador K-medoides (caja negra del documento de diseño).
--
--   Entradas : clk, rst, inicio, y (palabra de ROM), sel_grupo (switches)
--   Salidas  : x y leer_rom hacia la ROM; dir_ram, hab_ram, pulso_ram y el
--              bus bidireccional datos_ram hacia la RAM de salida; final.
--   Observación: t_ciclos (tiempo de procesamiento en ciclos), k-1 y D-1.
--
-- Caja gris: unidad_control (FSM) + camino_datos (registros, 5 unidades
-- aritméticas, memorias X, G, L y banco C).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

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

architecture estructural of k_medoides is

  signal hab_i : std_logic;

  signal t_clr, contar, x_clr, x_inc, cab_ld, salto, sp_tog : std_logic;
  signal sel_e2, cnt_op, i_op, ie_op, sel_xa, sel_gr : std_logic_vector(1 downto 0);
  signal sel_inc : std_logic_vector(2 downto 0);
  signal emit_set, emit_clr, pf_set, pf_clr, modo_med, iss_v, kill1 : std_logic;
  signal acc_ld, completo, bestv_set, bestv_clr : std_logic;
  signal primera_set, primera_clr, cambio_set, cambio_clr : std_logic;
  signal mov_set, mov_clr, seed_set, seed_clr : std_logic;
  signal we_x, g_we, sel_gw, c_we, sel_cw, sel_res : std_logic;
  signal build_clr, q_inc, l_wr, sel_ld, sel_la, med_ini, cand_adv : std_logic;
  signal j_clr, j_inc, ronda_clr, ronda_inc, word_clr, cap_en, consulta : std_logic;

  signal r_eq_u, r_eq_0, t_eq_k, t_eq_m, t_eq_tlast, t_eq_self : std_logic;
  signal self_eq_lastl, i_eq_m, ie2_eq_m, j_eq_k, ronda_ult : std_logic;
  signal emit, primera, cambio, mov, seed, hay_m, dos_m, bestv : std_logic;
  signal v2, l2, lu2, sp1_eq_sp2, spi_eq_sp2, un1_eq_un2, uni_eq_un2 : std_logic;
  signal ge, suma_cero, dif_g, dif_c, g_eq_j, qd_eq_ant, qd_eq_m : std_logic;

begin

  hab_ram <= hab_i;

  uc : entity work.unidad_control
    port map (
      clk => clk, rst => rst, inicio => inicio,
      leer_rom => leer_rom, hab_ram => hab_i, pulso_ram => pulso_ram, final => final,
      t_clr => t_clr, contar => contar, x_clr => x_clr, x_inc => x_inc, cab_ld => cab_ld,
      sel_e2 => sel_e2, sel_inc => sel_inc, salto => salto,
      cnt_op => cnt_op, i_op => i_op, ie_op => ie_op, sp_tog => sp_tog,
      emit_set => emit_set, emit_clr => emit_clr, pf_set => pf_set, pf_clr => pf_clr,
      modo_med => modo_med, iss_v => iss_v, kill1 => kill1,
      acc_ld => acc_ld, completo => completo, bestv_set => bestv_set, bestv_clr => bestv_clr,
      primera_set => primera_set, primera_clr => primera_clr,
      cambio_set => cambio_set, cambio_clr => cambio_clr,
      mov_set => mov_set, mov_clr => mov_clr, seed_set => seed_set, seed_clr => seed_clr,
      we_x => we_x, sel_xa => sel_xa, g_we => g_we, sel_gw => sel_gw, sel_gr => sel_gr,
      c_we => c_we, sel_cw => sel_cw, sel_res => sel_res,
      build_clr => build_clr, q_inc => q_inc, l_wr => l_wr, sel_ld => sel_ld, sel_la => sel_la,
      med_ini => med_ini, cand_adv => cand_adv, j_clr => j_clr, j_inc => j_inc,
      ronda_clr => ronda_clr, ronda_inc => ronda_inc, word_clr => word_clr, cap_en => cap_en,
      consulta => consulta,
      r_eq_u => r_eq_u, r_eq_0 => r_eq_0, t_eq_k => t_eq_k, t_eq_m => t_eq_m,
      t_eq_tlast => t_eq_tlast, t_eq_self => t_eq_self, self_eq_lastl => self_eq_lastl,
      i_eq_m => i_eq_m, ie2_eq_m => ie2_eq_m, j_eq_k => j_eq_k, ronda_ult => ronda_ult,
      emit => emit, primera => primera, cambio => cambio, mov => mov, seed => seed,
      hay_m => hay_m, dos_m => dos_m, bestv => bestv,
      v2 => v2, l2 => l2, lu2 => lu2,
      sp1_eq_sp2 => sp1_eq_sp2, spi_eq_sp2 => spi_eq_sp2,
      un1_eq_un2 => un1_eq_un2, uni_eq_un2 => uni_eq_un2,
      ge => ge, suma_cero => suma_cero, dif_g => dif_g, dif_c => dif_c,
      g_eq_j => g_eq_j, qd_eq_ant => qd_eq_ant, qd_eq_m => qd_eq_m);

  cd : entity work.camino_datos
    generic map (ROM_SINCRONA => ROM_SINCRONA)
    port map (
      clk => clk, rst => rst,
      rom_dir => x, rom_dato => y,
      ram_dir => dir_ram, ram_datos => datos_ram, hab_ram => hab_i,
      sel_consulta => sel_grupo,
      t_ciclos => t_ciclos, k_menos1 => k_menos1, d_menos1 => d_menos1,
      t_clr => t_clr, contar => contar, x_clr => x_clr, x_inc => x_inc, cab_ld => cab_ld,
      sel_e2 => sel_e2, sel_inc => sel_inc, salto => salto,
      cnt_op => cnt_op, i_op => i_op, ie_op => ie_op, sp_tog => sp_tog,
      emit_set => emit_set, emit_clr => emit_clr, pf_set => pf_set, pf_clr => pf_clr,
      modo_med => modo_med, iss_v => iss_v, kill1 => kill1,
      acc_ld => acc_ld, completo => completo, bestv_set => bestv_set, bestv_clr => bestv_clr,
      primera_set => primera_set, primera_clr => primera_clr,
      cambio_set => cambio_set, cambio_clr => cambio_clr,
      mov_set => mov_set, mov_clr => mov_clr, seed_set => seed_set, seed_clr => seed_clr,
      we_x => we_x, sel_xa => sel_xa, g_we => g_we, sel_gw => sel_gw, sel_gr => sel_gr,
      c_we => c_we, sel_cw => sel_cw, sel_res => sel_res,
      build_clr => build_clr, q_inc => q_inc, l_wr => l_wr, sel_ld => sel_ld, sel_la => sel_la,
      med_ini => med_ini, cand_adv => cand_adv, j_clr => j_clr, j_inc => j_inc,
      ronda_clr => ronda_clr, ronda_inc => ronda_inc, word_clr => word_clr, cap_en => cap_en,
      consulta => consulta,
      r_eq_u => r_eq_u, r_eq_0 => r_eq_0, t_eq_k => t_eq_k, t_eq_m => t_eq_m,
      t_eq_tlast => t_eq_tlast, t_eq_self => t_eq_self, self_eq_lastl => self_eq_lastl,
      i_eq_m => i_eq_m, ie2_eq_m => ie2_eq_m, j_eq_k => j_eq_k, ronda_ult => ronda_ult,
      emit_o => emit, primera_o => primera, cambio_o => cambio, mov_o => mov, seed_o => seed,
      hay_m_o => hay_m, dos_m_o => dos_m, bestv_o => bestv,
      v2_o => v2, l2_o => l2, lu2_o => lu2,
      sp1_eq_sp2 => sp1_eq_sp2, spi_eq_sp2 => spi_eq_sp2,
      un1_eq_un2 => un1_eq_un2, uni_eq_un2 => uni_eq_un2,
      ge => ge, suma_cero => suma_cero, dif_g => dif_g, dif_c => dif_c,
      g_eq_j => g_eq_j, qd_eq_ant => qd_eq_ant, qd_eq_m => qd_eq_m);

end architecture estructural;
