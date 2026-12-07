-- =============================================================================
-- antirrebote.vhd   Antirrebote de dos pulsadores (inicio y siguiente).
-- Un contador libre de 19 bits marca un muestreo cada 2^19 ciclos (10,5 ms a
-- 50 MHz). Cada botón se muestrea dos veces seguidas; el pulso de salida dura
-- un ciclo y sale cuando el botón pasa de suelto a presionado.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity antirrebote is
  port (
    clk     : in  std_logic;
    botones : in  std_logic_vector(1 downto 0);
    pulsos  : out std_logic_vector(1 downto 0)
  );
end antirrebote;

architecture Behavioral of antirrebote is
  signal cuenta     : std_logic_vector(18 downto 0) := (others => '0');
  signal m1, m2, m3 : std_logic_vector(1 downto 0) := "00";
begin
  process (clk)
  begin
    if clk'event and clk = '1' then
      cuenta <= cuenta + 1;
      if cuenta = "1111111111111111111" then     -- un muestreo cada 10,5 ms
        m1 <= botones;
        m2 <= m1;
      end if;
      m3 <= m2;
    end if;
  end process;
  pulsos <= m2 and not m3;                        -- flanco de subida, un ciclo
end Behavioral;
