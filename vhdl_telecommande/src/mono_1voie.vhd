-------------------------------------------------------------------------------
-- mono_1voie
-- Monostable redeclenchable : sortie a '1' pendant G_DUREE periodes apres la
-- derniere impulsion d'entree. Utilise 3 fois dans monostable_2MHz.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mono_1voie is
  generic (
    G_DUREE : natural := 400_000        -- 200 ms a 2 MHz
  );
  port (
    clk   : in  std_logic;
    arazb : in  std_logic;
    e     : in  std_logic;
    s     : out std_logic
  );
end entity mono_1voie;

architecture rtl of mono_1voie is
  signal cpt : natural range 0 to G_DUREE;
begin

  process (clk, arazb)
  begin
    if arazb = '0' then
      cpt <= 0;
    elsif rising_edge(clk) then
      if e = '1' then
        cpt <= G_DUREE;                 -- (re)declenchement
      elsif cpt /= 0 then
        cpt <= cpt - 1;
      end if;
    end if;
  end process;

  s <= '1' when cpt /= 0 else '0';

end architecture rtl;
