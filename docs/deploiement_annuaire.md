# Mettre en ligne la page « Annuaire des partenaires Elsee » (Apps Script)

Même procédure que la page du tunnel ([`deploiement_apps_script.md`](deploiement_apps_script.md)),
avec le compte **hello@elsee.care**, dans un **nouveau projet** Apps Script séparé. Trois
fichiers seulement, dans le dossier [`apps-script-annuaire/`](../apps-script-annuaire/) de la
branche `main` :

| Fichier du dépôt | Nom dans Apps Script |
|---|---|
| `apps-script-annuaire/appsscript.json` | `appsscript.json` (le manifeste) |
| `apps-script-annuaire/Code.gs` | `Code.gs` |
| `apps-script-annuaire/Page.html` | `Page.html` (+ → HTML, nommé `Page`) |

1. **Prérequis** : la fonction BigQuery `elsee_funnel.annuaire` existe (créée à partir de
   [`sql/annuaire/creer_fonction.sql`](../sql/annuaire/creer_fonction.sql), après accord).
2. **Créer le projet** (section 1 de la procédure du tunnel), nommé
   **Annuaire des partenaires Elsee**, fuseau horaire Paris, manifeste visible.
3. **Coller les trois fichiers** (section 2) et enregistrer. La rubrique **Services** doit
   afficher **BigQuery**.
4. **Vérifier** : dans `Code.gs`, exécuter **testerInstallation**. Le journal se termine par
   « Installation correcte. ».
5. **Déploiement de test** puis **publication** (sections 4 et 5) : Application Web, exécuter
   en tant que **Moi (hello@elsee.care)**, accès **Tous les utilisateurs de elsee.care**.

Pas de déclencheur ni d'alerte propre à cette page : la vérification quotidienne de la page
du tunnel signale déjà un arrêt de l'export GA4.

**Mettre à jour plus tard** : remplacer le fichier modifié dans l'éditeur, enregistrer, puis
**Déployer → Gérer les déploiements → crayon → Version : Nouvelle version → Déployer**
(l'adresse `/exec` ne change pas). Si la fonction BigQuery change, augmenter
`VERSION_CALCUL` dans `Code.gs` pour vider le cache. Si ses colonnes changent, recoller
`Code.gs` juste après l'avoir remplacée : l'ancien `Code.gs` ne sait pas lire le nouveau format.

**Aperçu sans Apps Script** (session cloud, après `scripts/activer_cle_gcp.sh`) :

```sh
env -u CLOUDSDK_AUTH_ACCESS_TOKEN bq query --project_id=ga4-chemin-form --use_legacy_sql=false --format=csv --max_rows=200000 \
  "SELECT mesure, groupe, cle, detail, FORMAT_DATE('%F', jour) AS jour, nombre, personnes, nom
   FROM \`ga4-chemin-form.elsee_funnel.annuaire\`(DATE '2026-11-23', DATE '2026-12-20')" > annuaire.csv
node scripts/apercu_annuaire.mjs annuaire.csv 2026-10-22 2026-12-20 apercu.html
```
