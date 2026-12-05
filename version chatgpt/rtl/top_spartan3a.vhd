library ieee;
use ieee.std_logic_1164.all;
use work.km_tipos.all;

entity top_spartan3a is
  port (
    CLK_50MHZ, BTN_SOUTH, BTN_EAST, BTN_NORTH : in std_logic;
    SW : in grupo_t;
    LED : out std_logic_vector(7 downto 0);
    LCD_DB : out std_logic_vector(7 downto 0);
    LCD_E, LCD_RS, LCD_RW : out std_logic
  );
end top_spartan3a;

architecture Structural of top_spartan3a is
  -- 1=entrada estable al arrancar para mantener el reinicio durante dos flancos.
  signal reset_meta, reset_sync : std_logic := '1';
  signal inicio_meta, inicio, tiempo_meta, mostrar_t : std_logic := '0';
  signal sw_meta, sel : grupo_t := x"0";
  signal x : dirrom_t;
  signal y : palabra_t;
  signal leer, hab, fin, fallo, tope, valido : std_logic;
  signal dim : grupo_t;
  signal datos : centro_t;
  signal t : ciclos_t;
  signal nibble : std_logic_vector(3 downto 0);
  attribute ASYNC_REG : string;
  attribute ASYNC_REG of reset_meta, reset_sync, inicio_meta, inicio,
                        tiempo_meta, mostrar_t, sw_meta, sel : signal is "TRUE";
begin
  process(CLK_50MHZ)
  begin
    if rising_edge(CLK_50MHZ) then
      reset_meta <= BTN_SOUTH; reset_sync <= reset_meta;
      inicio_meta <= BTN_EAST; inicio <= inicio_meta;
      tiempo_meta <= BTN_NORTH; mostrar_t <= tiempo_meta;
      sw_meta <= SW; sel <= sw_meta;
    end if;
  end process;

  programa: entity work.rom_km
    port map (clk => CLK_50MHZ, x => x, leer => leer, y => y);

  algoritmo: entity work.asm_k_medoides
    generic map (ROM_SINCRONA => '1')
    port map (
      clk => CLK_50MHZ, rst => reset_sync, inicio => inicio, y => y,
      d_menos1 => x"1", x => x, leer_rom => leer, sel_grupo => sel,
      hab_ram => hab, pulso_ram => open, final => fin, error_rom => fallo,
      limite => tope, dir_ram => open, datos_ram => datos, consulta_valida => valido,
      ultima_dimension => dim, t_ciclos => t
    );

  pantalla: entity work.visualizador_lcd
    port map (
      clk => CLK_50MHZ, rst => reset_sync, calculando => hab, final => fin,
      error_rom => fallo, limite => tope, consulta_valida => valido,
      mostrar_t => mostrar_t, sel_grupo => sel, ultima_dimension => dim,
      datos_ram => datos, t_ciclos => t, lcd_d => nibble, lcd_e => LCD_E, lcd_rs => LCD_RS
    );

  LCD_DB <= nibble & "1111";
  LCD_RW <= '0';
  LED <= "0000" & tope & fallo & fin & hab;
end Structural;
