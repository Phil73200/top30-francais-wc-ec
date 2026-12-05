-- Dossards 31+ entrés dans le top 30 de la 1re manche, par nation
-- Coupe d'Europe (EC), SL et GS, saison 2026, hommes
-- Base FISmainDB : A_raceal (courses alpines), A_resultal (résultats alpins)
-- Pour les femmes : remplacer 'M' par 'W' ; pour une autre saison : changer 2026

WITH params AS (
  SELECT 2026 AS saison, 'M' AS sexe
),
courses AS (
  SELECT r.Raceid, r.Disciplinecode
  FROM FISmainDB.A_raceal r
  CROSS JOIN params p
  WHERE r.Seasoncode     = p.saison
    AND r.Catcode        = 'EC'
    AND r.Gender         = p.sexe
    AND r.Disciplinecode IN ('SL','GS')
),
m1 AS (
  -- uniquement les coureurs classés en M1 (ayant un temps)
  SELECT res.Raceid, c.Disciplinecode, res.Bib, res.Nationcode AS nat,
         CASE WHEN LOCATE(':', res.Timer1) > 0
              THEN SUBSTRING_INDEX(res.Timer1, ':', 1) * 60
                 + CAST(SUBSTRING_INDEX(res.Timer1, ':', -1) AS DECIMAL(6,2))
              ELSE CAST(res.Timer1 AS DECIMAL(6,2))
         END AS t1
  FROM FISmainDB.A_resultal res
  JOIN courses c USING (Raceid)
  WHERE res.Timer1 IS NOT NULL AND res.Timer1 <> ''
),
classe AS (
  SELECT m1.*,
         ROW_NUMBER() OVER (PARTITION BY Raceid ORDER BY t1, Bib) AS rn
  FROM m1
),
seuil AS (
  SELECT Raceid, t1 AS t_30e FROM classe WHERE rn = 30
),
top30 AS (
  -- tous les coureurs du top 30 de M1 (ex-aequo du 30e inclus)
  SELECT c.*
  FROM classe c
  JOIN seuil s USING (Raceid)
  WHERE c.t1 <= s.t_30e
)
SELECT
  nat                                                        AS nation,
  SUM(Bib >= 31)                                             AS `dossards_31+_top30`,
  SUM(Bib >= 31 AND Disciplinecode = 'SL')                   AS `dont_SL`,
  SUM(Bib >= 31 AND Disciplinecode = 'GS')                   AS `dont_GS`,
  CONCAT(FORMAT(100 * SUM(Bib >= 31)
         / (SELECT SUM(Bib >= 31) FROM top30), 1, 'fr_FR'), ' %') AS `part_des_31+`,
  MAX(CASE WHEN Bib >= 31 THEN Bib END)                      AS `plus_gros_dossard`,
  COUNT(*)                                                   AS `places_top30_total`,
  COUNT(DISTINCT CASE WHEN Bib >= 31 THEN Raceid END)        AS `courses_avec_un_31+`
FROM top30
GROUP BY nat
HAVING SUM(Bib >= 31) > 0
ORDER BY `dossards_31+_top30` DESC, nation;
