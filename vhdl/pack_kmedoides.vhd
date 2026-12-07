-- =============================================================================
-- pack_kmedoides.vhd   Componentes del proyecto (como pack_cnand y pack_sum de
-- clase). Cada arquitectura que instancia un bloque hace
-- "use work.pack_kmedoides.all;".
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

package pack_kmedoides is

  -- memorias del procesador
  component ram_x
    port (c     : in  std_logic;
          we    : in  std_logic;
          data  : in  std_logic_vector(9 downto 0);
          add_a : in  std_logic_vector(13 downto 0);
          add_b : in  std_logic_vector(13 downto 0);
          q_a   : out std_logic_vector(9 downto 0);
          q_b   : out std_logic_vector(9 downto 0));
  end component;

  component ram_g
    port (c      : in  std_logic;
          data   : in  std_logic_vector(3 downto 0);
          wr_add : in  std_logic_vector(9 downto 0);
          rd_add : in  std_logic_vector(9 downto 0);
          we     : in  std_logic;
          q      : out std_logic_vector(3 downto 0));
  end component;

  component ram_l
    port (c     : in  std_logic;
          we    : in  std_logic;
          data  : in  std_logic_vector(9 downto 0);
          add_a : in  std_logic_vector(9 downto 0);
          add_b : in  std_logic_vector(9 downto 0);
          q_a   : out std_logic_vector(9 downto 0);
          q_b   : out std_logic_vector(9 downto 0));
  end component;

  component banco_c
    port (c      : in  std_logic;
          data   : in  std_logic_vector(9 downto 0);
          wr_add : in  std_logic_vector(3 downto 0);
          rd_add : in  std_logic_vector(3 downto 0);
          we     : in  std_logic;
          q      : out std_logic_vector(9 downto 0));
  end component;

  -- bloques del sistema
  component kmedoides
    port (clk       : in    std_logic;
          rst       : in    std_logic;
          inicio    : in    std_logic;
          x         : out   std_logic_vector(13 downto 0);
          leer_rom  : out   std_logic;
          y         : in    std_logic_vector(17 downto 0);
          dir_ram   : out   std_logic_vector(7 downto 0);
          hab_ram   : out   std_logic;
          we_ram    : out   std_logic;
          datos_ram : inout std_logic_vector(9 downto 0);
          final     : out   std_logic;
          t_ciclos  : out   std_logic_vector(26 downto 0);
          num_k     : out   std_logic_vector(3 downto 0);
          num_d     : out   std_logic_vector(3 downto 0));
  end component;

  component ram_salida
    port (c     : in    std_logic;
          hab   : in    std_logic;
          we    : in    std_logic;
          dir   : in    std_logic_vector(7 downto 0);
          datos : inout std_logic_vector(9 downto 0));
  end component;

  component rom_datos
    port (clk  : in  std_logic;
          leer : in  std_logic;
          x    : in  std_logic_vector(13 downto 0);
          y    : out std_logic_vector(17 downto 0));
  end component;

  component visualizador_lcd
    port (clk       : in  std_logic;
          rst       : in  std_logic;
          siguiente : in  std_logic;
          grupo     : in  std_logic_vector(3 downto 0);
          num_d     : in  std_logic_vector(3 downto 0);
          t_ciclos  : in  std_logic_vector(26 downto 0);
          dato      : in  std_logic_vector(9 downto 0);
          dir       : out std_logic_vector(7 downto 0);
          lcd_e     : out std_logic;
          lcd_rs    : out std_logic;
          lcd_rw    : out std_logic;
          lcd_db    : out std_logic_vector(7 downto 0));
  end component;

  component ajuste_bcd
    port (d : in  std_logic_vector(3 downto 0);
          q : out std_logic_vector(3 downto 0));
  end component;

  component antirrebote
    port (clk     : in  std_logic;
          botones : in  std_logic_vector(1 downto 0);
          pulsos  : out std_logic_vector(1 downto 0));
  end component;

end pack_kmedoides;
