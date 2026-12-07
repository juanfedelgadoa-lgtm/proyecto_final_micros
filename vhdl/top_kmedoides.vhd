-- =============================================================================
-- top_kmedoides.vhd   Sistema completo para la Spartan-3A/3AN Starter Kit
-- (XC3S700AN o XC3S700A, FGG484, reloj de 50 MHz). Pines en kmedoides.ucf.
--
--   BTN_SOUTH  reset              BTN_NORTH  inicio
--   BTN_EAST   coordenada siguiente en la LCD
--   SW3..SW0   centro que se muestra
--   LED0 final   LED1 hab_ram (cuenta T)   LED2 leer_rom   LED7..4 k
--
-- Bloques: kmedoides (algoritmo), visualizador_lcd (LCD), antirrebote,
-- rom_datos (datos de prueba) y ram_salida (resultados, bus de datos único).
-- La dirección de la RAM la pone el procesador mientras hab_ram = '1' y el
-- visualizador cuando hab_ram = '0'.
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

architecture estructura of top_kmedoides is
  signal rst, inicio, siguiente : std_logic;
  signal pulsos           : std_logic_vector(1 downto 0);
  signal x                : std_logic_vector(13 downto 0);
  signal y                : std_logic_vector(17 downto 0);
  signal leer_rom, hab_ram, we_ram, final : std_logic;
  signal dir_p, dir_v, dir : std_logic_vector(7 downto 0);
  signal datos_ram        : std_logic_vector(9 downto 0);
  signal t_ciclos         : std_logic_vector(26 downto 0);
  signal num_k, num_d     : std_logic_vector(3 downto 0);
begin

  rst <= BTN_SOUTH;

  botones : entity work.antirrebote
    port map (clk => CLK_50MHZ, botones(0) => BTN_NORTH, botones(1) => BTN_EAST, pulsos => pulsos);
  inicio    <= pulsos(0);
  siguiente <= pulsos(1);

  rom : entity work.rom_datos
    port map (clk => CLK_50MHZ, leer => leer_rom, x => x, y => y);

  procesador : entity work.kmedoides
    port map (clk => CLK_50MHZ, rst => rst, inicio => inicio,
              x => x, leer_rom => leer_rom, y => y,
              dir_ram => dir_p, hab_ram => hab_ram, we_ram => we_ram, datos_ram => datos_ram,
              final => final, t_ciclos => t_ciclos, num_k => num_k, num_d => num_d);

  dir <= dir_p when hab_ram = '1' else dir_v;

  ram : entity work.ram_salida
    port map (c => CLK_50MHZ, hab => hab_ram, we => we_ram, dir => dir, datos => datos_ram);

  pantalla : entity work.visualizador_lcd
    port map (clk => CLK_50MHZ, rst => rst, siguiente => siguiente, grupo => SW,
              num_d => num_d, t_ciclos => t_ciclos, dato => datos_ram, dir => dir_v,
              lcd_e => LCD_E, lcd_rs => LCD_RS, lcd_rw => LCD_RW, lcd_db => LCD_DB);

  LED <= num_k & '0' & leer_rom & hab_ram & final;     -- LED7..4 = k leído de la ROM

end estructura;
