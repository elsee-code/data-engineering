-- Visites quotidiennes des fiches partenaires, par grande provenance.
-- Sert à comparer, pour un même partenaire, son mois « nouveau » (remonté en haut de l'annuaire
-- par le tri network_new) et la suite (redescendu). Lecture seule, agrégats uniquement.
DECLARE date_debut STRING DEFAULT '20261022';
DECLARE date_fin   STRING DEFAULT '20261220';

WITH vues AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS jour,
    user_pseudo_id,
    RTRIM(REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'),
                         r'^https?://[^/]+(/[^?#]*)'), '/') AS chemin,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_referrer') AS ref
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN date_debut AND date_fin
    AND event_name = 'page_view'
)
SELECT
  jour,
  chemin,
  CASE
    WHEN NOT REGEXP_CONTAINS(IFNULL(ref, ''), r'^https?://(www\.)?elsee\.care/lannuaire-des-partenaires-elsee/?(\?|#|$)')
      THEN 'hors_annuaire'
    WHEN REGEXP_CONTAINS(ref, r'[?&](q|geo|geolabel|geobox|specialities|prestations|jobs|reimbursment_percentage|new|remote|athome|network)=')
      THEN 'annuaire_autre_filtre'
    ELSE 'annuaire_onglet'
  END AS provenance,
  COUNT(DISTINCT user_pseudo_id) AS utilisateurs
FROM vues
WHERE REGEXP_CONTAINS(chemin, r'^/(praticiens|marques|programme|annuaire-du-sport|salles-de-sport)/[^/]+$')
GROUP BY jour, chemin, provenance
ORDER BY jour, chemin, provenance;
