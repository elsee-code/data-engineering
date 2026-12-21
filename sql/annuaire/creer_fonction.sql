-- Création de la fonction de table elsee_funnel.annuaire(date_debut, date_fin)
-- Tableau de bord de l'annuaire des partenaires (page Apps Script « Annuaire Elsee »).
-- À lancer seulement après validation (écriture dans elsee_funnel).
-- Lecture seule sur l'export GA4. Ne renvoie que des totaux : aucun identifiant de personne.
-- Règles : docs/regles_annuaire.md.
-- Exemple : SELECT * FROM `ga4-chemin-form.elsee_funnel.annuaire`(DATE '2026-12-14', DATE '2026-12-20')
--
-- Lignes renvoyées (genre, categorie, cle, libelle, jour, vues, personnes, clics, personnes_clic) :
--   fiche  : une fiche partenaire (categorie = rubrique, cle = chemin, libelle = nom du partenaire) :
--            vues, personnes, clics vers des liens externes, personnes ayant cliqué
--   lien   : clics vers un site externe depuis une fiche (cle = chemin, libelle = domaine du lien)
--   filtre : un filtre de l'annuaire (categorie = type ou specialities, cle = valeur) :
--            vues = utilisations (ajouts du filtre), personnes
--   total  : totaux de la période (categorie = rubrique de fiches, « fiches » pour toutes, ou
--            « filtres ») ; jour renseigné : le même total, jour par jour (courbes)
CREATE OR REPLACE TABLE FUNCTION `ga4-chemin-form.elsee_funnel.annuaire`(date_debut DATE, date_fin DATE) AS (
WITH
ev AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS jour,
    event_name,
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session,
    event_timestamp, batch_ordering_id, batch_page_id, batch_event_index,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS loc,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title') AS titre,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'outbound') AS outbound,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'link_domain') AS link_domain,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'link_url') AS link_url
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d', date_debut) AND FORMAT_DATE('%Y%m%d', date_fin)
    AND event_name IN ('page_view', 'click')
    AND user_pseudo_id IS NOT NULL
),
pages AS (
  SELECT ev.*,
    LOWER(NET.HOST(loc)) AS hote,
    RTRIM(LOWER(REGEXP_EXTRACT(loc, r'^https?://[^/?#]+(/[^?#]*)')), '/') AS chemin
  FROM ev
),
-- Fiches partenaires : www.elsee.care/<rubrique>/<partenaire>
fiches_ev AS (
  SELECT *, REGEXP_EXTRACT(chemin, r'^/([^/]+)/') AS rubrique
  FROM pages
  WHERE hote IN ('elsee.care', 'www.elsee.care')
    AND REGEXP_CONTAINS(chemin, r'^/(praticiens|marques|programme|annuaire-du-sport|salles-de-sport)/[^/]+$')
),
vues AS (SELECT * FROM fiches_ev WHERE event_name = 'page_view'),
clics AS (
  SELECT *, REGEXP_REPLACE(LOWER(COALESCE(NULLIF(link_domain, ''), NET.HOST(link_url), '?')), r'^www\.', '') AS domaine
  FROM fiches_ev WHERE event_name = 'click' AND outbound = 'true'
),
-- Nom du partenaire : titre de la dernière page vue, sans le texte commun à la rubrique
noms AS (
  SELECT chemin, ANY_VALUE(rubrique) AS rubrique,
    ARRAY_AGG(titre IGNORE NULLS ORDER BY event_timestamp DESC LIMIT 1)[SAFE_OFFSET(0)] AS titre
  FROM vues GROUP BY chemin
),
par_fiche AS (
  SELECT
    COALESCE(v.chemin, c.chemin) AS chemin,
    COALESCE(v.rubrique, c.rubrique) AS rubrique,
    IFNULL(v.vues, 0) AS vues, IFNULL(v.personnes, 0) AS personnes,
    IFNULL(c.clics, 0) AS clics, IFNULL(c.personnes_clic, 0) AS personnes_clic
  FROM (SELECT chemin, ANY_VALUE(rubrique) AS rubrique, COUNT(*) AS vues, COUNT(DISTINCT user_pseudo_id) AS personnes
        FROM vues GROUP BY chemin) v
  FULL JOIN (SELECT chemin, ANY_VALUE(rubrique) AS rubrique, COUNT(*) AS clics, COUNT(DISTINCT user_pseudo_id) AS personnes_clic
             FROM clics GROUP BY chemin) c
  USING (chemin)
),
-- Annuaire : pages vues de www.elsee.care/lannuaire-des-partenaires-elsee, dans l'ordre de la visite
annuaire AS (
  SELECT jour, user_pseudo_id, session, loc,
    ROW_NUMBER() OVER (PARTITION BY user_pseudo_id, session
                       ORDER BY event_timestamp, batch_ordering_id, batch_page_id, batch_event_index) AS rang
  FROM pages
  WHERE event_name = 'page_view' AND hote IN ('elsee.care', 'www.elsee.care')
    AND chemin = '/lannuaire-des-partenaires-elsee'
),
-- Valeurs des filtres type et specialities : décodées (%C3%A9 → é, + → espace), séparées aux virgules ;
-- l'ancienne valeur type=Marques vaut les quatre catégories de produits.
valeurs AS (
  SELECT a.user_pseudo_id, a.session, a.rang, p.cle,
    COALESCE(SAFE_CONVERT_BYTES_TO_STRING(ARRAY_TO_STRING(ARRAY(
      SELECT IF(LENGTH(t) = 3 AND STARTS_WITH(t, '%'), FROM_HEX(SUBSTR(t, 2)), CAST(t AS BYTES))
      FROM UNNEST(REGEXP_EXTRACT_ALL(REPLACE(p.brut, '+', ' '), r'%[0-9A-Fa-f]{2}|%|[^%]+')) AS t WITH OFFSET o
      ORDER BY o), b'')), p.brut) AS texte
  FROM annuaire a,
    UNNEST([STRUCT('type' AS cle, REGEXP_EXTRACT(a.loc, r'[?&]type=([^&#]*)') AS brut),
            STRUCT('specialities', REGEXP_EXTRACT(a.loc, r'[?&]specialities=([^&#]*)'))]) AS p
  WHERE IFNULL(p.brut, '') != ''
),
jetons AS (
  SELECT v.user_pseudo_id, v.session, v.rang, CONCAT(v.cle, '\t', x) AS jeton
  FROM valeurs v, UNNEST(SPLIT(v.texte, ',')) AS s,
    UNNEST(IF(v.cle = 'type' AND TRIM(s) = 'Marques',
              ['Compléments alimentaires', 'Cosmétiques', 'Soins & protections', 'Matériel & santé connectée'],
              [TRIM(s)])) AS x
  WHERE x != ''
    -- type : seulement les 8 types de l'annuaire (une adresse avec une faute, comme
    -- « Applications et programme », est ignorée)
    AND (v.cle != 'type' OR x IN ('Thérapeutes', 'Compléments alimentaires', 'Cosmétiques', 'Soins & protections',
                                  'Matériel & santé connectée', 'Applications et programmes', 'Sports',
                                  'Salons esthétiques / Centres bien-être'))
),
etats AS (
  SELECT a.jour, a.user_pseudo_id, a.session, a.rang, IFNULL(j.filtres, []) AS filtres
  FROM annuaire a
  LEFT JOIN (SELECT user_pseudo_id, IFNULL(session, -1) AS s, rang, ARRAY_AGG(DISTINCT jeton) AS filtres
             FROM jetons GROUP BY 1, 2, 3) j
    ON a.user_pseudo_id = j.user_pseudo_id AND IFNULL(a.session, -1) = j.s AND a.rang = j.rang
),
-- Une utilisation = chaque valeur présente sur une page de l'annuaire dont la combinaison de filtres
-- (type et specialities) diffère de celle de la page de l'annuaire vue juste avant dans la même visite.
ajouts AS (
  SELECT e.jour, e.user_pseudo_id, SPLIT(f, '\t')[OFFSET(0)] AS cle, SPLIT(f, '\t')[OFFSET(1)] AS valeur
  FROM (SELECT *, LAG(combinaison) OVER (PARTITION BY user_pseudo_id, session ORDER BY rang) AS avant
        FROM (SELECT *, ARRAY_TO_STRING(ARRAY(SELECT x FROM UNNEST(filtres) AS x ORDER BY x), '\n') AS combinaison
              FROM etats)) e,
    UNNEST(e.filtres) AS f
  WHERE e.combinaison != IFNULL(e.avant, '')
)
SELECT 'fiche' AS genre, f.rubrique AS categorie, f.chemin AS cle,
  COALESCE(NULLIF(TRIM(CASE f.rubrique
      WHEN 'praticiens' THEN REGEXP_EXTRACT(n.titre, r'^(.*?)\s*\|\s*rembours')
      WHEN 'marques' THEN REGEXP_EXTRACT(n.titre, r'(?i)^Elsee rembourse\s+(.*?)\s*\(minimum')
      WHEN 'programme' THEN REGEXP_EXTRACT(n.titre, r'(?i)^Remboursement\s+(.*?)\s+avec elsee')
      WHEN 'annuaire-du-sport' THEN REGEXP_EXTRACT(n.titre, r'(?i)^Le sport chez\s+(.*?)\s+rembours')
      -- ces titres répètent souvent le nom (« Primal Moves Primal Moves ») : on n'en garde qu'un
      WHEN 'salles-de-sport' THEN (SELECT IF(MOD(LENGTH(x), 2) = 1 AND SUBSTR(x, DIV(LENGTH(x) + 1, 2), 1) = ' '
                                               AND SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)) = SUBSTR(x, DIV(LENGTH(x) + 3, 2)),
                                             SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)), x)
                                   FROM UNNEST([REGEXP_EXTRACT(n.titre, r'(?i)^Vos cours de sports? chez\s+(.*?)\s+rembours')]) AS x)
    END), ''), INITCAP(REPLACE(REGEXP_EXTRACT(f.chemin, r'/([^/]+)$'), '-', ' '))) AS libelle,
  CAST(NULL AS DATE) AS jour, f.vues, f.personnes, f.clics, f.personnes_clic
