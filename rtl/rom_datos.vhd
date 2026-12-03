-- =============================================================================
-- rom_datos.vhd
-- ROM de prueba con lectura síncrona (se infiere en bloques M9K). Su
-- contenido está en rom_contenido_pkg.vhd, generado por
-- modelo/generar_rom_vhdl.py.
--   Palabra 0: [17:14] k-1, [13:10] D-1, [9:0] m-1
--   Palabras 1..m*D: coordenadas de 10 bits en complemento a 2 en [9:0]
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.kmed_pkg.all;
use work.rom_contenido_pkg.all;

entity rom_datos is
  port (
    clk  : in  std_logic;
    leer : in  std_logic;
    dir  : in  std_logic_vector(W_DIRROM-1 downto 0);
    dato : out std_logic_vector(W_ROM-1 downto 0)
  );
end entity rom_datos;

architecture rtl of rom_datos is
  signal q : std_logic_vector(W_ROM-1 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if leer = '1' then
        q <= ROM_CONTENIDO(to_integer(unsigned(dir(ROM_W_DIR-1 downto 0))));
      end if;
    end if;
  end process;
  dato <= q;
end architecture rtl;
