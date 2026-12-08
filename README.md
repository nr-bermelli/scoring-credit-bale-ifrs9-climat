# Scoring crédit, fonds propres Bâle, provisions IFRS 9 et stress test climatique

Projet personnel de **Nour Bermelli** (M2 Data, Économie et Transition, CY Cergy Paris Université ; MBA Actuariat, Big Data et Assurance Quantitative).

## En bref

Ce projet reproduit la chaîne complète d'un service risques de crédit sur un portefeuille de crédits à la consommation : des données brutes (58 millions de lignes en SQL) au score de crédit, puis aux fonds propres réglementaires, aux provisions comptables et à un stress test climatique.

| Résultat clé | Valeur |
|---|---|
| Base de modélisation | 307 511 clients, 144 variables construites en SQL |
| Modèle retenu | Régression logistique, 22 variables sélectionnées par WoE / IV |
| Performance (Gini, échantillon de test) | **0,507** (challenger gradient boosting : 0,540) |
| Pouvoir de tri du score | taux de défaut de 26,2 % dans le décile le plus risqué contre 1,25 % dans le meilleur |
| Densité RWA (Bâle IRB) | 69,6 % (contre 75 % en approche standard) |
| Provisions IFRS 9 | 2 050 M, dont 39 % sur les 8 % d'exposition en stage 2 |
| Stress test NGFS « Sudden Wake-Up Call » 2030 | provisions **+25 %**, fonds propres +7 % |

## Données

