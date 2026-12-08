# Scoring crédit, fonds propres Bâle, provisions IFRS 9 et stress test climatique

> 🚧 **Projet en cours** : étapes 1 et 2 terminées, étape 3 en cours.

Projet personnel de **Nour Bermelli** (M2 Data, Économie et Transition, CY Cergy Paris Université ; MBA Actuariat, Big Data et Assurance Quantitative).

## Objectif

Reproduire la chaîne complète d'un service risques de crédit sur un portefeuille de crédits aux particuliers :

1. estimer la **probabilité de défaut (PD)** de chaque emprunteur ;
2. en tirer une **grille de score** ;
3. calculer les **fonds propres réglementaires** (Bâle, approche IRB, clientèle de détail) ;
4. calculer les **provisions IFRS 9** (perte attendue = PD × LGD × EAD) ;
5. mesurer l'effet des **scénarios climatiques NGFS** sur les défauts et les provisions (modèle satellite PIB → défauts).

## Données

[Home Credit Default Risk](https://www.kaggle.com/c/home-credit-default-risk) (compétition Kaggle, 2018) : 7 tables reliées par l'identifiant client `SK_ID_CURR`, plus de 58 millions de lignes. Les données ne sont pas incluses dans ce dépôt.

| Table | Lignes | Contenu |
|---|---|---|
| application_train | 307 511 | Demande de crédit actuelle et variable cible (défaut) |
| bureau | 1 716 428 | Crédits auprès d'autres établissements |
| bureau_balance | 27 299 925 | Statut mensuel de ces crédits |
| previous_application | 1 670 214 | Demandes passées chez Home Credit |
| installments_payments | 13 605 401 | Remboursements des crédits passés |
| POS_CASH_balance | 10 001 358 | Suivi mensuel des crédits point de vente |
| credit_card_balance | 3 840 312 | Suivi mensuel des cartes de crédit |

## Avancement

| Étape | Contenu | État |
|---|---|---|
| 1 | Chargement SQL (DuckDB) et exploration | ✅ |
| 2 | Historique de chaque client en SQL, construction de la base de modélisation | ✅ |
| 3 | Sélection des variables (WoE, IV), régressions logit et probit | 🔄 |
| 4 | Modèle LightGBM et comparaison | ⏳ |
| 5 | Grille de score | ⏳ |
| 6 | Fonds propres Bâle IRB et provisions IFRS 9 | ⏳ |
| 7 | Stress test climatique NGFS | ⏳ |

## Premiers résultats

**Étape 1.** Taux de défaut de 8,07 % (classes déséquilibrées : évaluation par AUC et Gini). Le risque décroît nettement avec l'âge : 11,4 % chez les 20-29 ans contre 4,9 % après 60 ans.

**Étape 2.** Base de modélisation de **307 511 clients et 144 variables**, construite en SQL à partir de 4 tables d'historique (requêtes commentées dans [`sql/02_agregats.sql`](sql/02_agregats.sql)). Contrôles d'intégrité : aucun client perdu ni dupliqué, 24 825 défauts conservés.

Difficultés de données traitées :
- **paiements fractionnés** : 13,6 millions de lignes pour 12,95 millions d'échéances. Un calcul ligne par ligne inventait de faux impayés ; il a été corrigé par une agrégation en deux niveaux ;
- **dettes négatives** au bureau de crédit (0,5 % des lignes) ramenées à zéro avant agrégation ;
- **absence d'historique** distinguée d'une valeur nulle par des indicateurs dédiés.

Variables les plus discriminantes à ce stade :

| Variable | Taux de défaut |
|---|---|
| Part des demandes passées refusées | 7,1 % (jamais refusé) → 15,9 % (plus de 50 % de refus) |
| Part des échéances payées en retard | 6,8 % (jamais) → 11,9 % (plus de 20 % des échéances) |
| Retard de 30 jours ou plus au bureau de crédit | 8,0 % → 9,6 % |

## Organisation du dépôt

```
data/        données brutes et base DuckDB (non versionnées)
notebooks/   01_chargement_exploration, 02_variables_historique
sql/         requêtes SQL commentées
src/         fonctions Python réutilisables
reports/     graphiques et synthèses
```

## Outils

SQL (DuckDB) · Python (pandas, statsmodels, scikit-learn, LightGBM) · Git
