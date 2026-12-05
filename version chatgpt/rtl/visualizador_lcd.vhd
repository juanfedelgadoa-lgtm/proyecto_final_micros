library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity visualizador_lcd is
  generic (
    -- Ciclos menos uno a 50 MHz.
    T_ARRANQUE   : espera_t := "00" & x"26259F";  -- 50 ms
    T_REINTENTO  : espera_t := "00" & x"03D08F";  -- 5 ms
    T_REPETICION : espera_t := "00" & x"001D4B";  -- 150 us
    T_PULSO      : espera_t := "00" & x"000031";  -- 1 us
    T_ORDEN      : espera_t := "00" & x"000BB7";  -- 60 us
    T_BORRAR     : espera_t := "00" & x"01869F";  -- 2 ms
    T_PAGINA     : espera_t := "10" & x"3C345F"   -- 750 ms
  );
  port (
    clk, rst : in std_logic;
    calculando, final, error_rom, limite, consulta_valida, mostrar_t : in std_logic;
    sel_grupo, ultima_dimension : in grupo_t;
    datos_ram : in centro_t;
    t_ciclos : in ciclos_t;
    lcd_d : out std_logic_vector(3 downto 0);
    lcd_e, lcd_rs : out std_logic
  );
end visualizador_lcd;

architecture Behavioral of visualizador_lcd is
  subtype estado_t is std_logic_vector(3 downto 0);
  subtype vista_t is std_logic_vector(2 downto 0);
  subtype byte_t is std_logic_vector(7 downto 0);

  constant L_ENCENDER : estado_t := "0000";
  constant L_CONFIG   : estado_t := "0001";
  constant L_SIG_CONF : estado_t := "0010";
  constant L_VISTA    : estado_t := "0011";
  constant L_VALOR    : estado_t := "0100";
  constant L_AJUSTA   : estado_t := "0101";
  constant L_DESPLAZA : estado_t := "0110";
  constant L_DIRECCION: estado_t := "0111";
  constant L_CARACTER : estado_t := "1000";
  constant L_SIG_COL  : estado_t := "1001";
  constant L_PAGINA   : estado_t := "1010";
  constant L_OTRA_DIM : estado_t := "1011";
  constant L_PRE      : estado_t := "1100";
  constant L_ALTO     : estado_t := "1101";
  constant L_BAJO     : estado_t := "1110";
  constant L_ESPERA   : estado_t := "1111";

  constant V_INICIO  : vista_t := "000";
  constant V_OCUPADO : vista_t := "001";
  constant V_ERROR   : vista_t := "010";
  constant V_INVALIDO: vista_t := "011";
  constant V_CENTRO  : vista_t := "100";
  constant V_TIEMPO  : vista_t := "101";

  signal st, retorno : estado_t;
  signal vista, vista_nueva : vista_t;
  signal pag, grupo_visto, fin_visto, col, digito : grupo_t;
  signal config : std_logic_vector(2 downto 0);
  signal nbit, ultimo_bit : std_logic_vector(4 downto 0);
  signal cuenta, demora, meta, a5_a, a5 : espera_t;
  signal bcd : std_logic_vector(39 downto 0);
  signal bin : ciclos_t;
  signal coord_elegida, magnitud : coord_t;
  signal corrige, dim_u, grupo_u, num_t : grupo_t;
  signal fila, signo, tope_visto, cambio_vista, vencio, cronometrar : std_logic;
  signal enviar_byte, mitad_baja, habilita, rs : std_logic;
  signal cable_d : std_logic_vector(3 downto 0);
  signal octeto, orden_config, fijo, caracter : byte_t;
  signal dir_texto : byte_t;
