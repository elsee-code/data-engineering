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
--            filtre (utilisation d'un filtre de l'annuaire), annuaire (usage de l'annuaire),
--            conversion (personnes venues sur l'annuaire, voir 3 bis.)
--   groupe : rubrique de la fiche (praticiens, marques…), paramètre du filtre (type, specialities,
--            jobs, prestations, new, remote, athome, network, reimbursment_percentage), ou usage de
--            l'annuaire (page : pages vues ; recherche, tags : pages vues où la personne a tapé ou
--            changé une recherche, ajouté un tag, voir 3. ; defilement : événements scroll de GA4,
--            page de l'annuaire défilée jusqu'à 90 % de sa hauteur), ou, pour conversion, ce que la
--            personne a fait sur l'annuaire (recherche, tags, recherche_tags, aucun) ; vide = tous
--   cle    : chemin de la fiche ou valeur du filtre (toujours remplie pour les filtres) ; vide = toutes ;
--            conversion : venus (toutes), fiche (ont ouvert une fiche depuis l'annuaire), clic (parmi
--            elles, ont cliqué vers un site partenaire)
--   detail : domaine du lien (clics) ; provenance de la vue (vues : recherche, tags, recherche_tags,
--            liste, direct) ; « page » ou « arrivee » (filtres : choisi sur la page de l'annuaire, ou
--            déjà dans l'adresse en arrivant dessus) ; vide = tous
--   jour   : vide = toute la période (sinon : total du jour, pour les courbes)
--   Ligne annuaire sans groupe ni jour : personnes = personnes venues sur l'annuaire (son nombre,
--   qui additionne les usages, ne sert pas).
--   nombre, personnes : événements et personnes distinctes ; nom : nom du partenaire (fiches)
--
-- Rapidité : chaque bloc (WITH) n'est lu qu'une fois, car BigQuery recalcule un bloc à chaque
-- lecture. L'export GA4 est donc lu une seule fois, réduit tout de suite aux pages utiles, et tous
-- les comptages sont faits en un seul GROUP BY (GROUPING SETS).
CREATE OR REPLACE TABLE FUNCTION `ga4-chemin-form.elsee_funnel.annuaire`(date_debut DATE, date_fin DATE) AS (
WITH
-- 1. L'export, lu une fois : pages vues et clics des fiches partenaires, pages vues et défilements
--    de l'annuaire
brut AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS jour,
    event_name,
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session,
    event_timestamp, batch_ordering_id, batch_page_id, batch_event_index,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS loc,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_referrer') AS ref,
    event_params
  FROM `ga4-chemin-form.analytics_383563328.events_*`
  WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d', date_debut) AND FORMAT_DATE('%Y%m%d', date_fin)
    AND event_name IN ('page_view', 'click', 'scroll')
    AND user_pseudo_id IS NOT NULL
),
evenements AS (
  SELECT * EXCEPT (event_params),
    CASE
      -- scroll : envoyé par GA4 (mesure améliorée) quand la page atteint 90 % de sa hauteur
      WHEN chemin = '/lannuaire-des-partenaires-elsee' THEN CASE event_name WHEN 'page_view' THEN 'annuaire' WHEN 'scroll' THEN 'defilement' END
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
-- 2. Recherche (q=, telle quelle) et filtres (valeurs décodées, %C3%A9 → é, + → espace, séparées
--    aux virgules ; type=Marques vaut ses quatre catégories ; type : seulement les 8 types de
--    l'annuaire) de chaque page de l'annuaire, et de la page de l'annuaire d'où vient une fiche.
--    Pour chaque événement : la page de l'annuaire vue juste avant dans la visite (avant) et la
--    première (arrivee).
filtres AS (
  SELECT *,
    LAST_VALUE(IF(genre = 'annuaire', STRUCT(recherche, valeurs), NULL) IGNORE NULLS)
      OVER (visite ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS avant,
    FIRST_VALUE(IF(genre = 'annuaire', STRUCT(recherche, valeurs), NULL) IGNORE NULLS)
      OVER (visite ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS arrivee
  FROM (
    SELECT *,
      NULLIF(REGEXP_EXTRACT(u, r'[?&]q=([^&#]*)'), '') AS recherche,
      IF(u IS NULL, NULL, ARRAY(
        SELECT DISTINCT CONCAT(p.cle, '\t', x)
        FROM UNNEST(['type', 'specialities', 'jobs', 'prestations',
                     'new', 'remote', 'athome', 'network', 'reimbursment_percentage']) AS cle,
          UNNEST([STRUCT(cle, REGEXP_EXTRACT(u, CONCAT(r'[?&]', cle, r'=([^&#]*)')) AS brut)]) AS p,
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
      )) AS valeurs
    FROM (
      -- adresse lue : la page de l'annuaire, ou celle d'où vient la fiche si c'est l'annuaire
      -- (page précédente selon GA4 : juste, même si la fiche est ouverte dans un nouvel onglet)
      SELECT *, CASE
          WHEN genre = 'annuaire' THEN loc
          WHEN genre = 'vue' AND REGEXP_CONTAINS(LOWER(ref), r'^https?://(www\.)?elsee\.care/lannuaire-des-partenaires-elsee/?([?#]|$)') THEN ref
        END AS u
      FROM evenements
      WHERE genre IS NOT NULL
    )
  )
  WINDOW visite AS (PARTITION BY user_pseudo_id, session
                    ORDER BY event_timestamp, batch_ordering_id, batch_page_id, batch_event_index)
),
-- 3. Un fait par vue de fiche, clic externe, utilisation de filtre et usage de l'annuaire.
--    Recherche et tags « de la personne » : absents de la page de référence, qui est, pour une
--    page de l'annuaire, la page de l'annuaire précédente, et pour une fiche, l'arrivée sur
--    l'annuaire. Sans page de référence (première page de l'annuaire de la visite, ou fiche sans
--    annuaire plus tôt dans la visite), ils étaient déjà dans l'adresse : ils ne comptent pas.
--    Utilisation d'un filtre : valeur absente de la page de l'annuaire précédente (type=A puis
--    type=A,B : une utilisation de A et une de B) ; sur la première page, detail = arrivee.
faits AS (
  SELECT f.jour, f.user_pseudo_id, x.*
  FROM filtres f,
    UNNEST([IF(f.genre = 'annuaire', f.avant, f.arrivee)]) AS reference,
    UNNEST([reference IS NOT NULL AND f.recherche IS NOT NULL AND f.recherche IS DISTINCT FROM reference.recherche]) AS q,
    UNNEST([reference IS NOT NULL AND EXISTS(SELECT 1 FROM UNNEST(f.valeurs) AS v
                                             WHERE NOT STARTS_WITH(v, 'type\t') AND v NOT IN UNNEST(reference.valeurs))]) AS t,
    UNNEST(CASE f.genre
      WHEN 'annuaire' THEN ARRAY_CONCAT(
        ARRAY(SELECT AS STRUCT 'filtre' AS g, SPLIT(v, '\t')[OFFSET(0)] AS a, SPLIT(v, '\t')[OFFSET(1)] AS b,
                               IF(f.avant IS NULL, 'arrivee', 'page') AS d, CAST(NULL AS STRING) AS titre, CAST(NULL AS INT64) AS ts
              FROM UNNEST(f.valeurs) AS v WHERE v NOT IN UNNEST(IFNULL(f.avant.valeurs, []))),
        -- usages : page (toute page de l'annuaire), recherche, tags
        ARRAY(SELECT AS STRUCT 'annuaire', u, CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64)
              FROM UNNEST(['page', IF(q, 'recherche', NULL), IF(t, 'tags', NULL)]) AS u WHERE u IS NOT NULL))
      WHEN 'defilement' THEN [STRUCT('annuaire' AS g, 'defilement' AS a, CAST(NULL AS STRING) AS b, CAST(NULL AS STRING) AS d,
                                     CAST(NULL AS STRING) AS titre, CAST(NULL AS INT64) AS ts)]
      -- provenance d'une vue de fiche : direct (pas depuis l'annuaire), recherche, tags,
      -- recherche_tags, ou liste (depuis l'annuaire, sans recherche ni tag de la personne)
      ELSE [STRUCT(f.genre AS g, f.rubrique AS a, f.chemin AS b,
                   CASE WHEN f.genre = 'clic' THEN f.domaine WHEN f.u IS NULL THEN 'direct'
                        WHEN q AND t THEN 'recherche_tags' WHEN q THEN 'recherche' WHEN t THEN 'tags' ELSE 'liste' END AS d,
                   IF(f.genre = 'vue', f.titre, NULL) AS titre, f.event_timestamp AS ts)]
    END) AS x
),
-- 3 bis. Conversion, par personne sur toute la période : chaque personne venue sur l'annuaire est
--    rangée selon ce qu'elle y a fait elle-même (recherche, tags, recherche_tags ou aucun) et compte
--    dans « venus », dans « fiche » si elle a ouvert une fiche depuis l'annuaire, dans « clic » si,
--    en plus, elle a cliqué vers un site partenaire depuis une fiche. Ajouté aux faits sans les relire.
avec_conversion AS (
  SELECT jour, user_pseudo_id, x.*
  FROM (
    SELECT *,
      LOGICAL_OR(g = 'annuaire' AND a = 'page') OVER personne AS p_venue,
      LOGICAL_OR(g = 'annuaire' AND a = 'recherche') OVER personne AS p_recherche,
      LOGICAL_OR(g = 'annuaire' AND a = 'tags') OVER personne AS p_tags,
      LOGICAL_OR(g = 'vue' AND d != 'direct') OVER personne AS p_fiche,
      LOGICAL_OR(g = 'clic') OVER personne AS p_clic,
      ROW_NUMBER() OVER personne AS n
    FROM faits
    WINDOW personne AS (PARTITION BY user_pseudo_id)
  ),
  UNNEST(ARRAY_CONCAT([STRUCT(g, a, b, d, titre, ts)], IF(n = 1 AND p_venue, ARRAY(
    SELECT AS STRUCT 'conversion', CASE WHEN p_recherche AND p_tags THEN 'recherche_tags' WHEN p_recherche THEN 'recherche'
                                        WHEN p_tags THEN 'tags' ELSE 'aucun' END,
      e, CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64)
    FROM UNNEST(['venus', IF(p_fiche, 'fiche', NULL), IF(p_fiche AND p_clic, 'clic', NULL)]) AS e WHERE e IS NOT NULL), []))) AS x
),
-- 4. Tous les comptages en un seul passage : par fiche ou valeur de filtre, par domaine de lien,
--    provenance de la vue ou origine du filtre, par rubrique, paramètre ou usage de l'annuaire, en
--    tout, et par jour (en tout ; par usage pour l'annuaire)
comptes AS (
  SELECT g, a, b, d, jour, COUNT(*) AS nombre, COUNT(DISTINCT user_pseudo_id) AS personnes,
    ARRAY_AGG(titre IGNORE NULLS ORDER BY ts DESC LIMIT 1)[SAFE_OFFSET(0)] AS titre
  FROM avec_conversion
  GROUP BY GROUPING SETS ((g, a, b), (g, a, b, d), (g, a), (g), (g, jour), (g, a, jour))
  -- annuaire : ni cle ni detail (lignes en double) ; filtres : seulement par valeur (la page n'en
  -- montre pas de total) ; conversion : par groupe et cle seulement ; vues et clics : pas de total
  -- par rubrique et par jour
  HAVING CASE g WHEN 'annuaire' THEN GROUPING(b) = 1
                WHEN 'conversion' THEN GROUPING(b) = 0 AND GROUPING(d) = 1 AND GROUPING(jour) = 1
                WHEN 'filtre' THEN GROUPING(b) = 0
                ELSE GROUPING(a) = 1 OR GROUPING(jour) = 1 END
)
-- 5. Nom du partenaire : titre de la dernière page vue de la fiche, sans le texte commun à la
--    rubrique ; à défaut, le dernier segment du chemin
SELECT g AS mesure, a AS groupe, b AS cle, d AS detail, jour, nombre, personnes,
  IF(g IN ('vue', 'clic') AND b IS NOT NULL AND d IS NULL, COALESCE(NULLIF(TRIM(CASE a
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
