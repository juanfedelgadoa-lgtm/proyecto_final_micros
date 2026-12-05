-- =============================================================================
-- ram_l.vhd   Memoria L: lista de los miembros del grupo en curso (1024 x 10).
-- RAM bipuerto, mismo modelo que X:
--   puerto A: escritura de la lista y lectura del candidato L[u];
--   puerto B: lectura del miembro L[t].
-- Direcciones de lectura registradas -> bloque RAMB16.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity ram_l is
  port (
    c      : in  std_logic;
    we     : in  std_logic;
    data   : in  std_logic_vector(9 downto 0);
    add_a  : in  std_logic_vector(9 downto 0);
    add_b  : in  std_logic_vector(9 downto 0);
    q_a    : out std_logic_vector(9 downto 0);
    q_b    : out std_logic_vector(9 downto 0)
  );
end ram_l;

architecture modelo of ram_l is
  type ram_type is array (0 to 1023) of std_logic_vector(9 downto 0);
  signal ram_blk : ram_type;
  signal reg_a, reg_b : std_logic_vector(9 downto 0);
begin
  process (c)
  begin
    if c'event and c = '1' then
      if we = '1' then
        ram_blk(conv_integer(add_a)) <= data;
      end if;
      reg_a <= add_a;
      reg_b <= add_b;
    end if;
  end process;
  q_a <= ram_blk(conv_integer(reg_a));
  q_b <= ram_blk(conv_integer(reg_b));
end modelo;