begin
  lcd_d <= cable_d;
  lcd_e <= habilita;
  lcd_rs <= rs;

  vista_nueva <= V_ERROR when error_rom = '1' else
                 V_TIEMPO when final = '1' and mostrar_t = '1' else
                 V_CENTRO when final = '1' and consulta_valida = '1' else
                 V_INVALIDO when final = '1' else
                 V_OCUPADO when calculando = '1' else V_INICIO;
  cambio_vista <= '1' when vista /= vista_nueva or
                           (vista = V_CENTRO and grupo_visto /= sel_grupo) else '0';

  -- A5 incrementa el temporizador, recorre índices o completa el valor absoluto.
  with st select a5_a <=
    (25 downto 10 => '0') & not coord_elegida when L_VALOR,
    (25 downto 3 => '0') & config           when L_SIG_CONF,
    (25 downto 4 => '0') & digito           when L_AJUSTA,
    (25 downto 5 => '0') & nbit             when L_DESPLAZA,
    (25 downto 4 => '0') & col              when L_SIG_COL,
    (25 downto 4 => '0') & pag              when L_OTRA_DIM,
    cuenta when others;
  a5 <= a5_a + ("00" & x"000001");
  with st select meta <=
    T_ARRANQUE when L_ENCENDER,
    T_PULSO when L_PRE | L_ALTO | L_BAJO,
    T_PAGINA when L_PAGINA,
    demora when others;
  vencio <= '1' when cuenta = meta else '0';
  cronometrar <= '1' when st = L_ENCENDER or st = L_PRE or st = L_ALTO or
                         st = L_BAJO or st = L_ESPERA or
                         (st = L_PAGINA and vista = V_CENTRO) else '0';

  with config select orden_config <=
    x"30" when "000" | "001" | "010", x"20" when "011",
    x"28" when "100", x"06" when "101", x"0C" when "110", x"01" when others;

  with pag select coord_elegida <=
    datos_ram( 9 downto  0) when x"0", datos_ram(19 downto 10) when x"1",
    datos_ram(29 downto 20) when x"2", datos_ram(39 downto 30) when x"3",
    datos_ram(49 downto 40) when x"4", datos_ram(59 downto 50) when x"5",
    datos_ram(69 downto 60) when x"6", datos_ram(79 downto 70) when x"7",
    datos_ram(89 downto 80) when x"8", datos_ram(99 downto 90) when others;
  magnitud <= a5(9 downto 0) when coord_elegida(9) = '1' else coord_elegida;

  -- Conversión BCD. Una tabla corrige un dígito por flanco antes del desplazamiento.
  with bcd(3 downto 0) select corrige <=
    x"8" when x"5", x"9" when x"6", x"A" when x"7",
    x"B" when x"8", x"C" when x"9", bcd(3 downto 0) when others;
  with grupo_visto select grupo_u <=
    x"0" when x"A", x"1" when x"B", x"2" when x"C", x"3" when x"D",
    x"4" when x"E", x"5" when x"F", grupo_visto when others;
  with pag select dim_u <=
    x"1" when x"0", x"2" when x"1", x"3" when x"2", x"4" when x"3",
    x"5" when x"4", x"6" when x"5", x"7" when x"6", x"8" when x"7",
    x"9" when x"8", x"0" when others;
  with col select num_t <=
    bcd(39 downto 36) when x"6", bcd(35 downto 32) when x"7",
    bcd(31 downto 28) when x"8", bcd(27 downto 24) when x"9",
    bcd(23 downto 20) when x"A", bcd(19 downto 16) when x"B",
    bcd(15 downto 12) when x"C", bcd(11 downto 8) when x"D",
    bcd(7 downto 4) when x"E", bcd(3 downto 0) when others;

  -- Tabla ASCII de los rótulos. Dirección = vista, fila y columna.
  dir_texto <= vista & fila & col;
  with dir_texto select fijo <=
    x"28" when x"A2",   -- (
    x"29" when x"A9",   -- )
    x"2B" when x"94",   -- +
    x"2D" when x"01",   -- -
    x"2E" when x"2A" | x"2B" | x"2C",   -- .
    x"30" when x"82" | x"83" | x"8B" | x"95" | x"96" | x"97",   -- 0
    x"31" when x"8C",   -- 1
    x"3D" when x"81" | x"8A" | x"92",   -- =
    x"41" when x"21" | x"26" | x"69",   -- A
    x"43" when x"19" | x"20" | x"23",   -- C
    x"44" when x"04" | x"07" | x"28" | x"46" | x"6C" | x"87",   -- D
    x"45" when x"03" | x"08" | x"14" | x"40" | x"47",   -- E
    x"47" when x"60" | x"80",   -- G
    x"49" when x"06" | x"16" | x"18" | x"1A" | x"66" | x"6B" | x"88",   -- I
    x"4B" when x"00",   -- K
    x"4C" when x"12" | x"22" | x"25" | x"6A",   -- L
    x"4D" when x"02" | x"4B" | x"89",   -- M
    x"4E" when x"17" | x"27" | x"67",   -- N
    x"4F" when x"05" | x"1B" | x"29" | x"43" | x"4A" | x"64" | x"6D",   -- O
    x"50" when x"10" | x"63",   -- P
    x"52" when x"41" | x"42" | x"44" | x"49" | x"61",   -- R
    x"53" when x"09" | x"13",   -- S
    x"54" when x"A0",   -- T
    x"55" when x"11" | x"24" | x"62",   -- U
    x"56" when x"68",   -- V
    x"58" when x"90",   -- X
    x"63" when x"A3" | x"A5",   -- c
    x"69" when x"A4",   -- i
    x"6C" when x"A6",   -- l
    x"6F" when x"A7",   -- o
    x"73" when x"A8",   -- s
    x"20" when others;
  caracter <= x"2A" when fila = '0' and col = x"F" and tope_visto = '1' else
              x"31" when fila = '0' and vista = V_CENTRO and col = x"2" and grupo_visto >= x"A" else
              "0011" & grupo_u when fila = '0' and vista = V_CENTRO and col = x"3" else
              x"31" when fila = '0' and vista = V_CENTRO and col = x"B" and pag = x"9" else
              "0011" & dim_u when fila = '0' and vista = V_CENTRO and col = x"C" else
              x"2D" when fila = '1' and vista = V_CENTRO and col = x"4" and signo = '1' else
              "0011" & bcd(11 downto 8) when fila = '1' and vista = V_CENTRO and col = x"5" else
              "0011" & bcd(7 downto 4) when fila = '1' and vista = V_CENTRO and col = x"6" else
              "0011" & bcd(3 downto 0) when fila = '1' and vista = V_CENTRO and col = x"7" else
              "0011" & num_t when fila = '1' and vista = V_TIEMPO and col >= x"6" else fijo;

  process(clk, rst)
  begin
    if rst = '1' then
      st <= L_ENCENDER; retorno <= L_CONFIG;
      vista <= V_INICIO; config <= "000"; col <= x"0"; fila <= '0'; pag <= x"0";
      grupo_visto <= x"0"; fin_visto <= x"1"; tope_visto <= '0';
      cuenta <= (others => '0'); demora <= (others => '0');
      octeto <= x"00"; cable_d <= x"0"; habilita <= '0'; rs <= '0';
      enviar_byte <= '0'; mitad_baja <= '0';
      digito <= x"0"; nbit <= "00000"; ultimo_bit <= "00000";
      bcd <= (others => '0'); bin <= (others => '0'); signo <= '0';
    elsif rising_edge(clk) then
      if cronometrar = '1' then
        if vencio = '1' or (st = L_PAGINA and cambio_vista = '1') then
          cuenta <= (others => '0');
        else
          cuenta <= a5;
        end if;
      end if;

      case st is
        when L_ENCENDER =>
          if vencio = '1' then st <= L_CONFIG; end if;

        when L_CONFIG =>
          -- Tres pulsos 3, un pulso 2 y luego órdenes de dos nibbles.
          cable_d <= orden_config(7 downto 4); octeto <= orden_config; rs <= '0';
          enviar_byte <= config(2); mitad_baja <= '0'; retorno <= L_SIG_CONF;
          case config is
            when "000" => demora <= T_REINTENTO;
            when "001" => demora <= T_REPETICION;
            when "111" => demora <= T_BORRAR;
            when others => demora <= T_ORDEN;
          end case;
          st <= L_PRE;

        when L_SIG_CONF =>
          if config = "111" then st <= L_VISTA;
          else config <= a5(2 downto 0); st <= L_CONFIG; end if;

        when L_VISTA =>
          vista <= vista_nueva; grupo_visto <= sel_grupo;
          fin_visto <= ultima_dimension; tope_visto <= limite; fila <= '0';
          if cambio_vista = '1' then pag <= x"0"; end if;
          if vista_nueva = V_CENTRO or vista_nueva = V_TIEMPO then st <= L_VALOR;
          else st <= L_DIRECCION; end if;

        when L_VALOR =>
          bcd <= (others => '0'); digito <= x"0"; nbit <= "00000";
          if cambio_vista = '1' then
            st <= L_VISTA;
          else
            if vista = V_CENTRO then
              bin <= magnitud & (21 downto 0 => '0');
              signo <= coord_elegida(9); ultimo_bit <= "01001";
            else
              bin <= t_ciclos; signo <= '0'; ultimo_bit <= "11111";
            end if;
            st <= L_AJUSTA;
          end if;

        when L_AJUSTA =>
          bcd <= corrige & bcd(39 downto 4);
          if digito = x"9" then digito <= x"0"; st <= L_DESPLAZA;
          else digito <= a5(3 downto 0); end if;

        when L_DESPLAZA =>
          bcd <= bcd(38 downto 0) & bin(31);
          bin <= bin(30 downto 0) & '0';
          if nbit = ultimo_bit then st <= L_DIRECCION;
          else nbit <= a5(4 downto 0); st <= L_AJUSTA; end if;

        when L_DIRECCION =>
          if fila = '0' then cable_d <= x"8"; octeto <= x"80";
          else cable_d <= x"C"; octeto <= x"C0"; end if;
          rs <= '0'; enviar_byte <= '1'; mitad_baja <= '0';
          col <= x"0"; demora <= T_ORDEN; retorno <= L_CARACTER; st <= L_PRE;

        when L_CARACTER =>
          cable_d <= caracter(7 downto 4); octeto <= caracter; rs <= '1';
          enviar_byte <= '1'; mitad_baja <= '0'; demora <= T_ORDEN;
          retorno <= L_SIG_COL; st <= L_PRE;

        when L_SIG_COL =>
          if col /= x"F" then col <= a5(3 downto 0); st <= L_CARACTER;
          elsif fila = '0' then fila <= '1'; st <= L_DIRECCION;
          else st <= L_PAGINA; end if;

        when L_PAGINA =>
          if cambio_vista = '1' then st <= L_VISTA;
          elsif vista = V_CENTRO and vencio = '1' then st <= L_OTRA_DIM; end if;

        when L_OTRA_DIM =>
          if pag = fin_visto then pag <= x"0";
          else pag <= a5(3 downto 0); end if;
          st <= L_VISTA;

        when L_PRE =>
          if vencio = '1' then habilita <= '1'; st <= L_ALTO; end if;

        when L_ALTO =>
          if vencio = '1' then habilita <= '0'; st <= L_BAJO; end if;

        when L_BAJO =>
          if vencio = '1' then
            if enviar_byte = '1' and mitad_baja = '0' then
              cable_d <= octeto(3 downto 0); mitad_baja <= '1'; st <= L_PRE;
            else
              st <= L_ESPERA;
            end if;
          end if;

        when L_ESPERA =>
          if vencio = '1' then st <= retorno; end if;

        when others =>
          habilita <= '0'; st <= L_ENCENDER;
      end case;
    end if;
  end process;
end Behavioral;
