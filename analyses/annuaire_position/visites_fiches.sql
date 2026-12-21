-- Visites des fiches partenaires, par fiche, par page précédente (onglet de l'annuaire) et par source.
-- Lecture seule sur l'export GA4. Ne renvoie que des agrégats (aucun identifiant).
-- Période : toutes les tables quotidiennes encore présentes (bac à sable : 60 jours glissants).
DECLARE date_debut STRING DEFAULT '20261022';
DECLARE date_fin   STRING DEFAULT '20261220';

WITH vues AS (
  SELECT
    user_pseudo_id,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS loc,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_referrer') AS ref
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN date_debut AND date_fin
    AND event_name = 'page_view'
),
fiches AS (
  SELECT
    RTRIM(REGEXP_EXTRACT(loc, r'^https?://[^/]+(/[^?#]*)'), '/') AS chemin,
    user_pseudo_id,
    LOWER(IFNULL(NET.HOST(ref), '')) AS hote_ref,
    LOWER(IFNULL(REGEXP_EXTRACT(loc, r'[?&]utm_medium=([^&#]*)'), '')) AS utm_medium,
    REGEXP_CONTAINS(IFNULL(ref, ''), r'^https?://(www\.)?elsee\.care/lannuaire-des-partenaires-elsee/?(\?|#|$)') AS depuis_annuaire,
    REGEXP_CONTAINS(IFNULL(ref, ''), r'[?&](q|geo|geolabel|geobox|specialities|prestations|jobs|reimbursment_percentage|new|remote|athome|network)=') AS avec_filtre,
    ref
  FROM vues
  WHERE REGEXP_CONTAINS(REGEXP_EXTRACT(loc, r'^https?://[^/]+(/[^?#]*)'),
                        r'^/(praticiens|marques|programme|annuaire-du-sport|salles-de-sport)/[^/]+/?$')
),
classees AS (
  SELECT
    chemin,
    user_pseudo_id,
    -- provenance : onglet de l'annuaire (valeur brute du paramètre type), autre filtre, ou hors annuaire
    CASE
      WHEN NOT depuis_annuaire THEN 'hors_annuaire'
      WHEN avec_filtre THEN 'annuaire_autre_filtre'
      ELSE CONCAT('onglet:', IFNULL(REGEXP_EXTRACT(ref, r'[?&]type=([^&#]*)'), ''))
    END AS prov,
    -- source détaillée des visites hors annuaire (page précédente, puis paramètre utm_medium)
    CASE
      WHEN depuis_annuaire THEN 'annuaire'
      WHEN REGEXP_CONTAINS(utm_medium, r'mail|newsletter')
        OR REGEXP_CONTAINS(hote_ref, r'^r\.[a-z0-9-]+\.elsee\.care$|mail|^com\.google\.android\.gm$')
        THEN 'emails'
      WHEN utm_medium = 'social'
        OR REGEXP_CONTAINS(hote_ref, r'facebook\.|instagram\.|linkedin\.|^t\.co$|twitter\.|x\.com$|pinterest\.|tiktok\.|youtube\.')
        THEN 'reseaux_sociaux'
      WHEN REGEXP_CONTAINS(hote_ref, r'(^|\.)google\.|(^|\.)bing\.|ecosia\.|qwant\.|duckduckgo\.|yahoo\.|(^|\.)search\.')
        THEN 'moteurs'
      WHEN REGEXP_CONTAINS(hote_ref, r'(^|\.)elsee\.care$|firebaseapp\.com$') THEN 'site_app_elsee'
      WHEN hote_ref = '' THEN 'direct'
      ELSE 'autres_sites'
    END AS src
  FROM fiches
)
-- Une ligne par (fiche, provenance, source), par (fiche, provenance) [source « toutes »] et par
-- fiche [provenance « toutes »] : utilisateurs distincts exacts à chaque niveau.
SELECT chemin,
       IF(GROUPING(prov) = 1, 'toutes', prov) AS provenance,
       IF(GROUPING(src) = 1, 'toutes', src) AS source,
       COUNT(*) AS vues,
       COUNT(DISTINCT user_pseudo_id) AS utilisateurs
FROM classees
GROUP BY GROUPING SETS ((chemin, prov, src), (chemin, prov), (chemin))
ORDER BY chemin, provenance, source;
