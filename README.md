# Scoring crédit, capital Bâle, provisions IFRS 9 et stress test climatique

> Projet personnel – en cours · Nour Bermelli · M2 Data, Économie et Transition (CY Cergy Paris Université)

## Objectif
Estimer la probabilité de défaut de chaque emprunteur, en déduire une grille de score,
les fonds propres réglementaires (Bâle, approche IRB) et les provisions IFRS 9,
puis mesurer l'effet des scénarios climatiques NGFS sur ces indicateurs.

## Données
[Home Credit Default Risk](https://www.kaggle.com/c/home-credit-default-risk) (Kaggle) :
7 tables relationnelles, **plus de 58 millions de lignes**, chargées et traitées en SQL (DuckDB).

| Table | Lignes |
|---|---|
| application_train (une ligne par demande) | 307 511 |
| bureau (crédits dans d'autres établissements) | 1 716 428 |
| bureau_balance (suivi mensuel) | 27 299 925 |
| previous_application | 1 670 214 |
| POS_CASH_balance | 10 001 358 |
| credit_card_balance | 3 840 312 |
| installments_payments | 13 605 401 |

Les données ne sont pas versionnées : les télécharger depuis Kaggle dans `data/raw/`.

## Premiers résultats (analyse exploratoire)
- **Taux de défaut de 8,07 %** (24 825 défauts sur 307 511 demandes) : classes déséquilibrées,
  les modèles seront évalués par l'AUC et le Gini plutôt que par l'exactitude.
- **Effet de l'âge monotone** : le taux de défaut passe de 11,4 % (20-29 ans) à 4,9 % (60 ans et plus).
- **Stabilité des revenus et type de produit** : de 3,3 % (fonctionnaires, crédit renouvelable)
  à 9,9 % (salariés du privé, prêt personnel).
- **Valeurs manquantes** : les variables décrivant le logement sont vides à 60-70 % et seront écartées ;
  certaines absences sont informatives (âge du véhicule absent = pas de véhicule).

## Avancement
- [x] Étape 1 – Chargement SQL et analyse exploratoire
- [ ] Étape 2 – Variables d'historique client en SQL
- [ ] Étape 3 – Logit / probit et sélection des variables
- [ ] Étape 4 – Gradient boosting et comparaison
- [ ] Étape 5 – Grille de score et PD par classe
- [ ] Étape 6 – Capital Bâle IRB et provisions IFRS 9
- [ ] Étape 7 – Stress test climatique (scénarios NGFS)

## Outils
Python (pandas, DuckDB, scikit-learn, statsmodels, LightGBM), SQL, Jupyter, Git.

## Structure
- `notebooks/` : analyses pas à pas
- `sql/` : requêtes de préparation
- `src/` : fonctions réutilisables (calcul IRB, IFRS 9)
- `reports/` : note de synthèse et graphiques