-- =============================================================================
-- ram_g.vhd   Memoria G: grupo (etiqueta) de cada punto (1024 x 4).
-- Modelo de RAM de clase (data, wr_add, rd_add, we, q) con la dirección de
-- lectura registrada -> bloque RAMB16.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity ram_g is
  port (
    c      : in  std_logic;
    data   : in  std_logic_vector(3 downto 0);
    wr_add : in  std_logic_vector(9 downto 0);
    rd_add : in  std_logic_vector(9 downto 0);
    we     : in  std_logic;
    q      : out std_logic_vector(3 downto 0)
  );
end ram_g;

architecture modelo of ram_g is
  type ram_type is array (0 to 1023) of std_logic_vector(3 downto 0);
  signal ram_blk : ram_type;
  signal reg_rd  : std_logic_vector(9 downto 0);
begin
  process (c)
  begin
    if c'event and c = '1' then
      if we = '1' then
        ram_blk(conv_integer(wr_add)) <= data;
      end if;
      reg_rd <= rd_add;
    end if;
  end process;
  q <= ram_blk(conv_integer(reg_rd));
end modelo;
