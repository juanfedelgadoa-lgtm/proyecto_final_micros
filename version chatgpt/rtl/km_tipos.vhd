library ieee;
use ieee.std_logic_1164.all;

package km_tipos is
  subtype grupo_t    is std_logic_vector(3 downto 0);
  subtype indice_t   is std_logic_vector(9 downto 0);
  subtype enlace_t   is std_logic_vector(10 downto 0);
  subtype coord_t    is std_logic_vector(9 downto 0);
  subtype centro_t   is std_logic_vector(99 downto 0);
  subtype coste_t    is std_logic_vector(23 downto 0);
  subtype dirrom_t   is std_logic_vector(13 downto 0);
  subtype palabra_t  is std_logic_vector(10 downto 0);
  subtype ciclos_t   is std_logic_vector(31 downto 0);
  subtype espera_t   is std_logic_vector(25 downto 0);
end km_tipos;
