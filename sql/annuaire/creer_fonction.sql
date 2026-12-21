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
--   filtre : un filtre de l'annuaire (categorie = paramètre de l'adresse : type, specialities, jobs,
--            prestations, new, remote, athome, network, reimbursment_percentage ; cle = valeur) :
--            vues = utilisations (ajouts du filtre), personnes
--   filtre_page : la même chose, seulement pour les filtres choisis sur la page de l'annuaire (pas
--            ceux déjà présents dans l'adresse en arrivant sur l'annuaire)
--   total  : totaux de la période (categorie = rubrique de fiches, « fiches » pour toutes, ou
--            « filtres ») ; jour renseigné : le même total, jour par jour (courbes)
--
-- Rapidité : chaque bloc (WITH) n'est lu qu'une fois, car BigQuery recalcule un bloc à chaque
-- lecture. L'export GA4 est donc lu une seule fois, réduit tout de suite aux pages utiles, et tous
-- les comptages sont faits en un seul GROUP BY (GROUPING SETS), mis en forme à la fin.
CREATE OR REPLACE TABLE FUNCTION `ga4-chemin-form.elsee_funnel.annuaire`(date_debut DATE, date_fin DATE) AS (
WITH
-- 1. L'export, lu une fois : pages vues et clics des fiches partenaires et de l'annuaire
brut AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS jour,
    event_name,
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session,
    event_timestamp, batch_ordering_id, batch_page_id, batch_event_index,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS loc,
    event_params
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d', date_debut) AND FORMAT_DATE('%Y%m%d', date_fin)
    AND event_name IN ('page_view', 'click')
    AND user_pseudo_id IS NOT NULL
),
evenements AS (
  SELECT * EXCEPT (event_params),
    CASE
      WHEN chemin = '/lannuaire-des-partenaires-elsee' THEN IF(event_name = 'page_view', 'annuaire', NULL)
      WHEN event_name = 'page_view' THEN 'vue'
      WHEN (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'outbound') = 'true' THEN 'clic'
    END AS genre,
    REGEXP_EXTRACT(chemin, r'^/([^/]+)/') AS rubrique,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title') AS titre,
    REGEXP_REPLACE(LOWER(COALESCE(
      NULLIF((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'link_domain'), ''),
      NET.HOST((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'link_url')), '?')), r'^www\.', '') AS domaine
  FROM (
    SELECT *, RTRIM(LOWER(REGEXP_EXTRACT(loc, r'^https?://[^/?#]+(/[^?#]*)')), '/') AS chemin
    FROM brut
    WHERE LOWER(NET.HOST(loc)) IN ('elsee.care', 'www.elsee.care')
  )
  WHERE chemin = '/lannuaire-des-partenaires-elsee'
     OR REGEXP_CONTAINS(chemin, r'^/(praticiens|marques|programme|annuaire-du-sport|salles-de-sport)/[^/]+$')
),
-- 2. Filtres de chaque page de l'annuaire (type, specialities, jobs, prestations et les options
--    new, remote, athome, network, reimbursment_percentage), et ceux de la page de l'annuaire
--    vue juste avant dans la visite. Valeurs décodées (%C3%A9 → é, + → espace), séparées aux
--    virgules ; type=Marques vaut les quatre catégories de produits ; type : seulement les 8 types
--    de l'annuaire (une adresse avec une faute, comme « Applications et programme », est ignorée).
filtres AS (
  SELECT *, LAG(valeurs) OVER (PARTITION BY user_pseudo_id, session, genre
                               ORDER BY event_timestamp, batch_ordering_id, batch_page_id, batch_event_index) AS avant
  FROM (
    SELECT *,
      IF(genre = 'annuaire', ARRAY(
        SELECT DISTINCT CONCAT(p.cle, '\t', x)
        FROM UNNEST(['type', 'specialities', 'jobs', 'prestations',
                     'new', 'remote', 'athome', 'network', 'reimbursment_percentage']) AS cle,
          UNNEST([STRUCT(cle, REGEXP_EXTRACT(loc, CONCAT(r'[?&]', cle, r'=([^&#]*)')) AS brut)]) AS p,
          UNNEST([COALESCE(SAFE_CONVERT_BYTES_TO_STRING(ARRAY_TO_STRING(ARRAY(
            SELECT IF(LENGTH(t) = 3 AND STARTS_WITH(t, '%'), FROM_HEX(SUBSTR(t, 2)), CAST(t AS BYTES))
            FROM UNNEST(REGEXP_EXTRACT_ALL(REPLACE(p.brut, '+', ' '), r'%[0-9A-Fa-f]{2}|%|[^%]+')) AS t WITH OFFSET o
            ORDER BY o), b'')), p.brut)]) AS texte,
          UNNEST(SPLIT(texte, ',')) AS s,
          UNNEST(IF(p.cle = 'type' AND TRIM(s) = 'Marques',
                    ['Compléments alimentaires', 'Cosmétiques', 'Soins & protections', 'Matériel & santé connectée'],
                    [TRIM(s)])) AS x
        WHERE IFNULL(p.brut, '') != '' AND x != ''
          AND (p.cle != 'type' OR x IN ('Thérapeutes', 'Compléments alimentaires', 'Cosmétiques', 'Soins & protections',
                                        'Matériel & santé connectée', 'Applications et programmes', 'Sports',
                                        'Salons esthétiques / Centres bien-être'))
      ), NULL) AS valeurs
    FROM evenements
    WHERE genre IS NOT NULL
  )
),
-- 3. Un fait par vue de fiche, par clic externe et par utilisation de filtre. Une utilisation = une
--    valeur présente sur une page de l'annuaire et absente de la page de l'annuaire vue juste avant
--    dans la même visite (seules les valeurs ajoutées comptent : type=A puis type=A,B compte une
--    utilisation de A et une de B). Sur la première page de l'annuaire de la visite, les filtres étaient
--    déjà dans l'adresse en arrivant (lien, onglet du menu, e-mail…) : ils comptent, mais à part (d).
faits AS (
  SELECT f.jour, f.user_pseudo_id, x.*
  FROM filtres f,
    UNNEST(IF(f.genre = 'annuaire',
      ARRAY(SELECT AS STRUCT 'filtre' AS g, SPLIT(v, '\t')[OFFSET(0)] AS a, SPLIT(v, '\t')[OFFSET(1)] AS b,
                             -- choisi sur la page de l'annuaire, ou déjà dans l'adresse en arrivant dessus
                             IF(f.avant IS NULL, 'arrivee', 'page') AS d, CAST(NULL AS STRING) AS titre, CAST(NULL AS INT64) AS ts
            FROM UNNEST(f.valeurs) AS v WHERE v NOT IN UNNEST(IFNULL(f.avant, []))),
      [STRUCT(f.genre AS g, f.rubrique AS a, f.chemin AS b, IF(f.genre = 'clic', f.domaine, NULL) AS d,
              IF(f.genre = 'vue', f.titre, NULL) AS titre, f.event_timestamp AS ts)])) AS x
),
-- 4. Tous les comptages en un seul passage
comptes AS (
  SELECT g, a, b, d, jour,
    GROUPING(a) AS sans_a, GROUPING(b) AS sans_b, GROUPING(d) AS sans_d, GROUPING(jour) AS sans_jour,
    COUNT(*) AS n, COUNT(DISTINCT user_pseudo_id) AS personnes,
    ARRAY_AGG(titre IGNORE NULLS ORDER BY ts DESC LIMIT 1)[SAFE_OFFSET(0)] AS titre
  FROM faits
  GROUP BY GROUPING SETS ((g, a, b), (g, a, b, d), (g, a), (g), (g, a, jour), (g, jour))
),
-- 5. Mise en forme : une ligne par fiche (vues et clics réunis), par lien, par filtre, par total
lignes AS (
  SELECT
    CASE
      WHEN sans_jour = 0 OR sans_a = 1 OR (sans_b = 1 AND g != 'filtre') THEN 'total'
      WHEN sans_d = 0 AND g = 'filtre' THEN 'filtre_page'
      WHEN sans_d = 0 THEN 'lien'
      WHEN g = 'filtre' THEN 'filtre'
      ELSE 'fiche'
    END AS genre,
    CASE WHEN sans_a = 1 THEN IF(g = 'filtre', 'filtres', 'fiches') ELSE a END AS categorie,
    IF(sans_b = 1, NULL, b) AS cle,
    IF(sans_d = 1, NULL, d) AS domaine,
    IF(sans_jour = 1, NULL, jour) AS jour,
    g, n, personnes, titre
  FROM comptes
  WHERE NOT (g = 'vue' AND sans_d = 0 AND sans_b = 0)      -- (g, a, b, d) ne sert qu'aux clics
    AND NOT (g = 'filtre' AND sans_d = 0 AND d = 'arrivee') -- seule la part « sur la page » est gardée
    AND NOT (g = 'filtre' AND sans_a = 0 AND sans_b = 1)   -- pas de total par paramètre de filtre
)
SELECT genre, categorie, cle,
  CASE genre
    WHEN 'lien' THEN domaine
    WHEN 'fiche' THEN COALESCE(NULLIF(TRIM(CASE categorie
        WHEN 'praticiens' THEN REGEXP_EXTRACT(titre, r'^(.*?)\s*\|\s*rembours')
        WHEN 'marques' THEN REGEXP_EXTRACT(titre, r'(?i)^Elsee rembourse\s+(.*?)\s*\(minimum')
        WHEN 'programme' THEN REGEXP_EXTRACT(titre, r'(?i)^Remboursement\s+(.*?)\s+avec elsee')
        WHEN 'annuaire-du-sport' THEN REGEXP_EXTRACT(titre, r'(?i)^Le sport chez\s+(.*?)\s+rembours')
        -- ces titres répètent souvent le nom (« Primal Moves Primal Moves ») : on n'en garde qu'un
        WHEN 'salles-de-sport' THEN (SELECT IF(MOD(LENGTH(x), 2) = 1 AND SUBSTR(x, DIV(LENGTH(x) + 1, 2), 1) = ' '
                                                 AND SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)) = SUBSTR(x, DIV(LENGTH(x) + 3, 2)),
                                               SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)), x)
                                     FROM UNNEST([REGEXP_EXTRACT(titre, r'(?i)^Vos cours de sports? chez\s+(.*?)\s+rembours')]) AS x)
      END), ''), INITCAP(REPLACE(REGEXP_EXTRACT(cle, r'/([^/]+)$'), '-', ' ')))
  END AS libelle,
  jour, vues, personnes, clics, personnes_clic
FROM (
  SELECT genre, categorie, cle, domaine, jour, MAX(titre) AS titre,
    IF(genre = 'lien', NULL, SUM(IF(g IN ('vue', 'filtre'), n, 0))) AS vues,
    IF(genre = 'lien', NULL, SUM(IF(g IN ('vue', 'filtre'), personnes, 0))) AS personnes,
    IF(genre IN ('filtre', 'filtre_page') OR categorie = 'filtres', NULL, SUM(IF(g = 'clic', n, 0))) AS clics,
    IF(genre IN ('filtre', 'filtre_page') OR categorie = 'filtres', NULL, SUM(IF(g = 'clic', personnes, 0))) AS personnes_clic
  FROM lignes
  GROUP BY genre, categorie, cle, domaine, jour
)
)
