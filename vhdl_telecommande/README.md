# Projet 2 : Décodage de signaux infrarouge (bloc Acq_TELECO)

Partie réalisée ici : **fonction 2, `decodeur_IRDA_2MHz`**, et **fonction 3, `monostable_2MHz`**.
La fonction 1 (`Recept_trame_IRDA_2MHz`) est faite par le binôme.

```
IRDA ──► [1] Recept_trame_IRDA_2MHz ──► [2] decodeur_IRDA_2MHz ──► [3] monostable_2MHz ──► Acq_CANAL
                 (binôme)                         (ici)                    (ici)
```

## Fichiers

| Fichier | Contenu |
|---|---|
| `src/decodeur_IRDA_2MHz.vhd` | décodeur : up / down / valid / s_load_T / canal_T |
| `src/mono_1voie.vhd` | monostable redéclenchable sur une seule voie |
| `src/monostable_2MHz.vhd` | 3 × `mono_1voie` (up, down, valid), 200 ms |
| `tb/tb_decodeur_IRDA_2MHz.vhd` | testbench auto-vérifiant du décodeur (12 tests) |
| `tb/tb_monostable_2MHz.vhd` | testbench auto-vérifiant du monostable (5 tests) |

Les commentaires dans le VHDL sont écrits sans accents, pour éviter les problèmes d'encodage avec Quartus 11.

## Durées (horloge 2 MHz, donc une période de 500 ns)

| Durée | Nombre de périodes | Generic |
|---|---|---|
| 3 s (`s_load_T`) | 6 000 000 | `G_DUREE_3S` |
| 200 ms (monostable) | 400 000 | `G_DUREE_200MS` |

En simulation, les testbenches réduisent ces durées à 1000 et 200 périodes. **En synthèse, ne touche pas aux generics** : les valeurs par défaut sont les bonnes.

## Codes des touches utilisés (table 6-3 du DE2_115 user manual)

| Touche | Code |
|---|---|
| chiffres 0 à 9 | `0x00` à `0x09` |
| UP (flèche haut) | `0x1A` |
| DOWN (flèche bas) | `0x1E` |
| ENTER | `0x17` |

Pour utiliser l'autre paire de flèches (`0x1B` / `0x1F`), change les constantes `C_UP` et `C_DOWN`.

## Choix de comportement (provisoires, à valider avec le prof)

1. **Chiffres seulement sur `new_touche`**, et up/down/valid sur `recep`. Un maintien de touche ne répète donc pas un chiffre, mais il répète UP et DOWN.
2. **Limite à 512** : si le nombre dépasse 512 (par exemple 5, 1, 3), `canal_T` reste **bloqué à 512**.
3. **Nouveau nombre** : le chiffre suivant commence un nouveau nombre dans deux cas : après la fin des 3 s, ou après un appui sur ENTER.
4. Après les 3 s, `canal_T` **garde** sa dernière valeur. Il ne revient à 0 qu'au reset `arazb`.
5. ENTER ne coupe pas `s_load_T` : il reste à '1' jusqu'à la fin des 3 s.

Chaque choix se modifie en quelques lignes dans `p_saisie`.

## ⚠️ À vérifier avec le binôme : quels bits de `mot_32bits` forment `touche[7..0]`

La trame contient, dans l'ordre d'envoi : 16 bits d'adresse, 8 bits de code touche, puis 8 bits de code inversé.
La télécommande (protocole NEC) envoie chaque octet **bit de poids faible en premier**.
La machine à états du binôme décale à gauche (`Mot32bits <= Mot32bits(30..0) & bit`). Le code de la touche se retrouve donc dans `mot_32bits(15..8)`, **dans l'ordre inverse**. Il faut le remettre à l'endroit en le branchant :

```vhdl
gen_inv : for i in 0 to 7 generate
  touche(i) <= mot_32bits(15 - i);
end generate;
```

À confirmer sur la carte. Avec la fonction 1, appuie sur la touche **1** et regarde les 7 segments. Si tu vois `..01FE..` (code `01`, puis code inversé `FE`), l'ordre est déjà le bon : utilise `mot_32bits(15 downto 8)` sans inversion. Si tu vois `..807F..`, il faut inverser.

## Simuler

### Avec GHDL (ce qui a été fait pour vérifier)
```bash
ghdl -a --std=93c src/decodeur_IRDA_2MHz.vhd src/mono_1voie.vhd src/monostable_2MHz.vhd tb/tb_decodeur_IRDA_2MHz.vhd tb/tb_monostable_2MHz.vhd
```
```bash
ghdl -r --std=93c tb_decodeur_IRDA_2MHz --assert-level=error --vcd=decodeur.vcd
```
```bash
ghdl -r --std=93c tb_monostable_2MHz --assert-level=error --vcd=monostable.vcd
```
Les deux simulations se terminent par `FIN DE SIMULATION : tous les tests sont passes`. Une erreur arrête la simulation avec un message `ERREUR ...`.

### Avec ModelSim (à l'IUT, pour les captures du rapport)
1. Compiler, dans cet ordre : `mono_1voie`, `monostable_2MHz`, `decodeur_IRDA_2MHz`, puis les deux testbenches.
2. Lancer la simulation de `tb_decodeur_IRDA_2MHz`, ajouter tous les signaux de `dut` dans la fenêtre Wave, et faire `run -all`.
3. Afficher `canal_T` en **décimal** (clic droit → Radix → Unsigned) et `touche` en **hexadécimal**.
4. La console affiche les messages `Test N : ...` : ils te donnent l'instant de chaque test, à utiliser pour annoter les captures.

