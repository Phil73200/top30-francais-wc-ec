-- Écart au 30e de la 1re manche + dossards 31+ dans le top 30, avec nation, place en M1 et nom de chaque dossard
-- Liste des dossards 31+ au format « dossard nation place NOM Prénom », ex. « 35 NOR 7 DUPONT Jean »
-- Coupe d'Europe (EC), SL et GS, saison 2026, hommes
-- Base FISmainDB : A_raceal (courses alpines), A_resultal (résultats alpins)
-- Pour les femmes : remplacer 'M' par 'W' ; pour une autre saison : changer 2026

WITH params AS (
  SELECT 2026 AS saison, 'M' AS sexe
),
courses AS (
  SELECT r.Raceid, r.Racedate, r.Place, r.Nationcode, r.Racecodex, r.Disciplinecode
  FROM FISmainDB.A_raceal r
  CROSS JOIN params p
  WHERE r.Seasoncode     = p.saison
    AND r.Catcode        = 'EC'
    AND r.Gender         = p.sexe
    AND r.Disciplinecode IN ('SL','GS')
),
m1 AS (
  -- uniquement les coureurs classés en M1 (ayant un temps)
  SELECT res.Raceid, res.Bib, res.Nationcode AS nat_coureur,
         CONCAT(UPPER(comp.Lastname), ' ', comp.Firstname) AS nom,
         CASE WHEN LOCATE(':', res.Timer1) > 0
              THEN SUBSTRING_INDEX(res.Timer1, ':', 1) * 60
                 + CAST(SUBSTRING_INDEX(res.Timer1, ':', -1) AS DECIMAL(6,2))
              ELSE CAST(res.Timer1 AS DECIMAL(6,2))
         END AS t1
  FROM FISmainDB.A_resultal res
  JOIN courses c USING (Raceid)
  LEFT JOIN FISmainDB.A_competitor comp ON comp.Competitorid = res.Competitorid
  WHERE res.Timer1 IS NOT NULL AND res.Timer1 <> ''
),
classe AS (
  SELECT m1.*,
         ROW_NUMBER() OVER (PARTITION BY Raceid ORDER BY t1, Bib) AS rn,
         RANK()       OVER (PARTITION BY Raceid ORDER BY t1)      AS place_m1,
         MIN(t1)      OVER (PARTITION BY Raceid)                 AS t_vainqueur,
         COUNT(*)     OVER (PARTITION BY Raceid)                 AS nb_classes_m1
  FROM m1
),
courses_courues AS (
  -- exclut les courses annulées : seules celles avec au moins un temps M1
  SELECT DISTINCT Raceid, nb_classes_m1, t_vainqueur FROM classe
),
seuil AS (
  SELECT Raceid, t1 AS t_30e FROM classe WHERE rn = 30
),
top30 AS (
  SELECT c.Raceid,
         COUNT(*)                                      AS nb_qualifies,
         SUM(c.Bib >= 31)                              AS nb_dossards_31_plus,
         SUM(c.Bib >= 31 AND c.nat_coureur = 'FRA')    AS nb_dossards_31_plus_FRA,
         GROUP_CONCAT(CASE WHEN c.Bib >= 31
                           THEN CONCAT(c.Bib, ' ', c.nat_coureur, ' ', c.place_m1, ' ', COALESCE(c.nom, '?'))
                      END ORDER BY c.t1 SEPARATOR ', ') AS dossards_31_plus
  FROM classe c
  JOIN seuil s USING (Raceid)
  WHERE c.t1 <= s.t_30e                         -- inclut les ex-aequo du 30e
  GROUP BY c.Raceid
)
SELECT
  DATE_FORMAT(co.Racedate, '%d/%m/%Y')                                   AS `date`,
  co.Place                                                               AS lieu,
  co.Nationcode                                                          AS nation,
  co.Racecodex                                                           AS codex,
  co.Disciplinecode                                                      AS disc,
  cc.nb_classes_m1                                                       AS `classés_M1`,
  FORMAT(cc.t_vainqueur, 2, 'fr_FR')                                     AS `temps_vainqueur_M1`,
  FORMAT(s.t_30e,        2, 'fr_FR')                                     AS `temps_30e_M1`,
  FORMAT(s.t_30e - cc.t_vainqueur, 2, 'fr_FR')                           AS `écart_30e (s)`,
  CONCAT(FORMAT(100 * (s.t_30e / cc.t_vainqueur - 1), 2, 'fr_FR'), ' %') AS `écart_30e (%)`,
  t.nb_qualifies                                                         AS `qualifiés_top30`,
  t.nb_dossards_31_plus                                                  AS `dossards_31+_dans_top30`,
  t.nb_dossards_31_plus_FRA                                              AS `dont_FRA`,
  t.dossards_31_plus                                                     AS `liste_dossards_31+`
FROM courses co
JOIN courses_courues cc USING (Raceid)
LEFT JOIN seuil s       USING (Raceid)
LEFT JOIN top30 t       USING (Raceid)
ORDER BY co.Racedate, co.Disciplinecode;
