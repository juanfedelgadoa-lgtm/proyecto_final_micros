library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.km_tipos.all;

entity ram_x8 is
  port (
    clk, we : in std_logic;
    a, b : in std_logic_vector(12 downto 0);
    dato : in coord_t;
    qa, qb : out coord_t
  );
end ram_x8;

architecture rtl of ram_x8 is
  type memoria_t is array (0 to 8191) of coord_t;
  signal ram_blk : memoria_t;
  attribute ram_style : string;
  attribute ram_style of ram_blk : signal is "block";
begin
  -- Escritura en el puerto A durante la carga. Dos lecturas en el cálculo.
  process(clk)
  begin
    if rising_edge(clk) then
      if we = '1' then ram_blk(conv_integer(a)) <= dato; end if;
      qa <= ram_blk(conv_integer(a));
    end if;
  end process;

  process(clk)
  begin
    if rising_edge(clk) then
      qb <= ram_blk(conv_integer(b));
    end if;
  end process;
end rtl;
