-- =============================================================================
-- ram_lc.vhd
-- Memoria L: 1 024 x 34, lista del grupo en curso. Cada palabra guarda
-- {índice del punto (33:24), costo acumulado (23:0)}.
-- RAM bipuerto con lectura síncrona (se infiere como bloque de RAM: M9K en
-- Cyclone IV, RAMB16 en Spartan-3E/6).
--   Puerto A: escritura y lectura.  Puerto B: solo lectura.
--   La dirección se registra en el flanco; el dato sale en el ciclo siguiente.
--   Lectura y escritura en el mismo flanco del puerto A: devuelve el dato anterior.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ram_lc is
  port (
    clk    : in  std_logic;
    we_a   : in  std_logic;
    dir_a  : in  std_logic_vector(9 downto 0);
    din_a  : in  std_logic_vector(33 downto 0);
    dout_a : out std_logic_vector(33 downto 0);
    dir_b  : in  std_logic_vector(9 downto 0);
    dout_b : out std_logic_vector(33 downto 0)
  );
end entity ram_lc;

architecture rtl of ram_lc is
  type t_mem is array (0 to 1023) of std_logic_vector(33 downto 0);
  signal mem : t_mem := (others => (others => '0'));
begin

  -- Puerto A: un solo proceso escribe la memoria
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
