library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity asm_k_medoides is
  generic (
    ROM_SINCRONA : std_logic := '0';
    MAX_RONDAS   : std_logic_vector(7 downto 0) := x"FF"
  );
  port (
    clk, rst, inicio : in std_logic;
    y : in palabra_t;
    d_menos1 : in grupo_t;             -- cabecera ordinaria
    x : out dirrom_t;
    leer_rom : out std_logic;
    sel_grupo : in grupo_t;
    hab_ram, pulso_ram, final, error_rom, limite : out std_logic;
    dir_ram : out grupo_t;
    datos_ram : out centro_t;
    consulta_valida : out std_logic;
    ultima_dimension : out grupo_t;
    t_ciclos : out ciclos_t
  );
end asm_k_medoides;

architecture Behavioral of asm_k_medoides is
  subtype estado_t is std_logic_vector(4 downto 0);
  constant S_REPOSO  : estado_t := "00000";
  constant S_ROM0    : estado_t := "00001";
  constant S_CAB     : estado_t := "00010";
  constant S_EXT_M   : estado_t := "00011";
  constant S_EXT_D   : estado_t := "00100";
  constant S_CARGA   : estado_t := "00101";
  constant A_INICIA  : estado_t := "00110";
  constant A_LEE     : estado_t := "00111";
  constant A_DIST    : estado_t := "01000";
  constant A_FILIA   : estado_t := "01001";
  constant A_EVALUA  : estado_t := "01010";
  constant M_GRUPO   : estado_t := "01011";
  constant M_PIDE    : estado_t := "01100";
  constant M_CAND    : estado_t := "01101";
  constant M_ARRANCA : estado_t := "01110";
  constant M_DIST    : estado_t := "01111";
  constant M_MEJOR   : estado_t := "10000";
  constant M_AVANZA  : estado_t := "10001";
  constant M_PUBLICA : estado_t := "10010";
  constant O_LEE0    : estado_t := "10011";
  constant O_LEE     : estado_t := "10100";
  constant O_ULTIMA  : estado_t := "10101";
  constant O_ESCRIBE : estado_t := "10110";
  constant S_FINAL   : estado_t := "10111";
  constant S_ERROR   : estado_t := "11000";

  constant NULO : enlace_t := (others => '0');
  constant CERO : coste_t := (others => '0');
  signal st : estado_t;
  signal direccion_x, paso_a, paso_b, paso : dirrom_t;
  signal y_reg, dato_rom : palabra_t;
  signal leyendo, activo, listo, consulta, escritura : std_logic;
  signal k_fin, d_fin, j, h, ganador_g, r, peticion, r_mas, r_menos : grupo_t;
  signal k_dec, c_dir_w, c_dir_r, h_dir : grupo_t;
  signal m_fin, i, p, ganador, centro_j, cabeza_idx, c_din : indice_t;
  signal q, sig_p, sig_q, siguiente_q, primero_q, cabeza : enlace_t;
  signal cab_validas, sucios, mascara_h, mascara_ant : std_logic_vector(15 downto 0);
  signal primera, cambio, mov, previo, hay, tag_cambio, semilla, mismo : std_logic;
  signal rondas, tope : std_logic_vector(7 downto 0);
  signal limitado : std_logic;
  signal t : ciclos_t;

  signal carga_x, we_x8, we_x2, we_c, we_g, re_g, en_rom_inc : std_logic;
  signal guia_m, fin_d, sol_dist, emite, volcar, rama_x : std_logic;
  signal a_idx, b_idx, g_dir : indice_t;
  signal x8_a, x8_b : std_logic_vector(12 downto 0);
  signal x2_a, x2_b : std_logic_vector(10 downto 0);
  signal out_a8, out_b8, out_a2, out_b2, dato_a, dato_b : coord_t;
  signal g_q, g_dato : std_logic_vector(14 downto 0);
  signal marca_x, ultima_x, marca_e1, ultima_e1, signo_e1 : std_logic;
  signal delta : std_logic_vector(10 downto 0);
  signal mag_e1 : coord_t;
  signal acumulado, mejor, suma_a, suma_b, suma : coste_t;
  signal acarreo, alcanza, poda_a, poda_m : std_logic;
  signal suma_ext : std_logic_vector(24 downto 0);
  signal palabra, lectura, bus_ram : centro_t;
  signal direccion_ram : grupo_t;
