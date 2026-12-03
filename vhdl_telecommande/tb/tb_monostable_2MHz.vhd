-------------------------------------------------------------------------------
-- tb_monostable_2MHz
-- Testbench auto-verifiant du monostable.
-- 200 ms reduites a 200 periodes, et la periode de repetition de la
-- telecommande (108 ms) reduite a 108 periodes (meme rapport).
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_monostable_2MHz is
end entity tb_monostable_2MHz;

architecture sim of tb_monostable_2MHz is

  constant T_CLK : time    := 500 ns;
  constant N_200 : natural := 200;   -- "200 ms"
  constant N_REP : natural := 108;   -- "108 ms"

  signal clk, arazb : std_logic := '0';
  signal up_in, down_in, valid_in    : std_logic := '0';
  signal up_out, down_out, valid_out : std_logic;
  signal fin : boolean := false;

begin

  clk <= not clk after T_CLK / 2 when not fin;

  dut : entity work.monostable_2MHz
    generic map (G_DUREE_200MS => N_200)
    port map (clk => clk, arazb => arazb, up_in => up_in, down_in => down_in,
              valid_in => valid_in, up_out => up_out, down_out => down_out,
              valid_out => valid_out);

  p_stimuli : process

    procedure attendre(n : natural) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    procedure impulsion(signal s : out std_logic) is
    begin
      wait until falling_edge(clk);
      s <= '1';
      wait until falling_edge(clk);
      s <= '0';
    end procedure;

    -- mesure combien de periodes la sortie reste a '1'
    procedure mesure(signal s : in std_logic; attendu : natural; msg : string) is
      variable n : natural := 0;
    begin
      while s = '1' loop
        n := n + 1;
        wait until falling_edge(clk);
      end loop;
      assert n = attendu
        report "ERREUR " & msg & " : duree = " & integer'image(n)
               & " periodes au lieu de " & integer'image(attendu)
        severity error;
    end procedure;

  begin
    report "Test 0 : reset";
    arazb <= '0';
    attendre(5);
    assert up_out = '0' and down_out = '0' and valid_out = '0'
      report "ERREUR reset" severity error;
    arazb <= '1';
    attendre(5);

    report "Test 1 : une impulsion up_in -> up_out a 1 pendant 200 periodes";
    impulsion(up_in);
    assert down_out = '0' and valid_out = '0'
      report "ERREUR : les autres voies ont reagi" severity error;
    mesure(up_out, N_200, "impulsion up");
    attendre(20);

    report "Test 2 : maintien (impulsions toutes les 108) -> sortie continue";
    impulsion(down_in);
    for i in 1 to 5 loop
      for j in 1 to N_REP - 1 loop
        assert down_out = '1'
          report "ERREUR maintien : down_out est retombe" severity error;
        wait until falling_edge(clk);
      end loop;
      impulsion(down_in);
    end loop;
    mesure(down_out, N_200, "fin de maintien");
    attendre(20);

    report "Test 3 : valid";
    impulsion(valid_in);
    mesure(valid_out, N_200, "impulsion valid");

    report "Test 4 : reset pendant une impulsion";
    impulsion(up_in);
    attendre(50);
    arazb <= '0';
    attendre(1);
    assert up_out = '0' report "ERREUR reset en cours" severity error;
    arazb <= '1';
    attendre(5);

    report "FIN DE SIMULATION : tous les tests sont passes";
    fin <= true;
    wait;
  end process p_stimuli;

end architecture sim;
