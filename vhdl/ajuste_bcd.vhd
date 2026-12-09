-- =============================================================================
-- ajuste_bcd.vhd   Paso del algoritmo "doble dabble": si el dígito BCD es 5 o
-- más se le suma 3 antes de desplazar. Escrito como tabla (no es un sumador).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity ajuste_bcd is
  port (
    d : in  std_logic_vector(3 downto 0);
    q : out std_logic_vector(3 downto 0)
  );
end ajuste_bcd;

architecture Behavioral of ajuste_bcd is
begin
  with d select q <=
    "1000" when "0101",
    "1001" when "0110",
    "1010" when "0111",
    "1011" when "1000",
    "1100" when "1001",
    d      when others;
end Behavioral;
