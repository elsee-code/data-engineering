-- Visites des fiches partenaires, par fiche et par page précédente (onglet de l'annuaire).
-- Lecture seule sur l'export GA4. Ne renvoie que des agrégats (aucun identifiant).
-- Période : toutes les tables quotidiennes encore présentes (bac à sable : 60 jours glissants).
DECLARE date_debut STRING DEFAULT '20261022';
DECLARE date_fin   STRING DEFAULT '20261220';

WITH vues AS (
  SELECT
    user_pseudo_id,
    REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'),
                   r'^https?://[^/]+(/[^?#]*)') AS chemin,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_referrer') AS ref
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN date_debut AND date_fin
    AND event_name = 'page_view'
),
fiches AS (
  SELECT
    RTRIM(chemin, '/') AS chemin,
    user_pseudo_id,
    -- provenance : onglet de l'annuaire (valeur brute du paramètre type), autre filtre, ou hors annuaire
    CASE
      WHEN NOT REGEXP_CONTAINS(IFNULL(ref, ''), r'^https?://(www\.)?elsee\.care/lannuaire-des-partenaires-elsee/?(\?|#|$)')
        THEN 'hors_annuaire'
      WHEN REGEXP_CONTAINS(ref, r'[?&](q|geo|geolabel|geobox|specialities|prestations|jobs|reimbursment_percentage|new|remote|athome|network)=')
        THEN 'annuaire_autre_filtre'
      ELSE CONCAT('onglet:', IFNULL(REGEXP_EXTRACT(ref, r'[?&]type=([^&#]*)'), ''))
    END AS prov
  FROM vues
  WHERE REGEXP_CONTAINS(chemin, r'^/(praticiens|marques|programme|annuaire-du-sport|salles-de-sport)/[^/]+/?$')
)
-- ROLLUP : une ligne par (fiche, provenance) et une ligne par fiche toutes provenances
-- (provenance « toutes »), pour des utilisateurs distincts exacts sur le total.
SELECT chemin, IF(GROUPING(prov) = 1, 'toutes', prov) AS provenance,
       COUNT(*) AS vues,
       COUNT(DISTINCT user_pseudo_id) AS utilisateurs
FROM fiches
GROUP BY ROLLUP (chemin, prov)
HAVING chemin IS NOT NULL
ORDER BY chemin, provenance;
