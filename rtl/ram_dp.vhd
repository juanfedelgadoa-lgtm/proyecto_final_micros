-- =============================================================================
-- ram_dp.vhd
-- RAM bipuerto con lectura síncrona (se infiere como bloque M9K/RAMB).
--   Puerto A: escritura y lectura.  Puerto B: solo lectura.
--   Las direcciones se registran en el flanco; el dato sale en el ciclo
--   siguiente. En el puerto A, una lectura en el mismo flanco de una
--   escritura devuelve el dato anterior.
-- Se usa para X (16384 x 10), G (1024 x 4) y L (1024 x 10).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ram_dp is
  generic (
    W_DIR : natural := 10;
    W_DAT : natural := 10
  );
  port (
    clk    : in  std_logic;
    we_a   : in  std_logic;
    dir_a  : in  std_logic_vector(W_DIR-1 downto 0);
    din_a  : in  std_logic_vector(W_DAT-1 downto 0);
    dout_a : out std_logic_vector(W_DAT-1 downto 0);
    dir_b  : in  std_logic_vector(W_DIR-1 downto 0);
    dout_b : out std_logic_vector(W_DAT-1 downto 0)
  );
end entity ram_dp;

architecture rtl of ram_dp is
  type t_mem is array (natural range 0 to 2**W_DIR - 1) of std_logic_vector(W_DAT-1 downto 0);
  signal mem : t_mem := (others => (others => '0'));
begin

  -- Puerto A (plantilla "True Dual-Port RAM, single clock" de Quartus;
  -- solo este proceso escribe, por eso basta una señal y no una variable compartida)
  puerto_a : process (clk)
  begin
    if rising_edge(clk) then
      if we_a = '1' then
        mem(to_integer(unsigned(dir_a))) <= din_a;
      end if;
      dout_a <= mem(to_integer(unsigned(dir_a)));
    end if;
  end process;

  -- Puerto B: solo lectura
  puerto_b : process (clk)
  begin
    if rising_edge(clk) then
      dout_b <= mem(to_integer(unsigned(dir_b)));
    end if;
  end process;

end architecture rtl;
