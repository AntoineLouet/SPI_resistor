-------------------------------------------------------------------------------
-- tb_decodeur_IRDA_2MHz
-- Testbench auto-verifiant du decodeur.
-- La duree de 3 s est reduite a 1000 periodes (generic) pour la simulation.
-- Les signaux recep / new_touche / touche sont fabriques a la main : pas
-- besoin du bloc Recept_trame pour tester.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_decodeur_IRDA_2MHz is
end entity tb_decodeur_IRDA_2MHz;

architecture sim of tb_decodeur_IRDA_2MHz is

  constant T_CLK  : time    := 500 ns;   -- 2 MHz
  constant N_3S   : natural := 1000;     -- "3 s" reduites pour la simulation

  constant K_UP    : std_logic_vector(7 downto 0) := x"1A";
  constant K_DOWN  : std_logic_vector(7 downto 0) := x"1E";
  constant K_ENTER : std_logic_vector(7 downto 0) := x"17";
  constant K_A     : std_logic_vector(7 downto 0) := x"0F";  -- touche sans effet

  signal clk_2MHz   : std_logic := '0';
  signal arazb      : std_logic := '0';
  signal new_touche : std_logic := '0';
  signal recep      : std_logic := '0';
  signal touche     : std_logic_vector(7 downto 0) := (others => '0');
  signal up, down, valid, s_load_T : std_logic;
  signal canal_T    : std_logic_vector(9 downto 0);

  signal nb_up, nb_down, nb_valid : natural := 0;
  signal fin : boolean := false;

  -- code d'un chiffre
  function k(n : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(n, 8));
  end function;

