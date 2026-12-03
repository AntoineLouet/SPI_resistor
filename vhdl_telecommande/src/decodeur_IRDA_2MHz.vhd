-------------------------------------------------------------------------------
-- decodeur_IRDA_2MHz
-- Projet 2 : Decodage de signaux infrarouge - bloc Acq_TELECO, fonction 2
--
-- Interprete le code de la touche recue (fourni par Recept_trame_IRDA_2MHz) :
--   - up / down / valid : impulsion de 1 periode d'horloge (500 ns) a chaque
--     trame recue (recep = '1'), donc aussi pendant un maintien de touche.
--   - chiffres 0..9 : pris en compte seulement sur new_touche (nouvel appui),
--     pour qu'un maintien ne repete pas le chiffre.
--     canal_T <= canal_T*10 + chiffre, limite a 512.
--   - s_load_T : a '1' pendant 3 s apres le dernier chiffre (relance a chaque
--     chiffre).
--
-- Machine a etats de la saisie des chiffres :
--   E_ATTENTE : pas de saisie en cours, s_load_T = '0'
--   E_SAISIE  : saisie en cours, s_load_T = '1', les chiffres s'ajoutent
--   E_VALIDE  : ENTER recu pendant la saisie, s_load_T reste a '1' jusqu'a
--               la fin des 3 s, mais le prochain chiffre commence un nouveau
--               nombre.
--
-- Horloge 2 MHz -> periode 500 ns -> 3 s = 6 000 000 periodes.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity decodeur_IRDA_2MHz is
  generic (
    G_DUREE_3S : natural := 6_000_000   -- nombre de periodes pour 3 s
  );
  port (
    clk_2MHz   : in  std_logic;
    arazb      : in  std_logic;                     -- reset asynchrone actif a '0'
    new_touche : in  std_logic;                     -- nouvel appui (1 periode)
    recep      : in  std_logic;                     -- trame recue (1 periode)
    touche     : in  std_logic_vector(7 downto 0);  -- code de la touche
    up         : out std_logic;
    down       : out std_logic;
    valid      : out std_logic;
    s_load_T   : out std_logic;
    canal_T    : out std_logic_vector(9 downto 0)
  );
end entity decodeur_IRDA_2MHz;

architecture rtl of decodeur_IRDA_2MHz is

  -- Codes des touches (table 6-3 du DE2_115 user manual)
  constant C_UP    : std_logic_vector(7 downto 0) := x"1A";  -- fleche haut
  constant C_DOWN  : std_logic_vector(7 downto 0) := x"1E";  -- fleche bas
  constant C_ENTER : std_logic_vector(7 downto 0) := x"17";  -- touche entree
  constant C_MAX   : natural := 512;                         -- canal maximum

  type t_etat is (E_ATTENTE, E_SAISIE, E_VALIDE);
  signal etat : t_etat;

  signal est_chiffre : std_logic;
  signal chiffre     : unsigned(3 downto 0);
  signal canal       : unsigned(9 downto 0);
  signal cpt_3s      : natural range 0 to G_DUREE_3S;

  -- canal*10 + chiffre, limite a C_MAX
  function ajoute_chiffre(c : unsigned(9 downto 0); d : unsigned(3 downto 0))
    return unsigned is
    variable v : unsigned(13 downto 0);
  begin
    -- c*10 = c*8 + c*2 (pas de multiplieur)
    v := shift_left(resize(c, 14), 3) + shift_left(resize(c, 14), 1) + resize(d, 14);
    if v > C_MAX then
      return to_unsigned(C_MAX, 10);
    else
      return v(9 downto 0);
    end if;
  end function;

begin

  -----------------------------------------------------------------------------
  -- Decodage combinatoire : la touche est-elle un chiffre (0x00 a 0x09) ?
  -----------------------------------------------------------------------------
  est_chiffre <= '1' when unsigned(touche) <= 9 else '0';
  chiffre     <= unsigned(touche(3 downto 0));

  -----------------------------------------------------------------------------
  -- Sorties up / down / valid : impulsion de 1 periode sur chaque recep
  -----------------------------------------------------------------------------
  p_commandes : process (clk_2MHz, arazb)
  begin
    if arazb = '0' then
      up    <= '0';
      down  <= '0';
      valid <= '0';
    elsif rising_edge(clk_2MHz) then
      up    <= '0';
      down  <= '0';
      valid <= '0';
      if recep = '1' then
        if touche = C_UP then
          up <= '1';
        elsif touche = C_DOWN then
          down <= '1';
        elsif touche = C_ENTER then
          valid <= '1';
        end if;
      end if;
    end if;
  end process p_commandes;

  -----------------------------------------------------------------------------
  -- Machine a etats de saisie + registre canal + temporisation 3 s
  -----------------------------------------------------------------------------
  p_saisie : process (clk_2MHz, arazb)
  begin
    if arazb = '0' then
      etat   <= E_ATTENTE;
      canal  <= (others => '0');
      cpt_3s <= 0;
    elsif rising_edge(clk_2MHz) then
      case etat is

        when E_ATTENTE =>
          if new_touche = '1' and est_chiffre = '1' then
            canal  <= resize(chiffre, 10);    -- nouveau nombre
            cpt_3s <= 0;
            etat   <= E_SAISIE;
          end if;

        when E_SAISIE =>
          if new_touche = '1' and est_chiffre = '1' then
            canal  <= ajoute_chiffre(canal, chiffre);
            cpt_3s <= 0;                      -- relance des 3 s
          elsif cpt_3s = G_DUREE_3S - 1 then
            etat   <= E_ATTENTE;              -- fin des 3 s
          else
            cpt_3s <= cpt_3s + 1;
            if recep = '1' and touche = C_ENTER then
              etat <= E_VALIDE;
            end if;
          end if;

        when E_VALIDE =>
          if new_touche = '1' and est_chiffre = '1' then
            canal  <= resize(chiffre, 10);    -- nouveau nombre
            cpt_3s <= 0;
            etat   <= E_SAISIE;
          elsif cpt_3s = G_DUREE_3S - 1 then
            etat   <= E_ATTENTE;
          else
            cpt_3s <= cpt_3s + 1;
          end if;

      end case;
    end if;
  end process p_saisie;

  s_load_T <= '0' when etat = E_ATTENTE else '1';
  canal_T  <= std_logic_vector(canal);

end architecture rtl;
