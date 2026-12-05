library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity ram_enlaces is
  port (
    clk, we, en : in std_logic;
    wr_add, rd_add : in indice_t;
    dato : in std_logic_vector(14 downto 0);
    q : out std_logic_vector(14 downto 0)
  );
end ram_enlaces;

architecture rtl of ram_enlaces is
  type memoria_t is array (0 to 1023) of std_logic_vector(14 downto 0);
  signal ram_blk : memoria_t;
  attribute ram_style : string;
  attribute ram_style of ram_blk : signal is "block";
begin
  -- Una palabra por punto: etiqueta de grupo y enlace al siguiente miembro.
  process(clk)
  begin
    if rising_edge(clk) then
      if we = '1' then ram_blk(conv_integer(wr_add)) <= dato; end if;
      if en = '1' then q <= ram_blk(conv_integer(rd_add)); end if;
    end if;
  end process;
end rtl;
