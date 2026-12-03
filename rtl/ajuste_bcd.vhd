-- =============================================================================
-- ajuste_bcd.vhd
-- Corrección de un dígito BCD para el método de desplazamiento y suma de 3:
-- si el dígito es 5..9 se le suma 3; si no, pasa igual. Es una tabla de 16
-- entradas (lógica combinacional), sin sumador.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity ajuste_bcd is
  port (
    d : in  std_logic_vector(3 downto 0);
    a : out std_logic_vector(3 downto 0)
  );
end entity ajuste_bcd;

architecture rtl of ajuste_bcd is
begin
  with d select a <=
    "1000" when "0101",
    "1001" when "0110",
    "1010" when "0111",
    "1011" when "1000",
    "1100" when "1001",
    d      when others;
end architecture rtl;
