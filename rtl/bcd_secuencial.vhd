-- =============================================================================
-- bcd_secuencial.vhd
-- Conversión binario (32 bits) -> BCD (10 dígitos) por desplazamiento y
-- corrección (double dabble), un bit por ciclo: 32 ciclos por conversión.
-- Cada dígito se corrige con una instancia de ajuste_bcd (tabla, sin sumador).
-- Un bit "marca" recorre un registro de 32 bits y señala el fin, de modo que
-- tampoco hace falta un contador. Periférico de la LCD (fuera del procesador).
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

  constant CERO32 : std_logic_vector(31 downto 0) := (others => '0');
  signal sr      : std_logic_vector(31 downto 0) := (others => '0');
  signal acum    : std_logic_vector(39 downto 0) := (others => '0');
  signal marca   : std_logic_vector(31 downto 0) := (others => '0');
  signal corr    : std_logic_vector(39 downto 0);
  signal listo_i : std_logic := '0';

begin

  -- corrección de los 10 dígitos (lógica combinacional)
  aj0 : entity work.ajuste_bcd port map (d => acum(3 downto 0), a => corr(3 downto 0));
  aj1 : entity work.ajuste_bcd port map (d => acum(7 downto 4), a => corr(7 downto 4));
  aj2 : entity work.ajuste_bcd port map (d => acum(11 downto 8), a => corr(11 downto 8));
  aj3 : entity work.ajuste_bcd port map (d => acum(15 downto 12), a => corr(15 downto 12));
  aj4 : entity work.ajuste_bcd port map (d => acum(19 downto 16), a => corr(19 downto 16));
  aj5 : entity work.ajuste_bcd port map (d => acum(23 downto 20), a => corr(23 downto 20));
  aj6 : entity work.ajuste_bcd port map (d => acum(27 downto 24), a => corr(27 downto 24));
  aj7 : entity work.ajuste_bcd port map (d => acum(31 downto 28), a => corr(31 downto 28));
  aj8 : entity work.ajuste_bcd port map (d => acum(35 downto 32), a => corr(35 downto 32));
  aj9 : entity work.ajuste_bcd port map (d => acum(39 downto 36), a => corr(39 downto 36));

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
          marca <= "10000000000000000000000000000000";
        end if;
      else
        acum  <= corr(38 downto 0) & sr(31);        -- corrige y desplaza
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