## Brouillons pour le rapport

### Vue externe

```
                 decodeur_IRDA_2MHz
             ┌─────────────────────────┐
clk_2MHz ───►│ clk_2MHz             up │───► up
arazb    ───►│ arazb              down │───► down
new_touche──►│ new_touche        valid │───► valid
recep    ───►│ recep          s_load_T │───► s_load_T
touche[7..0]►│ touche[7..0] canal_T[9..0]│═══► canal_T[9..0]
             └─────────────────────────┘
```

### Vue interne

```
                                        decodeur_IRDA_2MHz
 ┌────────────────────────────────────────────────────────────────────────────────┐
 │               Dec_touche                          P_commandes                  │
 │            ┌──────────────┐ est_chiffre        ┌─────────────────┐             │
 │touche[7..0]►│ touche       ├──────────┐  recep─►│ recep        up ├──► up       │
 │            │      chiffre ├─chiffre──┤ touche─►│ touche     down ├──► down     │
 │            │ decodage_comb│          │         │           valid ├──► valid    │
 │            └──────────────┘          │         │ registre_cmd    │             │
 │                                      │         └─────────────────┘             │
 │                                      ▼             P_saisie                    │
 │                              ┌──────────────────────────────┐                  │
 │ new_touche ─────────────────►│ new_touche         s_load_T  ├──► s_load_T      │
 │ recep, touche ──────────────►│ recep, touche  canal_T[9..0] ├══► canal_T[9..0] │
 │                              │ est_chiffre, chiffre         │                  │
 │                              │ MAE + registre canal + cpt_3s│                  │
 │                              └──────────────────────────────┘                  │
 │ (clk_2MHz et arazb arrivent sur P_commandes et P_saisie)                       │
 └────────────────────────────────────────────────────────────────────────────────┘
```

### Machine à états de la saisie (`p_saisie`)

Notation : `NC` = `new_touche='1' et est_chiffre='1'` (nouvel appui sur un chiffre) ; `FIN` = `cpt_3s = G_DUREE_3S-1` ; `ENT` = `recep='1' et touche=ENTER`.

| État | s_load_T | Condition | Actions | État suivant |
|---|---|---|---|---|
| **E_ATTENTE** | 0 | NC | canal ← chiffre ; cpt_3s ← 0 | E_SAISIE |
| | | sinon | — | E_ATTENTE |
| **E_SAISIE** | 1 | NC | canal ← min(canal×10 + chiffre, 512) ; cpt_3s ← 0 | E_SAISIE |
| | | FIN | — | E_ATTENTE |
| | | ENT | cpt_3s ← cpt_3s + 1 | E_VALIDE |
| | | sinon | cpt_3s ← cpt_3s + 1 | E_SAISIE |
| **E_VALIDE** | 1 | NC | canal ← chiffre ; cpt_3s ← 0 | E_SAISIE |
| | | FIN | — | E_ATTENTE |
| | | sinon | cpt_3s ← cpt_3s + 1 | E_VALIDE |

Reset (`arazb = '0'`) : état E_ATTENTE, canal ← 0, cpt_3s ← 0.

```
                       NC / canal<=chiffre ; cpt<=0
       ┌───────────┐ ───────────────────────────────► ┌───────────┐   NC / canal<=min(canal*10+chiffre,512) ; cpt<=0
reset─►│ E_ATTENTE │                                  │ E_SAISIE  │◄┐ sinon / cpt<=cpt+1
       │ s_load_T=0│ ◄─────────────── FIN ─────────── │ s_load_T=1│─┘
       └───────────┘                                  └───────────┘
             ▲                                          │      ▲
             │                       ENT / cpt<=cpt+1   │      │ NC / canal<=chiffre ; cpt<=0
             │                                          ▼      │
             │           FIN                          ┌───────────┐
             └─────────────────────────────────────── │ E_VALIDE  │◄┐ sinon / cpt<=cpt+1
                                                      │ s_load_T=1│─┘
                                                      └───────────┘
```

### Tests du testbench (à reprendre pour commenter les simulations)

| Test | Scénario | Résultat attendu |
|---|---|---|
| 0 | reset | toutes les sorties à 0 |
| 1 | appuis 1, 2, 6 | canal_T = 1, puis 12, puis 126 ; s_load_T = 1 |
| 2 | maintien du 6 (recep sans new_touche) | canal_T reste à 126 |
| 3 | touche A | aucun effet |
| 4 | ENTER puis 4 | une impulsion valid, puis canal_T = 4 (nouveau nombre) |
| 5 | chiffre avant la fin des 3 s | s_load_T relancé, puis retombe 3 s après le dernier chiffre |
| 6 | chiffre après les 3 s | nouveau nombre |
| 7 | 5-1-2, 5-1-3, 9-9-9-0 | limite à 512 |
| 8 | 0 puis 8 | 0 puis 8 |
| 9 | appui + 4 répétitions de UP | 5 impulsions up, canal_T inchangé |
| 10 | appui + 1 répétition de DOWN | 2 impulsions down |
| 11 | reset pendant une saisie | retour à 0 |

Monostable : une impulsion donne 200 périodes à '1'. Des impulsions toutes les 108 périodes donnent une sortie continue, qui retombe 200 périodes après la dernière. Les voies sont indépendantes, et le reset est testé.
