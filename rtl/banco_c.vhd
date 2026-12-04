-- =============================================================================
-- banco_c.vhd
-- Banco de registros C: índice del medoide de cada grupo (16 x 10 bits).
-- Modelado como el banco de registros de clase: una escritura síncrona y dos
-- lecturas asíncronas (combinacionales), porque la dirección de X se forma con
-- C[h] o C[j] en el mismo ciclo.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity banco_c is
  port (
    clk  : in  std_logic;
    we   : in  std_logic;
    dir_w: in  std_logic_vector(3 downto 0);
    din  : in  std_logic_vector(9 downto 0);
    dir_1: in  std_logic_vector(3 downto 0);
    q_1  : out std_logic_vector(9 downto 0);
    dir_2: in  std_logic_vector(3 downto 0);
    q_2  : out std_logic_vector(9 downto 0)
  );
end entity banco_c;

architecture rtl of banco_c is
  type t_banco is array (0 to 15) of std_logic_vector(9 downto 0);
  signal regs : t_banco := (others => (others => '0'));
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        regs(to_integer(unsigned(dir_w))) <= din;
      end if;
    end if;
  end process;
  q_1 <= regs(to_integer(unsigned(dir_1)));
  q_2 <= regs(to_integer(unsigned(dir_2)));
end architecture rtl;
