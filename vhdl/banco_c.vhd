-- =============================================================================
-- banco_c.vhd   Banco C: índice del medoide de cada grupo (16 x 10).
-- Es el modelo de RAM de clase tal cual: escritura síncrona y lectura
-- asíncrona (como el banco de registros), porque C[h] forma la dirección de X
-- en el mismo ciclo. Es pequeña: ISE la arma con LUTs (RAM distribuida).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity banco_c is
  port (
    c      : in  std_logic;
    data   : in  std_logic_vector(9 downto 0);
    wr_add : in  std_logic_vector(3 downto 0);
    rd_add : in  std_logic_vector(3 downto 0);
    we     : in  std_logic;
    q      : out std_logic_vector(9 downto 0)
  );
end banco_c;

architecture modelo of banco_c is
  type ram_type is array (0 to 15) of std_logic_vector(9 downto 0);
  signal ram_blk : ram_type;
begin
  process (c)
  begin
    if c'event and c = '1' then
      if we = '1' then
        ram_blk(conv_integer(wr_add)) <= data;
      end if;
    end if;
  end process;
  q <= ram_blk(conv_integer(rd_add));
end modelo;
