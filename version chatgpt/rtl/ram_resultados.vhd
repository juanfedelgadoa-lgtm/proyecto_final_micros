library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity ram_resultados is
  port (
    clk, we : in std_logic;
    dir : in grupo_t;
    dato : in centro_t;
    q : out centro_t
  );
end ram_resultados;

architecture rtl of ram_resultados is
  type memoria_t is array (0 to 15) of centro_t;
  signal ram_blk : memoria_t;
  attribute ram_style : string;
  attribute ram_style of ram_blk : signal is "distributed";
begin
  -- Puerto único de dirección. Se escribe durante Hab_RAM.
  process(clk)
  begin
    if rising_edge(clk) then
      if we = '1' then ram_blk(conv_integer(dir)) <= dato; end if;
    end if;
  end process;
  q <= ram_blk(conv_integer(dir));
end rtl;
