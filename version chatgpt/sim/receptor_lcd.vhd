library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

-- Instrumento de prueba. Reconstruye comandos y caracteres desde E, RS y DB7:4.
entity receptor_lcd is
  generic (MEDIR_TIEMPOS : boolean := false);
  port (
    rst, e, rs : in std_logic;
    d : in std_logic_vector(3 downto 0);
    fila1, fila2 : out string(1 to 16);
    cuadro : out std_logic
  );
end receptor_lcd;

architecture banco of receptor_lcd is
  type nibbles_t is array(0 to 3) of std_logic_vector(3 downto 0);
  type ordenes_t is array(0 to 3) of std_logic_vector(7 downto 0);
  constant ENTRADA : nibbles_t := (x"3", x"3", x"3", x"2");
  constant ORDENES : ordenes_t := (x"28", x"06", x"0C", x"01");
  signal pulsos, orden : natural range 0 to 4 := 0;
  signal pos : natural range 1 to 17 := 1;
  signal bajo, rs_alto, segunda, escrito : std_logic := '0';
  signal alto : std_logic_vector(3 downto 0);
  signal primero_e, ultimo_e, arranque : time := 0 ns;
  signal espera_min : time := 0 ns;
begin
  cuadro <= escrito;

  process
  begin
    wait until falling_edge(rst);
    arranque <= now;
  end process;

  process(rst, e)
  begin
    if rst = '1' then
      pulsos <= 0; orden <= 0; pos <= 1; segunda <= '0';
      bajo <= '0'; escrito <= '0'; ultimo_e <= 0 ns; espera_min <= 0 ns;
      fila1 <= (others => ' '); fila2 <= (others => ' ');
    elsif rising_edge(e) then
      primero_e <= now;
      if MEDIR_TIEMPOS then
        assert d'last_event >= 40 ns and rs'last_event >= 40 ns
          report "Setup de datos de LCD" severity failure;
      end if;
    elsif falling_edge(e) then
      if MEDIR_TIEMPOS then
        assert now - primero_e >= 1 us report "Pulso E corto" severity failure;
        assert now - ultimo_e >= espera_min report "Separacion entre pulsos" severity failure;
      end if;
      if pulsos < 4 then
        assert rs = '0' and d = ENTRADA(pulsos)
          report "Secuencia de entrada a 4 bits incorrecta" severity failure;
        if MEDIR_TIEMPOS and pulsos = 0 then
          assert now - arranque >= 50 ms report "Espera de arranque" severity failure;
        end if;
        case pulsos is
          when 0 => espera_min <= 5 ms;
          when 1 => espera_min <= 150 us;
          when others => espera_min <= 60 us;
        end case;
        pulsos <= pulsos + 1;
      elsif bajo = '0' then
        alto <= d; rs_alto <= rs; bajo <= '1';
        espera_min <= 1 us;
      else
        assert rs = rs_alto report "RS cambio dentro del byte" severity failure;
        bajo <= '0';
        espera_min <= 60 us;
        if orden < 4 then
          assert rs = '0' and (alto & d) = ORDENES(orden)
            report "Ordenes de inicializacion incorrectas" severity failure;
          orden <= orden + 1;
          if orden = 3 then espera_min <= 2 ms; end if;
        elsif rs = '0' then
          assert (alto & d) = x"80" or (alto & d) = x"C0"
            report "Direccion DDRAM inesperada" severity failure;
          if alto = x"8" then segunda <= '0';
          else segunda <= '1'; end if;
          pos <= 1;
        else
          assert pos <= 16 report "Mas de 16 caracteres por fila" severity failure;
          if segunda = '0' then
            fila1(pos) <= character'val(conv_integer(alto & d));
          else
            fila2(pos) <= character'val(conv_integer(alto & d));
            if pos = 16 then escrito <= not escrito; end if;
          end if;
          pos <= pos + 1;
        end if;
      end if;
      ultimo_e <= now;
    end if;
  end process;
end banco;
