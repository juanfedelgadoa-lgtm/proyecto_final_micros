-- =============================================================================
-- kmed_pkg.vhd
-- Subtipos y constantes compartidos por el procesador K-medoides.
--
-- Reglas de codificación del proyecto (se cumplen en todo rtl/):
--   * Solo se declaran señales, puertos, genéricos y constantes de tipo
--     std_logic o std_logic_vector (o arreglos de std_logic_vector para las
--     memorias). No hay variables, ni integer, ni tipos enumerados.
--   * Los estados de las FSM se codifican con constantes std_logic_vector.
--   * No hay funciones, procedimientos ni ciclos for: todo es registros,
--     multiplexores, comparadores, sumadores y memorias.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

package kmed_pkg is

  -- Anchos de los datos (subtipos de std_logic_vector)
  subtype t_coord   is std_logic_vector(9 downto 0);   -- coordenada con signo
  subtype t_dif     is std_logic_vector(10 downto 0);  -- diferencia con signo
  subtype t_idx     is std_logic_vector(9 downto 0);   -- índice de punto 0..1023
  subtype t_grp     is std_logic_vector(3 downto 0);   -- índice de grupo 0..14
  subtype t_dim     is std_logic_vector(3 downto 0);   -- índice de coordenada 0..9
  subtype t_dirx    is std_logic_vector(13 downto 0);  -- dirección de X = índice & r
  subtype t_suma    is std_logic_vector(23 downto 0);  -- costo máx. 1023*10230 = 10 465 290
  subtype t_tiempo  is std_logic_vector(31 downto 0);  -- contador de ciclos T
  subtype t_ronda   is std_logic_vector(7 downto 0);   -- contador de rondas
  subtype t_centro  is std_logic_vector(99 downto 0);  -- palabra de la RAM de salida
  subtype t_rom     is std_logic_vector(17 downto 0);  -- palabra de la ROM
  subtype t_dirrom  is std_logic_vector(13 downto 0);  -- 1 + 1024*10 = 10 241 palabras

  -- Cabecera (palabra 0 de la ROM):  [17:14] k-1 | [13:10] D-1 | [9:0] m-1

  -- Tope de rondas: se sale después de la ronda número 255 (valor 254 + 1)
  constant RONDA_ULTIMA : t_ronda := "11111110";

  -- Banco de registros C (índice del medoide de cada grupo)
  type t_banco_c is array (0 to 15) of t_idx;

end package kmed_pkg;
