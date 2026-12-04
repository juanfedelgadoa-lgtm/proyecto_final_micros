-- =============================================================================
-- top_de2_115.vhd
-- Sistema completo en la tarjeta Terasic DE2-115 (Cyclone IV EP4CE115F29C7).
--
--   KEY[0]   reset (activo en bajo)
--   KEY[1]   Inicio (un pulso por pulsación)
--   SW[3:0]  posición de la RAM de salida (grupo) que se muestra
--   SW[6:4]  página de coordenadas: la LCD muestra x(2p) y x(2p+1)
--   LCD      línea 1: centro y dos coordenadas; línea 2: T en ciclos
--   HEX7..0  T en hexadecimal
--   LEDG[0]  Final    LEDG[1] Hab_RAM    LEDG[2] Leer_ROM
--   LEDR     reflejo de los switches
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity top_de2_115 is
  generic (
    -- tiempos de la LCD en ciclos del reloj de 50 MHz (ver lcd_hd44780.vhd)
    LCD_T_ENC    : std_logic_vector(23 downto 0) := x"0F4240";   -- 20 ms
    LCD_T_PULSO  : std_logic_vector(23 downto 0) := x"000032";   -- 1 us
    LCD_T_ORDEN  : std_logic_vector(23 downto 0) := x"0009C4";   -- 50 us
    LCD_T_BORRAR : std_logic_vector(23 downto 0) := x"0186A0"    -- 2 ms
  );
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(3 downto 0);
    SW       : in  std_logic_vector(17 downto 0);
    LEDG     : out std_logic_vector(8 downto 0);
    LEDR     : out std_logic_vector(17 downto 0);
    HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7 : out std_logic_vector(6 downto 0);
    LCD_DATA : out std_logic_vector(7 downto 0);
    LCD_EN   : out std_logic;
    LCD_RS   : out std_logic;
    LCD_RW   : out std_logic;
    LCD_ON   : out std_logic;
    LCD_BLON : out std_logic
  );
end entity top_de2_115;

architecture estructural of top_de2_115 is

  signal key_s1, key_s2 : std_logic_vector(3 downto 0) := (others => '1');
  signal sw_s1, sw_s2   : std_logic_vector(17 downto 0) := (others => '0');
  signal key1_ant       : std_logic := '1';
  signal rst, inicio    : std_logic := '0';

  signal x         : std_logic_vector(13 downto 0);
  signal leer_rom  : std_logic;
  signal y         : std_logic_vector(17 downto 0);
  signal dir_ram   : std_logic_vector(3 downto 0);
  signal hab_ram   : std_logic;
  signal pulso_ram : std_logic;
  signal datos_ram : std_logic_vector(99 downto 0);
  signal final     : std_logic;
  signal t_ciclos  : std_logic_vector(31 downto 0);
  signal k_menos1  : std_logic_vector(3 downto 0);
  signal d_menos1  : std_logic_vector(3 downto 0);
  signal idx       : std_logic_vector(4 downto 0);
  signal codigo    : std_logic_vector(7 downto 0);

begin

  -- sincronización de entradas asíncronas y pulso de Inicio
  process (CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      key_s1   <= KEY;
      key_s2   <= key_s1;
      sw_s1    <= SW;
      sw_s2    <= sw_s1;
      key1_ant <= key_s2(1);
      rst      <= not key_s2(0);
      inicio   <= key1_ant and not key_s2(1);        -- flanco de bajada de KEY[1]
    end if;
  end process;

  rom : entity work.rom_datos
    port map (clk => CLOCK_50, leer => leer_rom, x => x, y => y);

  proc : entity work.k_medoides
    port map (clk => CLOCK_50, rst => rst, inicio => inicio,
              x => x, leer_rom => leer_rom, y => y,
              dir_ram => dir_ram, hab_ram => hab_ram, pulso_ram => pulso_ram,
              datos_ram => datos_ram, sel_grupo => sw_s2(3 downto 0), final => final,
              t_ciclos => t_ciclos, k_menos1 => k_menos1, d_menos1 => d_menos1);

  ram : entity work.ram_salida
    port map (clk => CLOCK_50, hab => hab_ram, pulso => pulso_ram,
              dir => dir_ram, datos => datos_ram);

  pres : entity work.presentacion
    port map (clk => CLOCK_50, rst => rst,
              sel_grupo => sw_s2(3 downto 0), pagina => sw_s2(6 downto 4),
              k_menos1 => k_menos1, d_menos1 => d_menos1, t_ciclos => t_ciclos,
              centro => datos_ram, idx => idx, codigo => codigo);

  lcd : entity work.lcd_hd44780
    generic map (T_ENC => LCD_T_ENC, T_PULSO => LCD_T_PULSO,
                 T_ORDEN => LCD_T_ORDEN, T_BORRAR => LCD_T_BORRAR)
    port map (clk => CLOCK_50, rst => rst, idx => idx, codigo => codigo,
              lcd_data => LCD_DATA, lcd_en => LCD_EN, lcd_rs => LCD_RS, lcd_rw => LCD_RW);

  LCD_ON   <= '1';
  LCD_BLON <= '1';

  h0 : entity work.hex7seg port map (hex => t_ciclos( 3 downto  0), seg => HEX0);
  h1 : entity work.hex7seg port map (hex => t_ciclos( 7 downto  4), seg => HEX1);
  h2 : entity work.hex7seg port map (hex => t_ciclos(11 downto  8), seg => HEX2);
  h3 : entity work.hex7seg port map (hex => t_ciclos(15 downto 12), seg => HEX3);
  h4 : entity work.hex7seg port map (hex => t_ciclos(19 downto 16), seg => HEX4);
  h5 : entity work.hex7seg port map (hex => t_ciclos(23 downto 20), seg => HEX5);
  h6 : entity work.hex7seg port map (hex => t_ciclos(27 downto 24), seg => HEX6);
  h7 : entity work.hex7seg port map (hex => t_ciclos(31 downto 28), seg => HEX7);

  LEDG <= "000000" & leer_rom & hab_ram & final;
  LEDR <= sw_s2;

end architecture estructural;
