-- =============================================================================
-- kmed_pkg.vhd
-- Constantes de ancho y tipos compartidos por el procesador K-medoides.
--
-- Regla de estilo del curso: todas las señales y puertos son std_logic o
-- std_logic_vector; no se declaran variables ni señales integer. Las
-- constantes de ancho de este paquete solo se usan en tiempo de elaboración.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

package kmed_pkg is

  -- Anchos de los datos
  constant W_COORD : natural := 10;   -- coordenada con signo (complemento a 2)
  constant W_IDX   : natural := 10;   -- índice de punto: 0..1023
  constant W_GRP   : natural := 4;    -- índice de grupo: 0..14
  constant W_DIM   : natural := 4;    -- índice de coordenada: 0..9
  constant W_DIRX  : natural := W_IDX + W_DIM;  -- dirección de X = índice & r
  constant W_SUMA  : natural := 24;   -- costo máximo 1023*10230 = 10 465 290
  constant W_T     : natural := 32;   -- contador de ciclos T
  constant W_RONDA : natural := 8;    -- contador de rondas (tope de seguridad)
  constant D_MAX   : natural := 10;   -- dimensiones máximas
  constant W_CENTRO: natural := D_MAX * W_COORD;  -- palabra de la RAM de salida

  -- Interfaz con la ROM
  constant W_ROM    : natural := 18;  -- ancho de palabra de la ROM
  constant W_DIRROM : natural := 14;  -- 1 + 1024*10 = 10 241 palabras

  -- Cabecera (palabra 0 de la ROM): k-1 | D-1 | m-1
  constant CAB_K_ALTO : natural := 17;
  constant CAB_K_BAJO : natural := 14;
  constant CAB_D_ALTO : natural := 13;
  constant CAB_D_BAJO : natural := 10;
  constant CAB_M_ALTO : natural := 9;
  constant CAB_M_BAJO : natural := 0;

  -- Banco de registros C (índice del medoide de cada grupo)
  type t_banco_c is array (0 to 15) of std_logic_vector(W_IDX-1 downto 0);

end package kmed_pkg;
