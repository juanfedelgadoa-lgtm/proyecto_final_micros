-- =============================================================================
-- tb_k_medoides.vhd
-- Banco de pruebas del procesador con la RAM de salida real.
--   * La ROM se modela leyendo sim/casos/<CASO>.rom (lectura síncrona).
--   * Al activarse Final se consulta cada posición de la RAM por el mismo bus
--     y se compara con sim/casos/<CASO>.esp (salida del modelo de Python).
--   * También comprueba: k pulsos de escritura en las direcciones 0..k-1,
--     Hab_RAM en 0 y T congelado después de Final, k-1 y D-1 decodificados.
--   * Con REPETIR = true se lanza una segunda ejecución sin reset y se exige
--     el mismo resultado y el mismo T.
--   * Agrega una línea a <CARPETA>/resultados.txt: caso m D k T estado.
-- (El banco de pruebas no se sintetiza; puede usar variables e integer.)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_k_medoides is
  generic (
    CASO       : string  := "tablero";
    CARPETA    : string  := "casos";
    REPETIR    : boolean := false;
    ROM_SINC   : std_logic := '1';      -- '0': ROM combinacional
    MAX_CICLOS : natural := 60000000
  );
end entity tb_k_medoides;

architecture tb of tb_k_medoides is

  constant PER : time := 20 ns;   -- 50 MHz

  type t_mem_rom is array (0 to 16383) of std_logic_vector(17 downto 0);

  impure function cargar_rom (nombre : string) return t_mem_rom is
    file f       : text open read_mode is nombre;
    variable l   : line;
    variable w   : bit_vector(17 downto 0);
    variable mem : t_mem_rom := (others => (others => '0'));
    variable i   : natural := 0;
  begin
    while not endfile(f) loop
      readline(f, l);
      read(l, w);
      mem(i) := to_stdlogicvector(w);
      i := i + 1;
    end loop;
    return mem;
  end function;

  constant ROM : t_mem_rom := cargar_rom(CARPETA & "/" & CASO & ".rom");

  signal clk       : std_logic := '0';
  signal fin_sim   : boolean := false;
  signal rst       : std_logic := '1';
  signal inicio    : std_logic := '0';
  signal x         : std_logic_vector(13 downto 0);
  signal leer_rom  : std_logic;
  signal y_s       : std_logic_vector(17 downto 0) := (others => '0');
  signal y         : std_logic_vector(17 downto 0);
  signal dir_ram   : std_logic_vector(3 downto 0);
  signal hab_ram   : std_logic;
  signal pulso_ram : std_logic;
  signal datos_ram : std_logic_vector(99 downto 0);
  signal sel_grupo : std_logic_vector(3 downto 0) := (others => '0');
  signal final     : std_logic;
  signal t_ciclos  : std_logic_vector(31 downto 0);
  signal k_menos1  : std_logic_vector(3 downto 0);
  signal d_menos1  : std_logic_vector(3 downto 0);

  signal pulsos     : natural := 0;
  signal dir_mala   : boolean := false;
  -- control independiente del contador T: ciclos con Hab_RAM = 1 desde Inicio
  signal ciclos_hab : natural := 0;
  signal hab_ant    : std_logic := '0';
  signal leer_mal   : boolean := false;   -- Leer_ROM no sube en el primer ciclo contado
  signal pulso_mal  : boolean := false;   -- Hab_RAM baja sin que el último ciclo fuera un pulso
  signal pulso_ant  : std_logic := '0';

