-- =============================================================================
-- ram_salida.vhd   RAM de resultados (256 x 10), un bus de datos bidireccional
-- y un bus de direcciones (guía del proyecto).
--   Dirección = centro j (4) & coordenada r (4), r = 1..D.
--   Cada palabra es una coordenada de 10 bits en complemento a 2 (como la ROM).
--   hab = '1' (habilitador general de escritura): el procesador conduce el bus;
--             con we = '1' se escribe la posición dir en el flanco.
--   hab = '0': la RAM conduce el bus con el contenido de dir (dirección
--             registrada: el dato sale un ciclo después) -> bloque RAMB16.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity ram_salida is
  port (
    c     : in    std_logic;
    hab   : in    std_logic;
    we    : in    std_logic;
    dir   : in    std_logic_vector(7 downto 0);
    datos : inout std_logic_vector(9 downto 0)
  );
end ram_salida;

architecture modelo of ram_salida is
  type ram_type is array (0 to 255) of std_logic_vector(9 downto 0);
  signal ram_blk : ram_type;
  signal reg_rd  : std_logic_vector(7 downto 0);
begin
  process (c)
  begin
    if c'event and c = '1' then
      if hab = '1' and we = '1' then
        ram_blk(conv_integer(dir)) <= datos;
      end if;
      reg_rd <= dir;
    end if;
  end process;
  datos <= ram_blk(conv_integer(reg_rd)) when hab = '0' else (others => 'Z');
end modelo;
