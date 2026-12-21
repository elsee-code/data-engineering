# Annuaire : position d'un partenaire et visites de sa fiche

Analyse ponctuelle (décembre 2026), hors du projet tunnel. Compte rendu dans Notion :
« Annuaire : position d'un partenaire et visites de sa fiche ».

## Données

- **Ordre d'affichage** : rejoué dans Algolia (`elsee_index`) avec la requête de la liste principale
  de `/lannuaire-des-partenaires-elsee` (fichier `algolia-search.js` du dépôt elsee-webflow) :
  recherche vide, `NOT show_search:true`, filtre de type selon l'onglet, 48 cartes puis « Voir plus ».
- **Visites** : export GA4 dans BigQuery (`analytics_383563328`, lecture seule, 60 jours glissants),
  agrégats par fiche et par page précédente. Aucun identifiant ne sort de BigQuery.

## Relancer

```sh
# 1. Ordre Algolia (clé de recherche publique du site, à passer par variable d'environnement)
ALGOLIA_SEARCH_KEY=… python3 ordre_algolia.py ordre.csv

# 2. Visites GA4 (garder seulement le tableau de la dernière instruction du script)
bq query --project_id=ga4-chemin-form --use_legacy_sql=false --format=csv --max_rows=200000 \
  < visites_fiches.sql | sed -n '/^chemin,provenance/,$p' > visites.csv
bq query --project_id=ga4-chemin-form --use_legacy_sql=false --format=csv --max_rows=200000 \
  < visites_fiches_par_jour.sql | sed -n '/^jour,chemin/,$p' > visites_par_jour.csv

# 3. Analyse et graphiques (pip install scipy matplotlib numpy)
python3 analyse.py ordre.csv visites.csv visites_par_jour.csv sortie/
```

Les dates sont en tête des fichiers SQL et de `analyse.py` (`DEBUT`, `FIN`) : les aligner sur les
tables quotidiennes encore présentes. Les CSV produits ne sont pas versionnés.

## Hypothèses

- `ranking` est fixé à la main et n'a pas changé sur la période (confirmé par Eglantine).
- `network_new` vaut vrai pendant ~31 jours après `network_entry_date` (observé dans l'index).
- Le départage d'Algolia entre partenaires à égalité est stable.
