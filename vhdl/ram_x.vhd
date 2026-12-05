-- =============================================================================
-- ram_x.vhd   Memoria X: coordenadas de los puntos (16384 x 10).
-- Dirección = punto(10) & coordenada(4). RAM bipuerto con el modelo de clase:
--   puerto A: escritura síncrona y lectura; puerto B: solo lectura.
-- La lectura también es síncrona: el dato se guarda en el flanco y sale en el
-- ciclo siguiente. Es la plantilla de XST para bloques RAMB16 (10 bloques de
-- 16K x 1) y no gasta slices.
-- Nota: no se registra la dirección (otra plantilla posible) porque las dos
-- direcciones comparten la coordenada r; XST uniría esos registros y armaría
-- el puerto B con LUT.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity ram_x is
  port (
    c      : in  std_logic;
    we     : in  std_logic;
    data   : in  std_logic_vector(9 downto 0);
    add_a  : in  std_logic_vector(13 downto 0);
    add_b  : in  std_logic_vector(13 downto 0);
    q_a    : out std_logic_vector(9 downto 0);
    q_b    : out std_logic_vector(9 downto 0)
  );
end ram_x;

architecture modelo of ram_x is
  type ram_type is array (0 to 16383) of std_logic_vector(9 downto 0);
  signal ram_blk : ram_type;
begin
  process (c)
  begin
    if c'event and c = '1' then
      if we = '1' then
        ram_blk(conv_integer(add_a)) <= data;
      end if;
      q_a <= ram_blk(conv_integer(add_a));
      q_b <= ram_blk(conv_integer(add_b));
    end if;
  end process;
end modelo;
