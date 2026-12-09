-- =============================================================================
-- top_kmedoides.vhd   Sistema completo para la Spartan-3A/3AN Starter Kit
-- (XC3S700AN o XC3S700A, FGG484, reloj de 50 MHz). Pines en kmedoides.ucf.
--
--   BTN_SOUTH  reset              BTN_NORTH  inicio
--   BTN_EAST   coordenada siguiente en la LCD
--   SW3..SW0   centro que se muestra
--   LED0 final   LED1 hab_ram (cuenta T)   LED2 leer_rom   LED7..4 k
--
-- Bloques: kmedoides, visualizador_lcd, antirrebote, ram_salida (bus único) y la
-- ROM del profesor, rom_kmedoides (combinacional, x de 8 bits y sin habilitador:
-- leer_rom solo va al LED2). La RAM la direcciona el procesador con hab_ram = '1'
-- y el visualizador con hab_ram = '0'. Otra ROM: cambiar su componente y "rom :".
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity top_kmedoides is
  port (
    CLK_50MHZ : in  std_logic;
    BTN_SOUTH : in  std_logic;
    BTN_NORTH : in  std_logic;
    BTN_EAST  : in  std_logic;
    SW        : in  std_logic_vector(3 downto 0);
    LED       : out std_logic_vector(7 downto 0);
    LCD_E     : out std_logic;
    LCD_RS    : out std_logic;
    LCD_RW    : out std_logic;
    LCD_DB    : out std_logic_vector(7 downto 0)
  );
end top_kmedoides;

architecture estructural of top_kmedoides is
  signal rst, inicio, siguiente : std_logic;
  signal pulsos           : std_logic_vector(1 downto 0);
  signal x                : std_logic_vector(13 downto 0);
  signal y                : std_logic_vector(14 downto 0);
  signal leer_rom, hab_ram, we_ram, final : std_logic;
  signal dir_p, dir_v, dir : std_logic_vector(7 downto 0);
  signal datos_ram        : std_logic_vector(9 downto 0);
  signal t_ciclos         : std_logic_vector(26 downto 0);
  signal num_k, num_d     : std_logic_vector(3 downto 0);

  -- componentes (declarados en la arquitectura, como en test_FSM_canonica de clase)
  component antirrebote
    port (clk     : in  std_logic;
          botones : in  std_logic_vector(1 downto 0);
          pulsos  : out std_logic_vector(1 downto 0));
  end component;

  -- ROM del profesor: combinacional, sin reloj ni habilitador
  component rom_kmedoides
    port (x : in  std_logic_vector(7 downto 0);
          y : out std_logic_vector(14 downto 0));
  end component;
  -- (rom_datos, la ROM de prueba «separados», tiene además clk y leer)

  component kmedoides
    port (clk       : in    std_logic;
          rst       : in    std_logic;
          inicio    : in    std_logic;
          x         : out   std_logic_vector(13 downto 0);
          leer_rom  : out   std_logic;
          y         : in    std_logic_vector(14 downto 0);
          dir_ram   : out   std_logic_vector(7 downto 0);
          hab_ram   : out   std_logic;
          we_ram    : out   std_logic;
          datos_ram : inout std_logic_vector(9 downto 0);
          final     : out   std_logic;
          t_ciclos  : out   std_logic_vector(26 downto 0);
          num_k     : out   std_logic_vector(3 downto 0);
          num_d     : out   std_logic_vector(3 downto 0));
  end component;

  component ram_salida
    port (c     : in    std_logic;
          hab   : in    std_logic;
          we    : in    std_logic;
          dir   : in    std_logic_vector(7 downto 0);
          datos : inout std_logic_vector(9 downto 0));
  end component;

  component visualizador_lcd
    port (clk       : in  std_logic;
          rst       : in  std_logic;
          siguiente : in  std_logic;
          grupo     : in  std_logic_vector(3 downto 0);
          num_d     : in  std_logic_vector(3 downto 0);
          t_ciclos  : in  std_logic_vector(26 downto 0);
          dato      : in  std_logic_vector(9 downto 0);
          dir       : out std_logic_vector(7 downto 0);
          lcd_e     : out std_logic;
          lcd_rs    : out std_logic;
          lcd_rw    : out std_logic;
          lcd_db    : out std_logic_vector(7 downto 0));
  end component;

begin

  rst <= BTN_SOUTH;

  botones : antirrebote
    port map (clk => CLK_50MHZ, botones(0) => BTN_NORTH, botones(1) => BTN_EAST, pulsos => pulsos);
  inicio    <= pulsos(0);
  siguiente <= pulsos(1);

  rom : rom_kmedoides
    port map (x => x(7 downto 0), y => y);      -- la ROM usa los 8 bits bajos de x

  procesador : kmedoides
    port map (clk => CLK_50MHZ, rst => rst, inicio => inicio,
              x => x, leer_rom => leer_rom, y => y,
              dir_ram => dir_p, hab_ram => hab_ram, we_ram => we_ram, datos_ram => datos_ram,
              final => final, t_ciclos => t_ciclos, num_k => num_k, num_d => num_d);

  dir <= dir_p when hab_ram = '1' else dir_v;

  ram : ram_salida
    port map (c => CLK_50MHZ, hab => hab_ram, we => we_ram, dir => dir, datos => datos_ram);

  pantalla : visualizador_lcd
    port map (clk => CLK_50MHZ, rst => rst, siguiente => siguiente, grupo => SW,
              num_d => num_d, t_ciclos => t_ciclos, dato => datos_ram, dir => dir_v,
              lcd_e => LCD_E, lcd_rs => LCD_RS, lcd_rw => LCD_RW, lcd_db => LCD_DB);

  LED <= num_k & '0' & leer_rom & hab_ram & final;     -- LED7..4 = k leído de la ROM

end estructural;