begin

  clk_2MHz <= not clk_2MHz after T_CLK / 2 when not fin;

  dut : entity work.decodeur_IRDA_2MHz
    generic map (G_DUREE_3S => N_3S)
    port map (
      clk_2MHz => clk_2MHz, arazb => arazb, new_touche => new_touche,
      recep => recep, touche => touche, up => up, down => down,
      valid => valid, s_load_T => s_load_T, canal_T => canal_T);

  -- Compte les impulsions et verifie qu'elles durent exactement 1 periode
  p_compte : process (clk_2MHz)
    variable up_prec, down_prec, valid_prec : std_logic := '0';
  begin
    if rising_edge(clk_2MHz) then
      assert not (up = '1' and up_prec = '1')
        report "ERREUR : up dure plus d'une periode" severity error;
      assert not (down = '1' and down_prec = '1')
        report "ERREUR : down dure plus d'une periode" severity error;
      assert not (valid = '1' and valid_prec = '1')
        report "ERREUR : valid dure plus d'une periode" severity error;
      if up = '1'    then nb_up    <= nb_up + 1;    end if;
      if down = '1'  then nb_down  <= nb_down + 1;  end if;
      if valid = '1' then nb_valid <= nb_valid + 1; end if;
      up_prec := up; down_prec := down; valid_prec := valid;
    end if;
  end process p_compte;

  p_stimuli : process

    -- Simule une trame recue : recep pendant 1 periode, new_touche aussi
    -- si c'est un nouvel appui (nouveau = true) et pas un maintien.
    procedure trame(code : std_logic_vector(7 downto 0); nouveau : boolean) is
    begin
      wait until falling_edge(clk_2MHz);
      touche <= code;
      recep  <= '1';
      if nouveau then new_touche <= '1'; end if;
      wait until falling_edge(clk_2MHz);
      recep      <= '0';
      new_touche <= '0';
      wait for 10 * T_CLK;              -- on laisse le temps de reagir
    end procedure;

    procedure appui(code : std_logic_vector(7 downto 0)) is
    begin
      trame(code, true);
    end procedure;

    procedure attendre(n : natural) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk_2MHz);
      end loop;
    end procedure;

    procedure verifie_canal(attendu : natural; msg : string) is
    begin
      assert to_integer(unsigned(canal_T)) = attendu
        report "ERREUR " & msg & " : canal_T = "
               & integer'image(to_integer(unsigned(canal_T)))
               & " au lieu de " & integer'image(attendu)
        severity error;
    end procedure;

    procedure verifie_load(attendu : std_logic; msg : string) is
    begin
      assert s_load_T = attendu
        report "ERREUR " & msg & " : s_load_T = " & std_logic'image(s_load_T)
        severity error;
    end procedure;

    variable n : natural;

  begin
    ---------------------------------------------------------------- reset
    report "Test 0 : reset";
    arazb <= '0';
    attendre(5);
    verifie_canal(0, "reset");
    verifie_load('0', "reset");
    assert up = '0' and down = '0' and valid = '0'
      report "ERREUR reset : sorties non nulles" severity error;
    arazb <= '1';
    attendre(5);

    ---------------------------------------------------------- 1, 2, 6
    report "Test 1 : appuis 1 puis 2 puis 6 -> 1, 12, 126";
    appui(k(1));  verifie_canal(1,   "apres 1");   verifie_load('1', "apres 1");
    appui(k(2));  verifie_canal(12,  "apres 2");
    appui(k(6));  verifie_canal(126, "apres 6");

    --------------------------------------------- maintien sur un chiffre
    report "Test 2 : maintien de la touche 6 (recep sans new_touche)";
    for i in 1 to 3 loop
      trame(k(6), false);
    end loop;
    verifie_canal(126, "maintien du 6");

    ------------------------------------------------- touche sans effet
    report "Test 3 : touche A sans effet";
    n := nb_up + nb_down + nb_valid;
    appui(K_A);
    verifie_canal(126, "touche A");
    assert nb_up + nb_down + nb_valid = n
      report "ERREUR touche A : une commande a ete generee" severity error;

    ---------------------------------------------------- ENTER puis 4
    report "Test 4 : ENTER puis 4 -> valid + nouveau nombre 4";
    n := nb_valid;
    appui(K_ENTER);
    assert nb_valid = n + 1
      report "ERREUR ENTER : pas d'impulsion valid" severity error;
    verifie_canal(126, "apres ENTER");
    verifie_load('1', "apres ENTER");
    appui(k(4));
    verifie_canal(4, "chiffre apres ENTER");

    ---------------------------------------------- relance et fin des 3 s
    report "Test 5 : relance des 3 s puis retour a 0 de s_load_T";
    attendre(N_3S - 300);
    verifie_load('1', "avant fin des 3 s");
    appui(k(2));                        -- relance
    verifie_canal(42, "apres 4, 2");
    attendre(N_3S - 300);
    verifie_load('1', "3 s relancees");
    attendre(400);
    verifie_load('0', "apres 3 s");
    verifie_canal(42, "canal garde apres 3 s");

    ------------------------------------- nouveau nombre apres les 3 s
    report "Test 6 : chiffre apres les 3 s -> nouveau nombre";
    appui(k(7));
    verifie_canal(7, "nouveau nombre");
    verifie_load('1', "nouveau nombre");

    --------------------------------------------------- limite a 512
    report "Test 7 : 5, 1, 2 -> 512 puis 5, 1, 3 -> 512 et 9, 9, 9 -> 512";
    attendre(N_3S + 10);
    appui(k(5)); appui(k(1)); appui(k(2));
    verifie_canal(512, "5 1 2");
    attendre(N_3S + 10);
    appui(k(5)); appui(k(1)); appui(k(3));
    verifie_canal(512, "5 1 3");
    attendre(N_3S + 10);
    appui(k(9)); verifie_canal(9,  "9");
    appui(k(9)); verifie_canal(99, "9 9");
    appui(k(9)); verifie_canal(512, "9 9 9");
    appui(k(0)); verifie_canal(512, "9 9 9 0");

    ------------------------------------------------- 0 en premier
    report "Test 8 : 0 puis 8 -> 0 puis 8";
    attendre(N_3S + 10);
    appui(k(0)); verifie_canal(0, "0");
    appui(k(8)); verifie_canal(8, "0 8");

    ------------------------------------------------- maintien UP
    report "Test 9 : appui + maintien UP (1 trame + 4 repetitions)";
    n := nb_up;
    appui(K_UP);
    for i in 1 to 4 loop
      trame(K_UP, false);
    end loop;
    assert nb_up = n + 5
      report "ERREUR maintien UP : " & integer'image(nb_up - n)
             & " impulsions au lieu de 5" severity error;
    verifie_canal(8, "UP ne change pas canal_T");

    ------------------------------------------------- DOWN
    report "Test 10 : appui + maintien DOWN";
    n := nb_down;
    appui(K_DOWN);
    trame(K_DOWN, false);
    assert nb_down = n + 2
      report "ERREUR DOWN : " & integer'image(nb_down - n)
             & " impulsions au lieu de 2" severity error;

    ------------------------------------------------- reset en cours
    report "Test 11 : reset pendant une saisie";
    appui(k(3));
    arazb <= '0';
    attendre(2);
    verifie_canal(0, "reset en cours");
    verifie_load('0', "reset en cours");
    arazb <= '1';

    report "FIN DE SIMULATION : tous les tests sont passes";
    fin <= true;
    wait;
  end process p_stimuli;

end architecture sim;
