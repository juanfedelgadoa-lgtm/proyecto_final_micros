-- =============================================================================
-- bcd_secuencial.vhd
-- Conversión binario (32 bits) -> BCD (10 dígitos) por desplazamiento y
-- corrección (double dabble), un bit por ciclo: 32 ciclos por conversión.
-- La corrección "+3 si el dígito es >= 5" se implementa como tabla, de modo
-- que el bloque no usa sumadores. Periférico de la LCD (fuera del procesador).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity bcd_secuencial is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    inicio  : in  std_logic;                        -- pulso: captura bin
    bin     : in  std_logic_vector(31 downto 0);
    bcd     : out std_logic_vector(39 downto 0);    -- dígito i en [4i+3 : 4i]
    listo   : out std_logic                         -- un ciclo al terminar
  );
end entity bcd_secuencial;

architecture rtl of bcd_secuencial is

  signal sr      : std_logic_vector(31 downto 0) := (others => '0');
  signal acum    : std_logic_vector(39 downto 0) := (others => '0');
  signal marca   : std_logic_vector(31 downto 0) := (others => '0');  -- bit que recorre 32 posiciones
  constant CERO32 : std_logic_vector(31 downto 0) := (others => '0');
  signal corr    : std_logic_vector(39 downto 0);
  signal listo_i : std_logic := '0';

  function ajuste (d : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    case d is
      when "0101" => return "1000";
      when "0110" => return "1001";
      when "0111" => return "1010";
      when "1000" => return "1011";
      when "1001" => return "1100";
      when others => return d;
    end case;
  end function;

begin

  g_corr : for i in 0 to 9 generate
    corr(4*i+3 downto 4*i) <= ajuste(acum(4*i+3 downto 4*i));
  end generate;

  process (clk)
  begin
    if rising_edge(clk) then
      listo_i <= '0';
      if rst = '1' then
        marca <= (others => '0');
      elsif marca = CERO32 then
        if inicio = '1' then
          sr    <= bin;
          acum  <= (others => '0');
          marca <= (31 => '1', others => '0');
        end if;
      else
        acum  <= corr(38 downto 0) & sr(31);
        sr    <= sr(30 downto 0) & '0';
        marca <= '0' & marca(31 downto 1);
        if marca(0) = '1' then
          listo_i <= '1';
        end if;
      end if;
    end if;
  end process;

  bcd   <= acum;
  listo <= listo_i;

end architecture rtl;
