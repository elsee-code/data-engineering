-- Création de la fonction de table elsee_funnel.annuaire(date_debut, date_fin)
-- Tableau de bord de l'annuaire des partenaires (page Apps Script « Annuaire Elsee »).
-- À lancer seulement après validation (écriture dans elsee_funnel).
-- Lecture seule sur l'export GA4. Ne renvoie que des totaux : aucun identifiant de personne.
-- Règles : docs/regles_annuaire.md.
-- Exemple : SELECT * FROM `ga4-chemin-form.elsee_funnel.annuaire`(DATE '2026-12-14', DATE '2026-12-20')
--
-- Lignes renvoyées (mesure, groupe, cle, detail, jour, nombre, personnes, nom) : les comptages tels
-- quels, mis en forme pour la page par Code.gs (mettreEnForme_).
--   mesure : vue (page vue d'une fiche), clic (clic vers un lien externe depuis une fiche),
--            filtre (utilisation d'un filtre de l'annuaire)
--   groupe : rubrique de la fiche (praticiens, marques…) ou paramètre du filtre (type, specialities,
--            jobs, prestations, new, remote, athome, network, reimbursment_percentage) ; vide = tous
--   cle    : chemin de la fiche ou valeur du filtre ; vide = toutes
--   detail : domaine du lien (clics) ; « page » ou « arrivee » (filtres : choisi sur la page de
--            l'annuaire, ou déjà dans l'adresse en arrivant dessus) ; vide = tous
--   jour   : vide = toute la période (sinon : total du jour, pour les courbes)
--   nombre, personnes : événements et personnes distinctes ; nom : nom du partenaire (fiches)
--
-- Rapidité : chaque bloc (WITH) n'est lu qu'une fois, car BigQuery recalcule un bloc à chaque
-- lecture. L'export GA4 est donc lu une seule fois, réduit tout de suite aux pages utiles, et tous
-- les comptages sont faits en un seul GROUP BY (GROUPING SETS).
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
--    déjà dans l'adresse en arrivant (lien, onglet du menu, e-mail…) : detail = arrivee, sinon page.
faits AS (
  SELECT f.jour, f.user_pseudo_id, x.*
  FROM filtres f,
    UNNEST(IF(f.genre = 'annuaire',
      ARRAY(SELECT AS STRUCT 'filtre' AS g, SPLIT(v, '\t')[OFFSET(0)] AS a, SPLIT(v, '\t')[OFFSET(1)] AS b,
                             IF(f.avant IS NULL, 'arrivee', 'page') AS d, CAST(NULL AS STRING) AS titre, CAST(NULL AS INT64) AS ts
            FROM UNNEST(f.valeurs) AS v WHERE v NOT IN UNNEST(IFNULL(f.avant, []))),
      [STRUCT(f.genre AS g, f.rubrique AS a, f.chemin AS b, IF(f.genre = 'clic', f.domaine, NULL) AS d,
              IF(f.genre = 'vue', f.titre, NULL) AS titre, f.event_timestamp AS ts)])) AS x
),
-- 4. Tous les comptages en un seul passage : par fiche ou valeur de filtre, par domaine de lien ou
--    origine du filtre, par rubrique ou paramètre, en tout, et en tout par jour
comptes AS (
  SELECT g, a, b, d, jour, COUNT(*) AS nombre, COUNT(DISTINCT user_pseudo_id) AS personnes,
    ARRAY_AGG(titre IGNORE NULLS ORDER BY ts DESC LIMIT 1)[SAFE_OFFSET(0)] AS titre
  FROM faits
  GROUP BY GROUPING SETS ((g, a, b), (g, a, b, d), (g, a), (g), (g, jour))
  HAVING NOT (g = 'vue' AND GROUPING(d) = 0) -- les vues n'ont pas de détail : ligne en double
)
-- 5. Nom du partenaire : titre de la dernière page vue de la fiche, sans le texte commun à la
--    rubrique ; à défaut, le dernier segment du chemin
SELECT g AS mesure, a AS groupe, b AS cle, d AS detail, jour, nombre, personnes,
  IF(g != 'filtre' AND b IS NOT NULL AND d IS NULL, COALESCE(NULLIF(TRIM(CASE a
      WHEN 'praticiens' THEN REGEXP_EXTRACT(titre, r'^(.*?)\s*\|\s*rembours')
      WHEN 'marques' THEN REGEXP_EXTRACT(titre, r'(?i)^Elsee rembourse\s+(.*?)\s*\(minimum')
      WHEN 'programme' THEN REGEXP_EXTRACT(titre, r'(?i)^Remboursement\s+(.*?)\s+avec elsee')
      WHEN 'annuaire-du-sport' THEN REGEXP_EXTRACT(titre, r'(?i)^Le sport chez\s+(.*?)\s+rembours')
      -- ces titres répètent souvent le nom (« Primal Moves Primal Moves ») : on n'en garde qu'un
      WHEN 'salles-de-sport' THEN (SELECT IF(MOD(LENGTH(x), 2) = 1 AND SUBSTR(x, DIV(LENGTH(x) + 1, 2), 1) = ' '
                                               AND SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)) = SUBSTR(x, DIV(LENGTH(x) + 3, 2)),
                                             SUBSTR(x, 1, DIV(LENGTH(x) - 1, 2)), x)
                                   FROM UNNEST([REGEXP_EXTRACT(titre, r'(?i)^Vos cours de sports? chez\s+(.*?)\s+rembours')]) AS x)
    END), ''), INITCAP(REPLACE(REGEXP_EXTRACT(b, r'/([^/]+)$'), '-', ' '))), NULL) AS nom
FROM comptes
)
