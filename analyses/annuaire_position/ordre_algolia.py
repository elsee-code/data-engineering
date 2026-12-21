"""Rejoue l'ordre d'affichage de l'annuaire (/lannuaire-des-partenaires-elsee) dans Algolia.

Même requête que la liste principale du site (algolia-search.js du dépôt elsee-webflow) :
recherche vide, filtre « NOT show_search:true », filtre de type disjonctif selon l'onglet.
Le site affiche 48 cartes puis « Voir plus » ; Algolia ne pagine pas au-delà de 1 000.

Clé : la clé de recherche publique du site, lue dans la variable ALGOLIA_SEARCH_KEY
(jamais écrite dans le dépôt).

Sortie : un CSV (onglet, position, objectID, chemin de la fiche, attributs de classement).
"""
import csv
import json
import os
import sys
import urllib.parse
import urllib.request

APP_ID = "DRTSPIHOUM"
INDEX = "elsee_index"
PRODUITS = ["Compléments alimentaires", "Cosmétiques", "Soins & protections", "Matériel & santé connectée"]

# onglet -> valeurs de type (vide = page sans onglet)
ONGLETS = {
    "Sans onglet": [],
    "Thérapeutes": ["Thérapeutes"],
    "Marques (4 catégories)": PRODUITS,
    "Compléments alimentaires": ["Compléments alimentaires"],
    "Cosmétiques": ["Cosmétiques"],
    "Soins & protections": ["Soins & protections"],
    "Matériel & santé connectée": ["Matériel & santé connectée"],
    "Applications et programmes": ["Applications et programmes"],
    "Sports": ["Sports"],
    "Salons esthétiques / Centres bien-être": ["Salons esthétiques / Centres bien-être"],
    "Salons + Sports": ["Salons esthétiques / Centres bien-être", "Sports"],
}


def chercher(types, page):
    corps = {
        "query": "",
        "filters": "NOT show_search:true",
        "hitsPerPage": 1000,
        "page": page,
        "analytics": False,  # ne pas fausser les statistiques Algolia
        "clickAnalytics": False,
        "attributesToRetrieve": ["url", "name", "type", "ranking", "network_new",
                                 "network_entry_date", "source_collection"],
        "attributesToHighlight": [],
    }
    if types:
        corps["facetFilters"] = [[f"type:{t}" for t in types]]
    req = urllib.request.Request(
        f"https://{APP_ID}-dsn.algolia.net/1/indexes/{urllib.parse.quote(INDEX)}/query",
        data=json.dumps(corps).encode(),
        headers={"X-Algolia-Application-Id": APP_ID,
                 "X-Algolia-API-Key": os.environ["ALGOLIA_SEARCH_KEY"],
                 "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def main(sortie):
    with open(sortie, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["onglet", "position", "nb_resultats", "objectID", "chemin", "nom", "type",
                    "ranking", "network_new", "network_entry_date", "source_collection"])
        for onglet, types in ONGLETS.items():
            rep = chercher(types, 0)
            for i, h in enumerate(rep["hits"], start=1):
                url = h.get("url") or ""
                chemin = urllib.parse.urlparse(url).path.rstrip("/") if url else ""
                t = h.get("type")
                w.writerow([onglet, i, rep["nbHits"], h["objectID"], chemin, h.get("name", ""),
                            "|".join(t) if isinstance(t, list) else (t or ""),
                            h.get("ranking", ""), h.get("network_new", ""),
                            h.get("network_entry_date", ""), h.get("source_collection", "")])
            print(f"{onglet}: {rep['nbHits']} partenaires, {len(rep['hits'])} positions récupérées",
                  file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1])