FROM par_fiche f LEFT JOIN noms n USING (chemin)
UNION ALL
SELECT 'lien', rubrique, chemin, domaine, NULL, NULL, NULL, COUNT(*), COUNT(DISTINCT user_pseudo_id)
FROM clics GROUP BY rubrique, chemin, domaine
UNION ALL
SELECT 'filtre', cle, valeur, NULL, NULL, COUNT(*), COUNT(DISTINCT user_pseudo_id), NULL, NULL
FROM ajouts GROUP BY cle, valeur
UNION ALL
-- Totaux des fiches (vues et clics), par rubrique et pour toutes, sur la période et par jour
SELECT 'total', COALESCE(v.rub, c.rub), NULL, NULL, COALESCE(v.jr, c.jr),
  IFNULL(v.vues, 0), IFNULL(v.personnes, 0), IFNULL(c.clics, 0), IFNULL(c.personnes_clic, 0)
FROM (SELECT IF(GROUPING(rubrique) = 1, 'fiches', rubrique) AS rub, IF(GROUPING(jour) = 1, NULL, jour) AS jr,
             COUNT(*) AS vues, COUNT(DISTINCT user_pseudo_id) AS personnes
      FROM vues GROUP BY GROUPING SETS ((rubrique), (), (rubrique, jour), (jour))) v
FULL JOIN (SELECT IF(GROUPING(rubrique) = 1, 'fiches', rubrique) AS rub, IF(GROUPING(jour) = 1, NULL, jour) AS jr,
                  COUNT(*) AS clics, COUNT(DISTINCT user_pseudo_id) AS personnes_clic
           FROM clics GROUP BY GROUPING SETS ((rubrique), (), (rubrique, jour), (jour))) c
  ON v.rub = c.rub AND IFNULL(v.jr, DATE '1970-01-01') = IFNULL(c.jr, DATE '1970-01-01')
UNION ALL
-- Totaux des filtres : utilisations et personnes ayant utilisé au moins un filtre
SELECT 'total', 'filtres', NULL, NULL, IF(GROUPING(jour) = 1, NULL, jour), COUNT(*), COUNT(DISTINCT user_pseudo_id), NULL, NULL
FROM ajouts GROUP BY GROUPING SETS ((), (jour))
)