begin

  clk <= not clk after PER / 2 when not fin_sim else '0';

  -- ROM de prueba (síncrona, como un bloque M9K)
  process (clk)
  begin
    if rising_edge(clk) then
      if leer_rom = '1' then
        y_s <= ROM(to_integer(unsigned(x)));
      end if;
    end if;
  end process;
  y <= y_s when ROM_SINC = '1' else ROM(to_integer(unsigned(x)));

  dut : entity work.k_medoides
    generic map (ROM_SINCRONA => ROM_SINC)
    port map (clk => clk, rst => rst, inicio => inicio,
              x => x, leer_rom => leer_rom, y => y,
              dir_ram => dir_ram, hab_ram => hab_ram, pulso_ram => pulso_ram,
              datos_ram => datos_ram, sel_grupo => sel_grupo, final => final,
              t_ciclos => t_ciclos, k_menos1 => k_menos1, d_menos1 => d_menos1);

  ram : entity work.ram_salida
    port map (clk => clk, hab => hab_ram, pulso => pulso_ram, dir => dir_ram, datos => datos_ram);

  -- vigila el contador: T debe igualar los ciclos con Hab_RAM = 1; el conteo
  -- empieza con Leer_ROM y termina con el último Pulso_RAM
  process (clk)
  begin
    if rising_edge(clk) then
      hab_ant   <= hab_ram;
      pulso_ant <= pulso_ram;
      if inicio = '1' then
        ciclos_hab <= 0;
        leer_mal   <= false;
        pulso_mal  <= false;
      else
        if hab_ram = '1' then
          ciclos_hab <= ciclos_hab + 1;
        end if;
        if hab_ram = '1' and hab_ant = '0' and leer_rom /= '1' then
          leer_mal <= true;
        end if;
        if hab_ram = '0' and hab_ant = '1' and pulso_ant /= '1' then
          pulso_mal <= true;
        end if;
      end if;
    end if;
  end process;

  -- vigila los pulsos de escritura: deben ir a 0, 1, ..., k-1 en orden
  process (clk)
  begin
    if rising_edge(clk) then
      if inicio = '1' then
        pulsos <= 0;
      elsif pulso_ram = '1' and hab_ram = '1' then
        if to_integer(unsigned(dir_ram)) /= pulsos then
          dir_mala <= true;
        end if;
        pulsos <= pulsos + 1;
      end if;
    end if;
  end process;

  estimulo : process
    file fe          : text;
    file fr          : text;
    variable l       : line;
    variable k, d, m : integer;
    variable v       : integer;
    variable errores : natural := 0;
    variable ciclos  : natural;
    variable t1      : std_logic_vector(31 downto 0);
    variable coord   : std_logic_vector(9 downto 0);
    variable pasadas : natural;

    procedure esperar_ciclos (n : natural) is
    begin
      for c in 1 to n loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

  begin
    rst <= '1';
    esperar_ciclos(4);
    rst <= '0';
    esperar_ciclos(2);

    if REPETIR then pasadas := 2; else pasadas := 1; end if;

    for pasada in 1 to pasadas loop
      -- pulso de Inicio
      inicio <= '1';
      esperar_ciclos(1);
      inicio <= '0';
      esperar_ciclos(2);   -- en la repetición, Final tarda un flanco en bajar

      ciclos := 0;
      while final /= '1' and ciclos < MAX_CICLOS loop
        esperar_ciclos(1);
        ciclos := ciclos + 1;
      end loop;
      if final /= '1' then
        report CASO & ": no terminó en " & integer'image(MAX_CICLOS) & " ciclos" severity error;
        errores := errores + 1;
        exit;
      end if;

      -- T congelado y bus liberado
      t1 := t_ciclos;
      esperar_ciclos(5);
      if t_ciclos /= t1 then
        report CASO & ": T sigue contando después de Final" severity error;
        errores := errores + 1;
      end if;
      if hab_ram /= '0' then
        report CASO & ": Hab_RAM sigue en 1 después de Final" severity error;
        errores := errores + 1;
      end if;
      if to_integer(unsigned(t_ciclos)) /= ciclos_hab then
        report CASO & ": T = " & integer'image(to_integer(unsigned(t_ciclos))) &
               " pero Hab_RAM estuvo en 1 durante " & integer'image(ciclos_hab) & " ciclos"
          severity error;
        errores := errores + 1;
      end if;
      if leer_mal then
        report CASO & ": el conteo empezó sin Leer_ROM = 1" severity error;
        errores := errores + 1;
      end if;
      if pulso_mal then
        report CASO & ": Hab_RAM bajó sin que el último ciclo fuera una escritura" severity error;
        errores := errores + 1;
      end if;

      -- comparar con el resultado del modelo de referencia
      file_open(fe, CARPETA & "/" & CASO & ".esp", read_mode);
      readline(fe, l);
      read(l, k); read(l, d); read(l, m);
      if to_integer(unsigned(k_menos1)) /= k - 1 or to_integer(unsigned(d_menos1)) /= d - 1 then
        report CASO & ": cabecera mal decodificada" severity error;
        errores := errores + 1;
      end if;
      if pulsos /= k or dir_mala then
        report CASO & ": se esperaban " & integer'image(k) & " escrituras en orden, hubo " &
               integer'image(pulsos) severity error;
        errores := errores + 1;
      end if;
      for j in 0 to k - 1 loop
        sel_grupo <= std_logic_vector(to_unsigned(j, 4));
        esperar_ciclos(3);
        readline(fe, l);
        for r in 0 to 9 loop
          coord := datos_ram(10*r + 9 downto 10*r);
          if r < d then
            read(l, v);
            if to_integer(signed(coord)) /= v then
              report CASO & ": centro " & integer'image(j) & " coordenada " & integer'image(r) &
                     " = " & integer'image(to_integer(signed(coord))) &
                     ", esperado " & integer'image(v) severity error;
              errores := errores + 1;
            end if;
          elsif to_integer(unsigned(coord)) /= 0 then
            report CASO & ": centro " & integer'image(j) & " coordenada sobrante no nula"
              severity error;
            errores := errores + 1;
          end if;
        end loop;
      end loop;
      file_close(fe);

      if pasada = 1 then
        t1 := t_ciclos;
      elsif t_ciclos /= t1 then
        report CASO & ": la segunda ejecución dio otro T" severity error;
        errores := errores + 1;
      end if;
    end loop;

    -- registro de resultados
    file_open(fr, CARPETA & "/resultados.txt", append_mode);
    write(l, CASO);
    write(l, string'(" "));
    write(l, m);
    write(l, string'(" "));
    write(l, d);
    write(l, string'(" "));
    write(l, k);
    write(l, string'(" "));
    write(l, to_integer(unsigned(t_ciclos)));
    if errores = 0 then
      write(l, string'(" OK"));
    else
      write(l, string'(" FALLA"));
    end if;
    writeline(fr, l);
    file_close(fr);

    if errores = 0 then
      report CASO & ": OK, T = " & integer'image(to_integer(unsigned(t_ciclos))) & " ciclos";
    else
      report CASO & ": " & integer'image(errores) & " errores" severity error;
    end if;
    fin_sim <= true;
    wait;
  end process;

end architecture tb;