[Home Credit Default Risk](https://www.kaggle.com/c/home-credit-default-risk) (compétition Kaggle, 2018) : 7 tables reliées par l'identifiant client `SK_ID_CURR`. Les données ne sont pas incluses dans ce dépôt.

| Table | Lignes | Contenu |
|---|---|---|
| application_train | 307 511 | Demande de crédit et variable cible (défaut) |
| bureau | 1 716 428 | Crédits auprès d'autres établissements |
| bureau_balance | 27 299 925 | Statut mensuel de ces crédits |
| previous_application | 1 670 214 | Demandes passées chez Home Credit |
| installments_payments | 13 605 401 | Remboursements des crédits passés |
| POS_CASH_balance | 10 001 358 | Suivi des crédits point de vente |
| credit_card_balance | 3 840 312 | Suivi des cartes de crédit |

## Démarche

| Étape | Contenu | Notebook |
|---|---|---|
| 1 | Chargement SQL (DuckDB) et exploration | `01_chargement_exploration` |
| 2 | Historique de chaque client en SQL, base de modélisation | `02_variables_historique` · [`sql/02_agregats.sql`](sql/02_agregats.sql) |
| 3 | Sélection des variables (WoE, IV), logit et probit | `03_woe_iv_logit` |
| 4 | Modèle challenger (gradient boosting) | `04_lightgbm` |
| 5 | Grille de score | `03_woe_iv_logit` |
| 6 | Fonds propres Bâle IRB et provisions IFRS 9 | `03_woe_iv_logit` |
| 7 | Stress test climatique NGFS | `03_woe_iv_logit` |

### Étape 2 : construire l'historique des clients en SQL

Quatre tables d'historique résumées en une ligne par client (agrégations à un ou deux niveaux), puis jointes à la table des demandes. Contrôles : aucun client perdu ni dupliqué, 24 825 défauts conservés.

Difficultés de données traitées :
- **paiements fractionnés** : 13,6 millions de lignes pour 12,95 millions d'échéances ; un calcul ligne par ligne inventait de faux impayés. Corrigé par une agrégation en deux niveaux sur une clé composite ;
- **dettes négatives** au bureau de crédit (0,5 % des lignes) ramenées à zéro avant agrégation ;
- **absence d'historique** distinguée d'une valeur nulle par des indicateurs dédiés.

### Étape 3 : sélectionner les variables et estimer le modèle

- Échantillons d'apprentissage (70 %) et de test (30 %) stratifiés ; WoE calculés sur l'apprentissage uniquement.
- IV des 142 variables : 81 inutiles, 56 faibles, 5 moyennes ou fortes.
- Exclusions motivées : variables du logement (trop de valeurs manquantes), **sexe (discrimination interdite)**, paires corrélées à plus de 0,7 (Spearman), signes incohérents ou effets non significatifs.
- Anomalie corrigée : une ancienneté d'emploi de 365 243 jours (environ 1 000 ans) pour 18 % des clients, presque tous retraités.
- Ratio créé : la durée implicite du crédit (montant / mensualité) devient l'une des variables les plus prédictives (IV 0,140).
- **Biais de sélection** : le taux d'effort n'a aucun pouvoir prédictif (IV 0,006), car la base ne contient que des crédits accordés ; la banque avait déjà écarté les taux d'effort excessifs.
- **Logit final : 22 variables, Gini test 0,507**, identique sur l'apprentissage (0,509) : pas de surapprentissage. Le probit donne le même Gini avec un AIC moins bon.

### Étape 4 : modèle challenger

Un gradient boosting sur 145 variables atteint un Gini test de 0,540 (+0,033), mais avec un fort écart apprentissage / test (0,714 contre 0,540). Le logit, plus stable et explicable, est retenu comme modèle réglementaire ; le gradient boosting sert de challenger.

### Étape 5 : grille de score

Échelle de 600 points pour une cote de 50 contre 1, 20 points pour doubler la cote. Le score conserve exactement le Gini du modèle, et le taux de défaut décroît strictement d'un décile à l'autre. Les 20 % de clients les moins bien notés concentrent plus de la moitié des défauts.

### Étape 6 : fonds propres et provisions

7 classes de notation (A à G), PD calibrées sur l'apprentissage et confirmées sur le test (écart maximal de 0,5 point).

| Classe | PD | Perte attendue / EAD | Fonds propres / EAD |
|---|---|---|---|
| A | 1,3 % | 0,6 % | 4,1 % |
| D | 7,0 % | 3,2 % | 5,5 % |
| G | 26,4 % | 11,9 % | 8,9 % |

- **Bâle IRB** (formule des autres crédits de détail, LGD supposée à 45 %) : densité RWA de 69,6 %. Les bons clients coûtent surtout en fonds propres, les clients risqués surtout en provisions.
- **IFRS 9** : le stage 2 (retard de plus de 30 jours ou classe G) regroupe 11 % des clients, au taux de défaut de 25,4 % contre 6,0 % en stage 1. Provisions de 2 050 M, dont 285 M dus à l'effet falaise du passage en durée de vie.

### Étape 7 : stress test climatique

Scénarios NGFS de court terme (2030), transmis aux PD par le facteur systémique du modèle de Vasicek (Z = choc de PIB / écart-type de la croissance, supposé à 2 %).

| Scénario | Choc de PIB | PD moyenne | Provisions | Fonds propres |
|---|---|---|---|---|
| Référence | 0 | 7,1 % | 2 050 M | 3 068 M |
| Highway to Paris (transition ordonnée) | −0,4 % | 7,7 % | +7 % | +2 % |
| Sudden Wake-Up Call (transition retardée) | −1,3 % | 9,1 % | **+25 %** | +7 % |
| Choc sévère (illustratif) | −3,0 % | 12,4 % | +67 % | +16 % |

Une transition retardée coûte **3,5 fois plus** en provisions qu'une transition ordonnée. Les provisions réagissent trois à quatre fois plus que les fonds propres, qui sont déjà calibrés pour absorber une crise extrême.

## Limites

- Les scores externes `EXT_SOURCE` sont les variables les plus prédictives, mais leur construction est inconnue.
- La LGD n'est pas observable dans les données : 45 % est une hypothèse.
- Les données ne contiennent qu'une date d'observation : IFRS 9 et le stress test sont simplifiés (pas de stage 3, stages figés pendant le stress, PD constante sur la durée de vie, pas d'actualisation).
- La sensibilité au PIB repose sur une hypothèse d'écart-type, faute de série historique de défauts.

## Organisation du dépôt

```
data/        données brutes, base DuckDB, fichiers intermédiaires (non versionnés)
notebooks/   notebooks des étapes 1 à 7
sql/         requêtes SQL commentées
src/         fonctions Python réutilisables
reports/     graphiques et synthèses
```

## Outils

SQL (DuckDB) · Python (pandas, NumPy, SciPy, statsmodels, scikit-learn) · Git
