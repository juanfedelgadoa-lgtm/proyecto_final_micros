-- =============================================================================
-- tb_kmedoides.vhd   Banco de pruebas del procesador con la RAM de salida.
--   * La ROM se carga de <CARPETA>/<CASO>.rom; ROM_SINC = '1' la modela
--     síncrona (como un bloque RAMB16) y '0' combinacional.
--   * Al subir final se lee la RAM de salida por el mismo bus (hab_ram = '0')
--     y se compara con <CARPETA>/<CASO>.esp (modelo de Python).
--   * Comprueba: T = ciclos con hab_ram = '1'; el conteo empieza con
--     leer_rom = '1' y termina justo después de una escritura; k*D
--     escrituras; T congelado después de final; k y D decodificados.
--   * REPETIR = true lanza una segunda ejecución sin reset (mismo T).
--   * Agrega "caso m D k T estado" a <CARPETA>/resultados.txt.
-- (No se sintetiza: aquí sí se usan variables, integer y numeric_std.)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_kmedoides is
  generic (
    CASO       : string    := "tablero";
    CARPETA    : string    := "casos";
    REPETIR    : boolean   := false;
    ROM_SINC   : std_logic := '1';
    MAX_CICLOS : natural   := 100000000
  );
end tb_kmedoides;

architecture tb of tb_kmedoides is

  constant PER : time := 20 ns;

  type t_rom is array (0 to 16383) of std_logic_vector(14 downto 0);

  impure function cargar (nombre : string) return t_rom is
    file f       : text open read_mode is nombre;
    variable l   : line;
    variable w   : bit_vector(14 downto 0);
    variable mem : t_rom := (others => (others => '0'));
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

  constant ROM : t_rom := cargar(CARPETA & "/" & CASO & ".rom");

  signal clk, rst, inicio : std_logic := '0';
  signal fin_sim          : boolean := false;
  signal x                : std_logic_vector(13 downto 0);
  signal leer_rom         : std_logic;
  signal y, y_s           : std_logic_vector(14 downto 0) := (others => '0');
  signal dir_p, dir_tb, dir : std_logic_vector(7 downto 0) := (others => '0');
  signal hab_ram, we_ram  : std_logic;
  signal datos_ram        : std_logic_vector(9 downto 0);
  signal final            : std_logic;
  signal t_ciclos         : std_logic_vector(26 downto 0);
  signal num_k, num_d     : std_logic_vector(3 downto 0);

  signal escrituras : natural := 0;
  signal ciclos_hab : natural := 0;
  signal hab_ant, we_ant : std_logic := '0';
  signal leer_mal, fin_mal : boolean := false;

begin

  clk <= not clk after PER / 2 when not fin_sim else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      if leer_rom = '1' then
        y_s <= ROM(to_integer(unsigned(x)));
      end if;
    end if;
  end process;
  y <= y_s when ROM_SINC = '1' else ROM(to_integer(unsigned(x)));

  dut : entity work.kmedoides
    port map (clk => clk, rst => rst, inicio => inicio, x => x, leer_rom => leer_rom, y => y,
              dir_ram => dir_p, hab_ram => hab_ram, we_ram => we_ram, datos_ram => datos_ram,
              final => final, t_ciclos => t_ciclos, num_k => num_k, num_d => num_d);

  dir <= dir_p when hab_ram = '1' else dir_tb;
  ram : entity work.ram_salida
    port map (c => clk, hab => hab_ram, we => we_ram, dir => dir, datos => datos_ram);

  -- vigilancia del contador T y de las escrituras
  process (clk)
  begin
    if rising_edge(clk) then
      hab_ant <= hab_ram;
      we_ant  <= we_ram;
      if inicio = '1' then
        ciclos_hab <= 0;  escrituras <= 0;  leer_mal <= false;  fin_mal <= false;
      else
        if hab_ram = '1' then
          ciclos_hab <= ciclos_hab + 1;
        end if;
        if hab_ram = '1' and we_ram = '1' then
          escrituras <= escrituras + 1;
        end if;
        if hab_ram = '1' and hab_ant = '0' and leer_rom /= '1' then
          leer_mal <= true;
        end if;
        if hab_ram = '0' and hab_ant = '1' and we_ant /= '1' then
          fin_mal <= true;
        end if;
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
    variable t1      : std_logic_vector(26 downto 0);
    variable pasadas : natural;

    procedure esperar (n : natural) is
    begin
      for c in 1 to n loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    procedure falla (s : string) is
    begin
      report CASO & ": " & s severity error;
      errores := errores + 1;
    end procedure;

  begin
    rst <= '1';
    esperar(3);
    rst <= '0';
    esperar(2);
    if REPETIR then pasadas := 2; else pasadas := 1; end if;

    for pasada in 1 to pasadas loop
      inicio <= '1';
      esperar(1);
      inicio <= '0';
      esperar(2);
      ciclos := 0;
      while final /= '1' and ciclos < MAX_CICLOS loop
        esperar(1);
        ciclos := ciclos + 1;
      end loop;
      if final /= '1' then
        falla("no terminó en " & integer'image(MAX_CICLOS) & " ciclos");
        exit;
      end if;

      t1 := t_ciclos;
      esperar(4);
      if t_ciclos /= t1 then falla("T sigue contando después de final"); end if;
      if hab_ram /= '0' then falla("hab_ram sigue en 1 después de final"); end if;
      if to_integer(unsigned(t_ciclos)) /= ciclos_hab then
        falla("T = " & integer'image(to_integer(unsigned(t_ciclos))) &
              " pero hab_ram estuvo en 1 " & integer'image(ciclos_hab) & " ciclos");
      end if;
      if leer_mal then falla("el conteo empezó sin leer_rom = 1"); end if;
      if fin_mal then falla("hab_ram bajó sin que el último ciclo fuera una escritura"); end if;

      file_open(fe, CARPETA & "/" & CASO & ".esp", read_mode);
      readline(fe, l);
      read(l, k); read(l, d); read(l, m);
      if to_integer(unsigned(num_k)) /= k or to_integer(unsigned(num_d)) /= d then
        falla("cabecera mal decodificada");
      end if;
      if escrituras /= k * d then
        falla("se esperaban " & integer'image(k * d) & " escrituras, hubo " &
              integer'image(escrituras));
      end if;
      for jj in 0 to k - 1 loop
        readline(fe, l);
        for r in 1 to d loop
          dir_tb <= std_logic_vector(to_unsigned(jj * 16 + r, 8));
          esperar(2);
          read(l, v);
          if to_integer(signed(datos_ram)) /= v then
            falla("centro " & integer'image(jj) & " coordenada " & integer'image(r) & " = " &
                  integer'image(to_integer(signed(datos_ram))) & ", esperado " & integer'image(v));
          end if;
        end loop;
      end loop;
      file_close(fe);

      if pasada = 1 then
        t1 := t_ciclos;
      elsif t_ciclos /= t1 then
        falla("la segunda ejecución dio otro T");
      end if;
    end loop;

    file_open(fr, CARPETA & "/resultados.txt", append_mode);
    write(l, CASO & " " & integer'image(m) & " " & integer'image(d) & " " & integer'image(k) &
          " " & integer'image(to_integer(unsigned(t_ciclos))));
    if errores = 0 then write(l, string'(" OK")); else write(l, string'(" FALLA")); end if;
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

end tb;