begin
  -- Caja negra. El flanco que escribe el último centro también cuenta en T.
  leyendo <= '1' when st = S_ROM0 or st = S_CAB or
                       st = S_EXT_M or st = S_EXT_D or st = S_CARGA else '0';
  activo <= '0' when st = S_REPOSO or st = S_FINAL or st = S_ERROR else '1';
  listo <= '1' when st = S_FINAL else '0';
  escritura <= '1' when rst = '0' and st = O_ESCRIBE else '0';
  consulta <= '1' when listo = '1' and sel_grupo <= k_fin else '0';
  direccion_ram <= sel_grupo when listo = '1' else j;
  bus_ram <= lectura when consulta = '1' else palabra;
  x <= direccion_x;
  leer_rom <= leyendo;
  hab_ram <= activo;
  pulso_ram <= escritura;
  final <= listo;
  error_rom <= '1' when st = S_ERROR else '0';
  limite <= limitado;
  dir_ram <= direccion_ram;
  datos_ram <= bus_ram;
  consulta_valida <= consulta;
  ultima_dimension <= d_fin;
  t_ciclos <= t;
  tope <= x"01" when MAX_RONDAS = x"00" else MAX_RONDAS;

  resultados: entity work.ram_resultados
    port map (clk => clk, we => escritura, dir => direccion_ram,
              dato => palabra, q => lectura);

  -- ROM de un flanco. Con ROM combinacional se registra la palabra aquí.
  dato_rom <= y when ROM_SINCRONA = '1' else y_reg;
  with dato_rom(10 downto 7) select k_dec <=
    x"1" when x"2", x"2" when x"3", x"3" when x"4", x"4" when x"5",
    x"5" when x"6", x"6" when x"7", x"7" when x"8", x"8" when x"9",
    x"9" when x"A", x"A" when x"B", x"B" when x"C", x"C" when x"D",
    x"D" when x"E", x"E" when x"F", x"0" when others;

  -- A3. Un mismo operador para i, h, j, ronda y m-1 de la cabecera corta.
  with st select paso_a <=
    "0000000" & dato_rom(6 downto 0) when S_CAB,
    "0000" & i                     when S_CARGA | A_FILIA,
    "0000000000" & h               when A_DIST,
    "000000" & rondas              when A_EVALUA,
    "0000000000" & j               when others;
  paso_b <= (others => '1') when st = S_CAB or st = A_FILIA else "00000000000001";
  paso <= paso_a + paso_b;

  -- La dimensión avanza con la tabla de un dígito; su tope es 9.
  with r select r_mas <=
    x"1" when x"0", x"2" when x"1", x"3" when x"2", x"4" when x"3",
    x"5" when x"4", x"6" when x"5", x"7" when x"6", x"8" when x"7",
    x"9" when x"8", x"0" when others;
  with peticion select r_menos <=
    x"0" when x"1", x"1" when x"2", x"2" when x"3", x"3" when x"4",
    x"4" when x"5", x"5" when x"6", x"6" when x"7", x"7" when x"8",
    x"8" when x"9", x"0" when others;

  -- C guarda el índice del centro. H guarda la cabeza de cada lista.
  c_dir_r <= h when st = A_LEE or st = A_DIST else j;
  c_dir_w <= i(3 downto 0) when st = S_CARGA else j;
  c_din <= i when st = S_CARGA else ganador;
  we_c <= '1' when rst = '0' and
            ((st = S_CARGA and r = x"0" and i <= ("000000" & k_fin)) or
             (st = M_PUBLICA and ganador /= centro_j)) else '0';
  centros: entity work.ram_tabla
    port map (clk => clk, we => we_c, wr_add => c_dir_w, rd_add => c_dir_r,
              dato => c_din, q => centro_j);

  we_g <= '1' when st = A_FILIA and rst = '0' else '0';
  h_dir <= ganador_g when st = A_FILIA else j;
  h_cabezas: entity work.ram_tabla
    port map (clk => clk, we => we_g, wr_add => ganador_g, rd_add => h_dir,
              dato => i, q => cabeza_idx);
  with h_dir select mascara_h <=
    x"0001" when x"0", x"0002" when x"1", x"0004" when x"2", x"0008" when x"3",
    x"0010" when x"4", x"0020" when x"5", x"0040" when x"6", x"0080" when x"7",
    x"0100" when x"8", x"0200" when x"9", x"0400" when x"A", x"0800" when x"B",
    x"1000" when x"C", x"2000" when x"D", x"4000" when x"E", x"8000" when others;
  with g_q(14 downto 11) select mascara_ant <=
    x"0001" when x"0", x"0002" when x"1", x"0004" when x"2", x"0008" when x"3",
    x"0010" when x"4", x"0020" when x"5", x"0040" when x"6", x"0080" when x"7",
    x"0100" when x"8", x"0200" when x"9", x"0400" when x"A", x"0800" when x"B",
    x"1000" when x"C", x"2000" when x"D", x"4000" when x"E", x"8000" when others;
  cabeza <= '1' & cabeza_idx when (cab_validas and mascara_h) /= x"0000" else NULO;
  tag_cambio <= '1' when primera = '0' and g_q(14 downto 11) /= ganador_g else '0';
  g_dato <= ganador_g & cabeza;
  g_dir <= p when st = M_PIDE else
           q(9 downto 0) when st = M_ARRANCA or st = M_DIST else i;
  re_g <= '1' when (st = A_LEE and h = x"0" and primera = '0') or
                   st = M_PIDE or st = M_ARRANCA or
                   (st = M_DIST and emite = '1' and r = x"0") else '0';
  grupos: entity work.ram_enlaces
    port map (clk => clk, we => we_g, en => re_g, wr_add => i, rd_add => g_dir,
              dato => g_dato, q => g_q);
  primero_q <= g_q(10 downto 0) when cabeza(9 downto 0) = p else cabeza;
  sig_q <= g_q(10 downto 0);
  siguiente_q <= sig_p when sig_q(10) = '1' and sig_q(9 downto 0) = p else sig_q;

  -- X: concatenar coordenada e índice. Los bancos guardan 8 y 2 coordenadas.
  semilla <= '1' when primera = '1' and i <= ("000000" & k_fin) else '0';
  mismo <= '1' when i = centro_j else '0';
  guia_m <= '1' when st = M_ARRANCA or st = M_DIST else '0';
  volcar <= '1' when st = O_LEE0 or st = O_LEE else '0';
  sol_dist <= '1' when (st = A_LEE and semilla = '0' and mismo = '0') or
                       st = M_ARRANCA or ((st = A_DIST or st = M_DIST) and emite = '1')
               else '0';
  peticion <= d_fin when st = O_LEE0 else
              r when st = S_CARGA or st = A_DIST or st = M_DIST or st = O_LEE else x"0";
  fin_d <= '1' when peticion = d_fin else '0';
  a_idx <= p when guia_m = '1' else centro_j when volcar = '1' else i;
  b_idx <= q(9 downto 0) when guia_m = '1' else centro_j;
  x8_a <= peticion(2 downto 0) & a_idx;
  x8_b <= peticion(2 downto 0) & b_idx;
  x2_a <= peticion(0) & a_idx;
  x2_b <= peticion(0) & b_idx;
  carga_x <= '1' when rst = '0' and st = S_CARGA else '0';
  we_x8 <= carga_x and not peticion(3);
  we_x2 <= carga_x and peticion(3);
  x_bajo: entity work.ram_x8
    port map (clk => clk, we => we_x8, a => x8_a, b => x8_b,
              dato => dato_rom(9 downto 0), qa => out_a8, qb => out_b8);
  x_alto: entity work.ram_x2
    port map (clk => clk, we => we_x2, a => x2_a, b => x2_b,
              dato => dato_rom(9 downto 0), qa => out_a2, qb => out_b2);
  dato_a <= out_a2 when rama_x = '1' else out_a8;
  dato_b <= out_b2 when rama_x = '1' else out_b8;

  -- A1. Ambas coordenadas se extienden con signo antes de sustraer.
  delta <= (dato_a(9) & dato_a) - (dato_b(9) & dato_b);

  -- A2. Acumula |delta| o incrementa la dirección de ROM durante la carga.
  -- (A&1) + (B&s) entrega A+B+s en los bits superiores.
  en_rom_inc <= leyendo;
  suma_a <= "0000000000" & direccion_x when en_rom_inc = '1' else acumulado;
  suma_b <= CERO when en_rom_inc = '1' else "00000000000000" & mag_e1;
  acarreo <= '1' when en_rom_inc = '1' else signo_e1;
  suma_ext <= (suma_a & '1') + (suma_b & acarreo);
  suma <= suma_ext(24 downto 1);
  alcanza <= '1' when suma >= mejor else '0';
  poda_a <= marca_e1 and alcanza when h /= x"0" else '0';
  poda_m <= marca_e1 and alcanza and hay;

  -- Carta ASM. Los registros se transfieren dentro del estado que los utiliza.
  process(clk, rst)
  begin
    if rst = '1' then
      st <= S_REPOSO;
      direccion_x <= (others => '0'); y_reg <= (others => '0');
      k_fin <= x"0"; d_fin <= x"1"; m_fin <= (others => '0');
      j <= x"0"; h <= x"0"; ganador_g <= x"0"; r <= x"0";
      i <= (others => '0'); p <= (others => '0'); ganador <= (others => '0');
      q <= NULO; sig_p <= NULO; cab_validas <= x"0000"; sucios <= x"0000";
      primera <= '1'; cambio <= '0'; mov <= '0'; previo <= '0'; hay <= '0';
      rondas <= x"00"; limitado <= '0'; t <= (others => '0'); emite <= '0';
      acumulado <= CERO; mejor <= CERO; palabra <= (others => '0');
      rama_x <= '0'; marca_x <= '0'; ultima_x <= '0'; marca_e1 <= '0';
      ultima_e1 <= '0'; mag_e1 <= (others => '0'); signo_e1 <= '0';
    elsif rising_edge(clk) then
      if activo = '1' then t <= t + x"00000001"; end if;   -- A4
      if leyendo = '1' then
        y_reg <= y;
        direccion_x <= suma(13 downto 0);
      end if;

      -- Las marcas avanzan al mismo ritmo que los datos leídos.
      rama_x <= peticion(3);
      marca_x <= sol_dist;
      if fin_d = '1' and (guia_m = '0' or siguiente_q(10) = '0') then
        ultima_x <= '1';
      else
        ultima_x <= '0';
      end if;
      marca_e1 <= marca_x;
      if marca_x = '1' then
        mag_e1 <= delta(9 downto 0) xor (9 downto 0 => delta(10));
        signo_e1 <= delta(10);
        ultima_e1 <= ultima_x;
      end if;

      case st is
        when S_REPOSO =>
          if inicio = '1' then st <= S_ROM0; end if;

        when S_ROM0 =>
          st <= S_CAB;

        when S_CAB =>
          k_fin <= k_dec;
          if dato_rom(10 downto 7) < x"2" then
            st <= S_ERROR;
          elsif dato_rom(6 downto 0) = "0000000" then
            st <= S_EXT_M;
          elsif dato_rom(6 downto 0) <= ("000" & dato_rom(10 downto 7)) or
                d_menos1 < x"1" or d_menos1 > x"9" then
            st <= S_ERROR;
          else
            m_fin <= paso(9 downto 0); d_fin <= d_menos1; st <= S_CARGA;
          end if;

        when S_EXT_M =>
          if dato_rom(10) = '1' or dato_rom(9 downto 0) <= ("000000" & k_fin) then
            st <= S_ERROR;
          else
            m_fin <= dato_rom(9 downto 0); st <= S_EXT_D;
          end if;

        when S_EXT_D =>
          if dato_rom(10 downto 4) /= "0000000" or
             dato_rom(3 downto 0) < x"1" or dato_rom(3 downto 0) > x"9" then
            st <= S_ERROR;
          else
            d_fin <= dato_rom(3 downto 0); st <= S_CARGA;
          end if;

        when S_CARGA =>
          -- Cada flanco escribe una coordenada. En r=0 se siembran C[0..k-1].
          if fin_d = '1' then
            r <= x"0";
            if i = m_fin then st <= A_INICIA;
            else i <= paso(9 downto 0); end if;
          else
            r <= r_mas;
          end if;

        when A_INICIA =>
          -- Insertar i de mayor a menor deja cada lista en orden ascendente.
          i <= m_fin; h <= x"0"; cambio <= '0';
          cab_validas <= x"0000"; sucios <= (others => primera);
          st <= A_LEE;

        when A_LEE =>
          if semilla = '1' then
            ganador_g <= i(3 downto 0); st <= A_FILIA;
          elsif mismo = '1' then
            ganador_g <= h; st <= A_FILIA;
          else
            acumulado <= CERO; r <= x"1"; emite <= '1'; st <= A_DIST;
          end if;

        when A_DIST =>
          if marca_e1 = '1' then acumulado <= suma; end if;
          if marca_e1 = '1' and (poda_a = '1' or ultima_e1 = '1') then
            if poda_a = '0' then mejor <= suma; ganador_g <= h; end if;
            emite <= '0'; marca_x <= '0'; marca_e1 <= '0';
            if suma = CERO or h = k_fin then
              st <= A_FILIA;
            else
              h <= paso(3 downto 0); st <= A_LEE;
            end if;
          elsif emite = '1' then
            if fin_d = '1' then emite <= '0';
            else r <= r_mas; end if;
          end if;

        when A_FILIA =>
          cab_validas <= cab_validas or mascara_h;
          if tag_cambio = '1' then
            cambio <= '1'; sucios <= sucios or mascara_h or mascara_ant;
          end if;
          if i = "0000000000" then
            st <= A_EVALUA;
          else
            i <= paso(9 downto 0); h <= x"0"; st <= A_LEE;
          end if;

        when A_EVALUA =>
          j <= x"0";
          if primera = '0' and cambio = '0' then
            st <= O_LEE0;
          elsif rondas = tope then
            limitado <= '1'; st <= O_LEE0;
          else
            rondas <= paso(7 downto 0); mov <= '0'; st <= M_GRUPO;
          end if;

        when M_GRUPO =>
          p <= centro_j; ganador <= centro_j; previo <= '1'; hay <= '0';
          if cabeza(10) = '0' or (sucios and mascara_h) = x"0000" then
            st <= M_PUBLICA;
          else
            st <= M_PIDE;
          end if;

        when M_PIDE =>
          st <= M_CAND;

        when M_CAND =>
          sig_p <= g_q(10 downto 0);
          q <= primero_q; acumulado <= CERO;
          if (previo = '1' and g_q(14 downto 11) /= j) or
             (previo = '0' and p = centro_j) then
            st <= M_AVANZA;
          elsif primero_q(10) = '0' then
            st <= M_MEJOR;
          else
            st <= M_ARRANCA;
          end if;

        when M_ARRANCA =>
          r <= x"1"; emite <= '1'; st <= M_DIST;

        when M_DIST =>
          -- Se emiten coordenadas consecutivas aun al cambiar de compañero.
          -- Si se corta el candidato, se descartan sus lecturas en vuelo.
          if marca_e1 = '1' then acumulado <= suma; end if;
          if poda_m = '1' or (marca_e1 = '1' and ultima_e1 = '1') then
            emite <= '0'; marca_x <= '0'; marca_e1 <= '0';
            if poda_m = '1' then st <= M_AVANZA;
            else st <= M_MEJOR; end if;
          elsif emite = '1' then
            if fin_d = '0' then
              r <= r_mas;
            elsif siguiente_q(10) = '1' then
              q <= siguiente_q; r <= x"0";
            else
              emite <= '0';
            end if;
          end if;

        when M_MEJOR =>
          -- Llegar hasta aquí implica una candidatura completa y sin poda.
          mejor <= acumulado; ganador <= p; hay <= '1'; st <= M_AVANZA;

        when M_AVANZA =>
          if (hay = '1' and mejor = CERO) or (previo = '0' and sig_p(10) = '0') then
            st <= M_PUBLICA;
          else
            if previo = '1' then p <= cabeza(9 downto 0);
            else p <= sig_p(9 downto 0); end if;
            previo <= '0'; st <= M_PIDE;
          end if;

        when M_PUBLICA =>
          if ganador /= centro_j then mov <= '1'; end if;
          if j /= k_fin then
            j <= paso(3 downto 0); st <= M_GRUPO;
          elsif primera = '0' and mov = '0' and ganador = centro_j then
            j <= x"0"; st <= O_LEE0;
          else
            primera <= '0'; st <= A_INICIA;
          end if;

        when O_LEE0 =>
          palabra <= (others => '0'); r <= r_menos; st <= O_LEE;

        when O_LEE =>
          palabra <= palabra(89 downto 0) & dato_a;
          if r = x"0" then st <= O_ULTIMA;
          else r <= r_menos; end if;

        when O_ULTIMA =>
          palabra <= palabra(89 downto 0) & dato_a;
          st <= O_ESCRIBE;

        when O_ESCRIBE =>
          if j = k_fin then st <= S_FINAL;
          else j <= paso(3 downto 0); st <= O_LEE0; end if;

        when S_FINAL | S_ERROR => null;
        when others => st <= S_REPOSO;
      end case;
    end if;
  end process;
end Behavioral;
