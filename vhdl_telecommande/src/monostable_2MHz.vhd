-------------------------------------------------------------------------------
-- monostable_2MHz
-- Projet 2 : Decodage de signaux infrarouge - bloc Acq_TELECO, fonction 3
--
-- Transforme les impulsions up_in / down_in / valid_in (1 periode) en
-- impulsions de 200 ms. Pendant un maintien de touche, une trame arrive
-- toutes les 108 ms (< 200 ms) : la sortie reste donc a '1' en continu.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity monostable_2MHz is
  generic (
    G_DUREE_200MS : natural := 400_000  -- 200 ms / 500 ns
  );
  port (
    clk       : in  std_logic;
    arazb     : in  std_logic;
    up_in     : in  std_logic;
    down_in   : in  std_logic;
    valid_in  : in  std_logic;
    up_out    : out std_logic;
    down_out  : out std_logic;
    valid_out : out std_logic
  );
end entity monostable_2MHz;

architecture structure of monostable_2MHz is
begin

  mono_up : entity work.mono_1voie
    generic map (G_DUREE => G_DUREE_200MS)
    port map (clk => clk, arazb => arazb, e => up_in, s => up_out);

  mono_down : entity work.mono_1voie
    generic map (G_DUREE => G_DUREE_200MS)
    port map (clk => clk, arazb => arazb, e => down_in, s => down_out);

  mono_valid : entity work.mono_1voie
    generic map (G_DUREE => G_DUREE_200MS)
    port map (clk => clk, arazb => arazb, e => valid_in, s => valid_out);

end architecture structure;
