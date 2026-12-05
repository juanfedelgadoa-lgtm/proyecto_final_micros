library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity ram_tabla is
  port (
    clk, we : in std_logic;
    wr_add, rd_add : in grupo_t;
    dato : in indice_t;
    q : out indice_t
  );
end ram_tabla;

architecture rtl of ram_tabla is
  type memoria_t is array (0 to 15) of indice_t;
  signal ram_blk : memoria_t;
  attribute ram_style : string;
  attribute ram_style of ram_blk : signal is "distributed";
begin
  -- Forma de RAM_memory de clase: escritura al flanco y lectura asíncrona.
  process(clk)
  begin
    if rising_edge(clk) then
      if we = '1' then ram_blk(conv_integer(wr_add)) <= dato; end if;
    end if;
  end process;
  q <= ram_blk(conv_integer(rd_add));
end rtl;
