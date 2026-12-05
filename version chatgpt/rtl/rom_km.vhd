library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity rom_km is
  port (clk, leer : in std_logic; x : in dirrom_t; y : out palabra_t);
end rom_km;

architecture rtl of rom_km is
  signal cabecera_alta : std_logic;
  type memoria_0_t is array (15 downto 0) of coord_t;
  constant BANCO_0 : memoria_0_t := (
    0 => "0100000101",
    3 => "0000000010",
    5 => "0000000100",
    7 => "0000000101",
    9 => "0000000110",
    others => (others => '0'));
  signal dato_0 : coord_t;
  signal seleccionado_0 : std_logic;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if leer = '1' then
        cabecera_alta <= '0';
        if x(13 downto 4) = "0000000000" then
          dato_0 <= BANCO_0(conv_integer(x(3 downto 0)));
          seleccionado_0 <= '1';
        else
          seleccionado_0 <= '0';
        end if;
      end if;
    end if;
  end process;

  y(10) <= cabecera_alta;
  y(9 downto 0) <= dato_0 when seleccionado_0 = '1' else
                  (others => '0');
end rtl;
