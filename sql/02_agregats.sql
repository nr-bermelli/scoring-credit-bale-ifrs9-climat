-- =============================================================================
-- Projet : Scoring crédit, Bâle, IFRS 9 et stress test climatique
-- Étape 2 : historique de chaque client (une ligne par client)
-- Auteur  : Nour Bermelli
-- Moteur  : DuckDB (base data/homecredit.duckdb)
--
-- Principe : chaque table d'historique est résumée au niveau client
-- (GROUP BY SK_ID_CURR), puis jointe à application_train par LEFT JOIN.
-- Résultat : table base_modele, 307 511 lignes, 144 colonnes.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. bureau : crédits extérieurs déclarés au bureau de crédit
--    Grain d'origine : un crédit extérieur. Grain final : un client.
--    Anomalie traitée : 8 418 dettes négatives (0,5 % des lignes) ramenées à 0.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE agg_bureau AS
SELECT
    SK_ID_CURR,
    COUNT(*)                                                    AS bur_nb_credits,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN 1 ELSE 0 END)   AS bur_nb_actifs,
    SUM(CASE WHEN CREDIT_ACTIVE IN ('Sold', 'Bad debt')
             THEN 1 ELSE 0 END)                                 AS bur_nb_vendus_pertes,
    SUM(GREATEST(COALESCE(AMT_CREDIT_SUM_DEBT, 0), 0))          AS bur_dette_totale,
    SUM(COALESCE(AMT_CREDIT_SUM_OVERDUE, 0))                    AS bur_impaye_total,
    MAX(CREDIT_DAY_OVERDUE)                                     AS bur_max_jours_retard,
    ROUND(AVG(-DAYS_CREDIT) / 365.25, 2)                        AS bur_anciennete_moy
FROM bureau
GROUP BY SK_ID_CURR;


-- -----------------------------------------------------------------------------
-- 2. bureau_balance : statut mensuel des crédits extérieurs
--    Deux niveaux : mois -> crédit (SK_ID_BUREAU), puis crédit -> client.
--    STATUS : 0 = à jour ; 1 à 5 = retard croissant ; C = clôturé ; X = inconnu.
--    Dénominateur : mois au statut connu et crédit ouvert (C et X exclus).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE agg_bureau_balance AS
WITH par_credit AS (
    SELECT
        SK_ID_BUREAU,
        SUM(CASE WHEN STATUS IN ('0','1','2','3','4','5') THEN 1 ELSE 0 END) AS nb_mois_connus,
        SUM(CASE WHEN STATUS IN ('1','2','3','4','5')     THEN 1 ELSE 0 END) AS nb_mois_retard,
        MAX(CASE WHEN STATUS IN ('2','3','4','5')         THEN 1 ELSE 0 END) AS retard_30j
    FROM bureau_balance
    GROUP BY SK_ID_BUREAU
)
SELECT
    b.SK_ID_CURR,
    COUNT(*)                                                                  AS bb_nb_credits_suivis,
    ROUND(SUM(p.nb_mois_retard) * 1.0 / NULLIF(SUM(p.nb_mois_connus), 0), 4)  AS bb_part_mois_retard,
    MAX(p.retard_30j)                                                         AS bb_retard_30j_plus
FROM par_credit p
INNER JOIN bureau b ON p.SK_ID_BUREAU = b.SK_ID_BUREAU
GROUP BY b.SK_ID_CURR;


-- -----------------------------------------------------------------------------
-- 3. previous_application : demandes passées chez Home Credit
--    Un seul niveau (SK_ID_CURR présent directement).
--    AMT_APPLICATION (montant demandé) existe aussi pour les refus.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE agg_prev AS
SELECT
    SK_ID_CURR,
    COUNT(*)                                                                AS prev_nb_demandes,
    SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Refused' THEN 1 ELSE 0 END)       AS prev_nb_refus,
    ROUND(AVG(CASE WHEN NAME_CONTRACT_STATUS = 'Refused' THEN 1 ELSE 0 END), 4)
                                                                            AS prev_taux_refus,
    ROUND(AVG(AMT_APPLICATION), 0)                                          AS prev_montant_moy
FROM previous_application
GROUP BY SK_ID_CURR;


-- -----------------------------------------------------------------------------
-- 4. installments_payments : remboursements des crédits Home Credit passés
--    Piège : une échéance payée en plusieurs fois occupe plusieurs lignes
--    (13 605 401 lignes pour 12 951 918 échéances).
--    Deux niveaux : ligne -> échéance (clé composite), puis échéance -> client.
--    Montant dû pris une fois (MAX), paiements additionnés (SUM),
--    retard mesuré sur le dernier paiement.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE agg_inst AS
WITH par_echeance AS (
    SELECT
        SK_ID_CURR,
        MAX(AMT_INSTALMENT)                                         AS montant_du,
        SUM(COALESCE(AMT_PAYMENT, 0))                               AS montant_paye,
        GREATEST(MAX(DAYS_ENTRY_PAYMENT) - MAX(DAYS_INSTALMENT), 0) AS jours_retard
    FROM installments_payments
    GROUP BY SK_ID_CURR, SK_ID_PREV, NUM_INSTALMENT_VERSION, NUM_INSTALMENT_NUMBER
)
SELECT
    SK_ID_CURR,
    COUNT(*)                                                     AS inst_nb_echeances,
    ROUND(AVG(CASE WHEN jours_retard > 0 THEN 1 ELSE 0 END), 4)  AS inst_part_retard,
    MAX(jours_retard)                                            AS inst_retard_max_jours,
    ROUND(SUM(GREATEST(montant_du - montant_paye, 0)), 0)        AS inst_montant_impaye
FROM par_echeance
GROUP BY SK_ID_CURR;


-- -----------------------------------------------------------------------------
-- 5. base_modele : application_train + 4 résumés + indicateurs d'absence
--    Chaque table agrégée a une ligne par client : les LEFT JOIN ne perdent
--    ni ne dupliquent aucun client (contrôle : 307 511 lignes, 24 825 défauts).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE base_modele AS
SELECT
    a.*,
    b.*  EXCLUDE (SK_ID_CURR),
    bb.* EXCLUDE (SK_ID_CURR),
    p.*  EXCLUDE (SK_ID_CURR),
    i.*  EXCLUDE (SK_ID_CURR),
    CASE WHEN b.SK_ID_CURR  IS NULL THEN 1 ELSE 0 END AS flag_sans_bureau,
    CASE WHEN bb.SK_ID_CURR IS NULL THEN 1 ELSE 0 END AS flag_sans_suivi_mensuel,
    CASE WHEN p.SK_ID_CURR  IS NULL THEN 1 ELSE 0 END AS flag_sans_prev,
    CASE WHEN i.SK_ID_CURR  IS NULL THEN 1 ELSE 0 END AS flag_sans_inst
FROM application_train a
LEFT JOIN agg_bureau         b  ON a.SK_ID_CURR = b.SK_ID_CURR
LEFT JOIN agg_bureau_balance bb ON a.SK_ID_CURR = bb.SK_ID_CURR
LEFT JOIN agg_prev           p  ON a.SK_ID_CURR = p.SK_ID_CURR
LEFT JOIN agg_inst           i  ON a.SK_ID_CURR = i.SK_ID_CURR;


-- -----------------------------------------------------------------------------
-- 6. Export Parquet (chemin relatif au dossier notebooks/)
-- -----------------------------------------------------------------------------
COPY base_modele TO '../data/base_modele.parquet' (FORMAT PARQUET);
