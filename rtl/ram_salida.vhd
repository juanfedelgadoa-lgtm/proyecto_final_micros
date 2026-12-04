-- =============================================================================
-- ram_salida.vhd
-- RAM de resultados: l = k posiciones (hasta 16), una por centro, con un solo
-- bus de datos bidireccional y un bus de direcciones (guía del proyecto).
--   * Palabra de 100 bits: coordenada r en los bits [10r+9 : 10r], en
--     complemento a 2 (misma codificación que la ROM). Coordenadas r >= D = 0.
--   * hab = '1' (habilitador general de escritura): el procesador conduce el
--     bus y cada pulso escribe la posición dir en el flanco de subida.
--   * hab = '0': la RAM conduce el bus con el contenido de dir (lectura
--     síncrona, un ciclo de latencia). Solo se lee cuando ya hay respuesta.
-- Dentro de la FPGA el bus de tres estados se convierte en multiplexores
-- (Quartus y XST lo hacen automáticamente).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ram_salida is
  port (
    clk   : in    std_logic;
    hab   : in    std_logic;
    pulso : in    std_logic;
    dir   : in    std_logic_vector(3 downto 0);
    datos : inout std_logic_vector(99 downto 0)
  );
end entity ram_salida;

architecture rtl of ram_salida is
  type t_mem is array (0 to 15) of std_logic_vector(99 downto 0);
  signal mem : t_mem := (others => (others => '0'));
  signal q   : std_logic_vector(99 downto 0) := (others => '0');
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if hab = '1' and pulso = '1' then
        mem(to_integer(unsigned(dir))) <= datos;
      end if;
      q <= mem(to_integer(unsigned(dir)));
    end if;
  end process;

  datos <= q when hab = '0' else (others => 'Z');

end architecture rtl;
