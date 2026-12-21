"""Corrélation entre la position d'un partenaire dans l'annuaire et les visites de sa fiche.

Entrées (produites par ordre_algolia.py et visites_fiches.sql) :
  ordre.csv    onglet, position actuelle, attributs de classement (ranking, network_new, date d'entrée)
  visites.csv  chemin de fiche, provenance (onglet de l'annuaire, autre filtre, hors annuaire, toutes),
               source (annuaire, moteurs, e-mails, site Elsee, réseaux, autres sites, direct, toutes),
               vues, utilisateurs distincts (agrégats GA4, aucun identifiant)

Méthode
- Position : l'ordre de chaque onglet est rejoué jour par jour sur la période. Le tri d'Algolia est
  ranking décroissant, puis network_new (partenaire entré dans le réseau depuis moins d'un mois), puis
  l'ordre de départage actuel. Hypothèse validée : « ranking » est fixé à la main et n'a pas bougé sur
  la période. Un partenaire n'est compté que les jours où il était dans le réseau.
- Visites : utilisateurs distincts arrivés sur la fiche depuis cet onglet (page précédente =
  l'annuaire avec ce seul filtre de type, sans recherche ni géolocalisation), ramenés à 30 jours de
  présence. Pour comparaison : tous les visiteurs de la fiche, toutes provenances, et les visiteurs
  venus d'ailleurs que l'onglet, détaillés par source.
- Mesure : corrélation de Spearman (sur les rangs, robuste aux fiches très vues), visites moyennes par
  tranche de position, et part des visites captée par les premières cartes.

- Test « même partenaire » : un nouveau partenaire est remonté pendant un mois puis redescend ; on
  compare ses visites des deux phases (test de Wilcoxon apparié), avec les visites hors annuaire
  comme témoin de l'effet nouveauté.

Usage : python3 analyse.py ordre.csv visites.csv visites_par_jour.csv dossier_sortie
"""
import csv
import datetime as dt
import json
import os
import sys
import urllib.parse
from collections import defaultdict

import matplotlib
import matplotlib.ticker

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy import stats  # noqa: E402

DEBUT = dt.date(2026, 10, 22)
FIN = dt.date(2026, 12, 20)
JOURS = [DEBUT + dt.timedelta(days=i) for i in range((FIN - DEBUT).days + 1)]
DUREE_NOUVEAU = 31  # network_new vaut vrai pendant ~1 mois (observé : vrai jusqu'à 28 j, faux dès 32 j)
LIMITE_ALGOLIA = 1000  # paginationLimitedTo : au-delà, une fiche n'est jamais affichée

PRODUITS = ["Compléments alimentaires", "Cosmétiques", "Soins & protections", "Matériel & santé connectée"]
TYPES_ONGLET = {
    "Sans onglet": frozenset(),
    "Thérapeutes": frozenset(["Thérapeutes"]),
    "Marques (4 catégories)": frozenset(PRODUITS),
    "Compléments alimentaires": frozenset(["Compléments alimentaires"]),
    "Cosmétiques": frozenset(["Cosmétiques"]),
    "Soins & protections": frozenset(["Soins & protections"]),
    "Matériel & santé connectée": frozenset(["Matériel & santé connectée"]),
    "Applications et programmes": frozenset(["Applications et programmes"]),
    "Sports": frozenset(["Sports"]),
    "Salons esthétiques / Centres bien-être": frozenset(["Salons esthétiques / Centres bien-être"]),
    "Salons + Sports": frozenset(["Salons esthétiques / Centres bien-être", "Sports"]),
}
# Sources des visiteurs qui ne viennent pas de l'onglet étudié (ordre d'affichage).
SOURCES = {
    "page_principale": "Page principale de l'annuaire (sans onglet ni filtre)",
    "autres_onglets": "Autres onglets de l'annuaire",
    "annuaire_filtres": "Annuaire avec recherche, géoloc. ou filtres",
    "moteurs": "Google et autres moteurs",
    "emails": "E-mails",
    "site_app_elsee": "Site et app Elsee",
    "reseaux_sociaux": "Réseaux sociaux",
    "autres_sites": "Autres sites",
    "direct": "Accès direct (sans page précédente)",
}
# Regroupement pour le graphique (le tableau garde le détail).
GROUPES = {
    "Page principale de l'annuaire": ["page_principale"],
    "Autres onglets et annuaire filtré": ["autres_onglets", "annuaire_filtres"],
    "Google et moteurs": ["moteurs"],
    "E-mails": ["emails"],
    "Accès direct": ["direct"],
    "Site Elsee, réseaux, autres sites": ["site_app_elsee", "reseaux_sociaux", "autres_sites"],
}
TRANCHES = [(1, 12), (13, 24), (25, 48), (49, 96), (97, 200), (201, 1000)]

# Couleurs : palette de référence de la skill dataviz (créneaux 1 et 2, validés), encres de texte.
BLEU, ORANGE, GRIS = "#257de0", "#f47230", "#9c9c9c"
TEXTE, TEXTE2, GRILLE = "#191919", "#666666", "#e6e6e6"
# Créneaux 2 à 7 de la palette de référence, dans l'ordre validé pour des barres empilées.
COULEURS_GROUPES = ["#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2"]


def provenance_vers_types(prov):
    """« onglet:<valeur brute du paramètre type> » → ensemble de types, comme le fait le site."""
    brut = urllib.parse.unquote_plus(prov[len("onglet:"):])
    types = [t for t in brut.split(",") if t]
    if "Marques" in types:  # ancienne valeur, vaut les quatre catégories de produits
        types = [t for t in types if t != "Marques"] + PRODUITS
    return frozenset(types)


def date_entree(valeur):
    if not valeur:
        return None
    v = float(valeur)
    v = v / 1000 if v > 1e11 else v
    return dt.datetime.fromtimestamp(v, dt.UTC).date()


def charger_ordre(chemin):
    onglets = defaultdict(list)
    with open(chemin, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            onglets[r["onglet"]].append({
                "position_actuelle": int(r["position"]),
                "nb_resultats": int(r["nb_resultats"]),
                "chemin": r["chemin"],
                "nom": r["nom"],
                "ranking": int(r["ranking"] or 0),
                "entree": date_entree(r["network_entry_date"]),
            })
    return onglets


def charger_visites(chemin):
    par_onglet = defaultdict(lambda: defaultdict(int))  # types -> chemin -> utilisateurs (≈ somme)
    total = defaultdict(int)  # chemin -> utilisateurs distincts toutes provenances
    hors = defaultdict(int)  # chemin -> utilisateurs venus d'ailleurs que l'annuaire (témoin)
    sources = defaultdict(int)  # provenance ou source -> vues (pour le contexte)
    detail = defaultdict(dict)  # chemin -> (provenance, source) -> utilisateurs distincts
    with open(chemin, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            u, v = int(r["utilisateurs"]), int(r["vues"])
            p, s = r["provenance"], r["source"]
            if p == "toutes":
                total[r["chemin"]] = u
                continue
            if s != "toutes":
                detail[r["chemin"]][(p, s)] = u
                if p == "hors_annuaire":
                    sources["hors_annuaire:" + s] += v
                continue
            sources["onglet" if p.startswith("onglet:") else p] += v
            if p == "hors_annuaire":
                hors[r["chemin"]] = u
            if p.startswith("onglet:"):
                par_onglet[provenance_vers_types(p)][r["chemin"]] += u
    return par_onglet, total, hors, sources, detail


def sources_hors_onglet(types, detail_fiche):
    """Visiteurs d'une fiche venus d'ailleurs que l'onglet étudié, par source (utilisateurs
    distincts par provenance et source, additionnés : un visiteur venu par deux chemins compte deux fois)."""
    res = dict.fromkeys(SOURCES, 0)
    for (p, s), u in detail_fiche.items():
        if p.startswith("onglet:"):
            if provenance_vers_types(p) == types:
                continue
            res["page_principale" if p == "onglet:" else "autres_onglets"] += u
        elif p == "annuaire_autre_filtre":
            res["annuaire_filtres"] += u
        else:
            res[s] += u
    return res


def positions_moyennes(partenaires):
    """Rejoue l'ordre chaque jour : (ranking desc, nouveau desc, départage actuel)."""
    somme, jours = defaultdict(float), defaultdict(int)
    for jour in JOURS:
        presents = [p for p in partenaires if p["entree"] is None or p["entree"] <= jour]

        def cle(p):
            nouveau = p["entree"] is not None and (jour - p["entree"]).days < DUREE_NOUVEAU
            return (-p["ranking"], 0 if nouveau else 1, p["position_actuelle"])

        for pos, p in enumerate(sorted(presents, key=cle), start=1):
            somme[p["chemin"]] += pos
            jours[p["chemin"]] += 1
            p.setdefault("pos_par_jour", {})[jour] = pos
    for p in partenaires:
        n = jours[p["chemin"]]
        p["jours_presents"] = n
        p["position_moyenne"] = somme[p["chemin"]] / n if n else None
        p["toujours_ranking0_jamais_nouveau"] = (
            p["ranking"] == 0 and n == len(JOURS)
            and (p["entree"] is None or (DEBUT - p["entree"]).days >= DUREE_NOUVEAU)
        )


def spearman(x, y):
    if len(x) < 8:
        return None, None
    r = stats.spearmanr(x, y)
    if np.isnan(r.statistic):  # série constante (aucun visiteur de cette source)
        return None, None
    return float(r.statistic), float(r.pvalue)


def analyser_onglet(nom, types, partenaires, visites_onglet, total, hors, detail):
    positions_moyennes(partenaires)
    lignes = [p for p in partenaires if p["chemin"] and p["position_moyenne"] is not None
              and p["position_moyenne"] <= LIMITE_ALGOLIA]
    for p in lignes:
        facteur = 30 / p["jours_presents"]
        p["util_onglet"] = visites_onglet.get(p["chemin"], 0)
        p["util_total"] = total.get(p["chemin"], 0)
        p["util_hors_30j"] = hors.get(p["chemin"], 0) * facteur
        p["util_onglet_30j"] = p["util_onglet"] * facteur
        p["util_total_30j"] = p["util_total"] * facteur
        p["sources"] = sources_hors_onglet(types, detail.get(p["chemin"], {}))
        p["sources_30j"] = {k: v * facteur for k, v in p["sources"].items()}
    pos = [p["position_moyenne"] for p in lignes]
    rho, pval = spearman(pos, [p["util_onglet_30j"] for p in lignes])
    rho_t, pval_t = spearman(pos, [p["util_total_30j"] for p in lignes])
    naturel = [p for p in lignes if p["toujours_ranking0_jamais_nouveau"]]
    rho_n, pval_n = spearman([p["position_moyenne"] for p in naturel], [p["util_onglet_30j"] for p in naturel])
    # Témoin : si la position ne faisait que refléter l'attrait du partenaire, ses visites venues
    # d'ailleurs (Google, e-mails…) baisseraient aussi avec la position.
    rho_h, pval_h = spearman(pos, [p["util_hors_30j"] for p in lignes])
    rho_hn, pval_hn = spearman([p["position_moyenne"] for p in naturel], [p["util_hors_30j"] for p in naturel])

    tranches = []
    for a, b in TRANCHES:
        dans = [p for p in lignes if a <= round(p["position_moyenne"]) <= b]
        if not dans:
            continue
        tranches.append({
            "tranche": f"{a}–{b}", "partenaires": len(dans),
            "util_onglet_moy_30j": float(np.mean([p["util_onglet_30j"] for p in dans])),
            "util_total_moy_30j": float(np.mean([p["util_total_30j"] for p in dans])),
            "util_hors_moy_30j": float(np.mean([p["util_hors_30j"] for p in dans])),
            "part_avec_visite_onglet": float(np.mean([p["util_onglet"] > 0 for p in dans])),
            "sources_moy_30j": {k: float(np.mean([p["sources_30j"][k] for p in dans])) for k in SOURCES},
        })
    # Visiteurs venus d'ailleurs, par source : volume et lien avec la position dans l'onglet.
    par_source = {}
    for k in SOURCES:
        rho_s, p_s = spearman(pos, [p["sources_30j"][k] for p in lignes])
        par_source[k] = {"utilisateurs": sum(p["sources"][k] for p in lignes), "spearman": rho_s, "p": p_s}
    tot_onglet = sum(p["util_onglet"] for p in lignes)
    top = lambda k: sum(p["util_onglet"] for p in lignes if p["position_moyenne"] <= k)  # noqa: E731
    return {
        "onglet": nom,
        "partenaires_dans_onglet": partenaires[0]["nb_resultats"] if partenaires else 0,
        "partenaires_analyses": len(lignes),
        "utilisateurs_depuis_onglet": tot_onglet,
        "part_top12": top(12) / tot_onglet if tot_onglet else None,
        "part_top48": top(48) / tot_onglet if tot_onglet else None,
        "part_partenaires_top48": min(48, len(lignes)) / len(lignes) if lignes else None,
        "spearman_onglet": rho, "p_onglet": pval,
        "spearman_total": rho_t, "p_total": pval_t,
        "spearman_ranking0": rho_n, "p_ranking0": pval_n, "n_ranking0": len(naturel),
        "spearman_hors": rho_h, "p_hors": pval_h,
        "spearman_hors_ranking0": rho_hn, "p_hors_ranking0": pval_hn,
        "tranches": tranches,
        "sources_hors_onglet": par_source,
        "_lignes": lignes,
    }


def avant_apres_nouveau(partenaires_sans_onglet, f_visites_jour):
    """Même partenaire, deux positions : son mois « nouveau » (remonté) puis la suite (redescendu).

    Partenaires retenus : au moins 7 jours de chaque phase dans la période. Visiteurs par jour, par
    provenance ; la provenance « hors annuaire » sert de témoin (effet nouveauté, communication).
    """
    par_jour = defaultdict(lambda: defaultdict(int))  # (chemin, provenance) -> jour -> utilisateurs
    with open(f_visites_jour, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            par_jour[(r["chemin"], r["provenance"])][dt.date.fromisoformat(r["jour"])] += int(r["utilisateurs"])
    retenus = []
    for p in partenaires_sans_onglet:
        if not p["chemin"] or p["entree"] is None or "pos_par_jour" not in p:
            continue
        nouveau = [j for j in JOURS if 0 <= (j - p["entree"]).days < DUREE_NOUVEAU]
        apres = [j for j in JOURS if (j - p["entree"]).days >= DUREE_NOUVEAU]
        if len(nouveau) < 7 or len(apres) < 7:
            continue
        ligne = {"nom": p["nom"], "jours_nouveau": len(nouveau), "jours_apres": len(apres),
                 "position_nouveau": float(np.mean([p["pos_par_jour"][j] for j in nouveau])),
                 "position_apres": float(np.mean([p["pos_par_jour"][j] for j in apres]))}
        for prov in ("annuaire_onglet", "annuaire_autre_filtre", "hors_annuaire"):
            serie = par_jour[(p["chemin"], prov)]
            ligne[prov + "_nouveau"] = sum(serie[j] for j in nouveau) / len(nouveau) * 30
            ligne[prov + "_apres"] = sum(serie[j] for j in apres) / len(apres) * 30
        retenus.append(ligne)
    resume = {"partenaires": len(retenus),
              "position_mediane_nouveau": float(np.median([r["position_nouveau"] for r in retenus])),
              "position_mediane_apres": float(np.median([r["position_apres"] for r in retenus]))}
    for prov in ("annuaire_onglet", "annuaire_autre_filtre", "hors_annuaire"):
        a = np.array([r[prov + "_nouveau"] for r in retenus])
        b = np.array([r[prov + "_apres"] for r in retenus])
        test = stats.wilcoxon(a, b, zero_method="zsplit") if len(retenus) >= 8 else None
        resume[prov] = {"moy_30j_nouveau": float(a.mean()), "moy_30j_apres": float(b.mean()),
                        "ratio": float(a.mean() / b.mean()) if b.mean() else None,
                        "p_wilcoxon": float(test.pvalue) if test else None}
    return resume


def graphe_avant_apres(resume, sortie):
    provs = [("annuaire_onglet", "Depuis l'annuaire\n(onglets, sans recherche)"),
             ("annuaire_autre_filtre", "Depuis l'annuaire\n(recherche, géoloc…)"),
             ("hors_annuaire", "Hors annuaire\n(Google, e-mails, direct…)")]
    fig, ax = plt.subplots(figsize=(10, 4.2))
    x = np.arange(len(provs))
    w = 0.36
    av = [resume[p]["moy_30j_nouveau"] for p, _ in provs]
    ap = [resume[p]["moy_30j_apres"] for p, _ in provs]
    ax.bar(x - w / 2 - 0.01, av, w, color=BLEU, edgecolor="white", linewidth=2,
           label=f"Mois « nouveau » (position médiane {resume['position_mediane_nouveau']:.0f})")
    ax.bar(x + w / 2 + 0.01, ap, w, color=GRIS, edgecolor="white", linewidth=2,
           label=f"Après (position médiane {resume['position_mediane_apres']:.0f})")
    for xi, a, b in zip(x, av, ap):
        ax.text(xi - w / 2, a, f"{a:.1f}", ha="center", va="bottom", fontsize=9, color=TEXTE2)
        ax.text(xi + w / 2, b, f"{b:.1f}", ha="center", va="bottom", fontsize=9, color=TEXTE2)
    ax.set_xticks(x, [l for _, l in provs])
    ax.set_ylabel("Visiteurs par fiche / 30 j (moyenne)", color=TEXTE2)
    style_axes(ax)
    ax.set_ylim(0, max(av) * 1.35)
    ax.legend(frameon=False, fontsize=9, loc="upper left", ncol=2)
    ax.set_title(f"Même partenaire, deux positions : {resume['partenaires']} nouveaux partenaires, "
                 "pendant puis après leur mois en haut de liste", fontsize=11, color=TEXTE, loc="left")
    fig.tight_layout()
    fig.savefig(sortie, dpi=150)
    plt.close(fig)


def style_axes(ax):
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    for s in ("left", "bottom"):
        ax.spines[s].set_color(GRILLE)
    ax.tick_params(colors=TEXTE2, labelsize=9)
    ax.yaxis.grid(True, color=GRILLE, linewidth=0.8)
    ax.set_axisbelow(True)


def graphe_tranches(resultats, sortie):
    """Petits multiples : visiteurs venus de l'onglet par fiche et par tranche de position."""
    choisis = [r for r in resultats if r["utilisateurs_depuis_onglet"] >= 100]
    n = len(choisis)
    cols = 3
    rows = int(np.ceil(n / cols))
    fig, axes = plt.subplots(rows, cols, figsize=(12, 3.3 * rows), squeeze=False)
    for ax, r in zip(axes.flat, choisis):
        ts = r["tranches"]
        x = np.arange(len(ts))
        vals = [t["util_onglet_moy_30j"] for t in ts]
        w = 0.38
        ax.bar(x - w / 2 - 0.01, vals, w, color=BLEU, edgecolor="white", linewidth=1,
               label="Venus de l'onglet")
        bas = np.zeros(len(ts))
        for (groupe, cles), couleur in zip(GROUPES.items(), COULEURS_GROUPES):
            h = np.array([sum(t["sources_moy_30j"][k] for k in cles) for t in ts])
            ax.bar(x + w / 2 + 0.01, h, w, bottom=bas, color=couleur, edgecolor="white", linewidth=1,
                   label=groupe)
            bas += h
        ax.set_xticks(x, [t["tranche"] for t in ts], fontsize=8)
        style_axes(ax)
        titre = r["onglet"] if len(r["onglet"]) < 34 else r["onglet"][:32] + "…"
        ax.set_title(f"{titre}\nρ = {r['spearman_onglet']:.2f} · {r['partenaires_analyses']} partenaires",
                     fontsize=10, color=TEXTE, loc="left")
        for xi, v in zip(x, vals):
            ax.text(xi - w / 2, v, f"{v:.1f}", ha="center", va="bottom", fontsize=7, color=TEXTE2)
    for ax in list(axes.flat)[n:]:
        ax.axis("off")
    poignees, noms = axes.flat[0].get_legend_handles_labels()
    fig.legend(poignees, noms, loc="upper left", bbox_to_anchor=(0.005, 0.952), frameon=False,
               fontsize=9, ncol=4, handlelength=1.2)
    fig.text(0.01, 0.972, "Pour chaque tranche : à gauche les visiteurs venus de l'onglet, à droite ceux "
             "venus d'ailleurs, empilés par source", fontsize=10, color=TEXTE2, ha="left", va="top")
    fig.supxlabel("Position dans l'onglet (tranche, position moyenne sur la période)", color=TEXTE2, fontsize=10)
    fig.supylabel("Visiteurs par fiche et par 30 jours (moyenne)", color=TEXTE2, fontsize=10)
    fig.suptitle("Visiteurs d'une fiche selon sa position dans l'onglet",
                 fontsize=13, color=TEXTE, x=0.01, y=0.995, ha="left")
    fig.tight_layout(rect=(0, 0, 1, 0.905))
    fig.savefig(sortie, dpi=150)
    plt.close(fig)


def graphe_nuage(r, sortie):
    """Page sans onglet : chaque fiche, position × visiteurs (échelle log), ranking manuel en orange."""
    lignes = r["_lignes"]
    fig, ax = plt.subplots(figsize=(11, 5))
    for est_classe, couleur, nom in ((False, BLEU, "ranking = 0 (ordre de départage)"),
                                     (True, ORANGE, "ranking > 0 (mis en avant)")):
        pts = [p for p in lignes if (p["ranking"] > 0) == est_classe]
        ax.scatter([p["position_moyenne"] for p in pts], [p["util_onglet_30j"] + 0.5 for p in pts],
                   s=22, color=couleur, alpha=0.75, edgecolors="white", linewidths=1, label=nom)
    ax.set_xscale("log")
    ax.set_yscale("log")
    ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:g}"))
    ax.set_yticks([0.5, 1.5, 3.5, 10.5, 30.5], ["0", "1", "3", "10", "30"])
    ax.yaxis.set_minor_locator(matplotlib.ticker.NullLocator())
    ax.set_xlabel("Position moyenne sur la page annuaire sans onglet (échelle log)", color=TEXTE2)
    ax.set_ylabel("Visiteurs venus de cette page / 30 j (log)", color=TEXTE2)
    style_axes(ax)
    haut = ax.get_ylim()[1]
    for x, texte, y in ((48, "48 : 1er « Voir plus »", haut * 0.75), (96, "96 : 2ᵉ « Voir plus »", haut * 0.42)):
        ax.axvline(x, color=TEXTE2, linewidth=1, linestyle=(0, (3, 3)))
        ax.text(x * 1.05, y, texte, fontsize=8, color=TEXTE2)
    ax.legend(frameon=False, fontsize=9, loc="upper right")
    ax.set_title(f"Page annuaire sans onglet : {r['partenaires_analyses']} fiches, ρ = {r['spearman_onglet']:.2f}",
                 fontsize=12, color=TEXTE, loc="left")
    fig.tight_layout()
    fig.savefig(sortie, dpi=150)
    plt.close(fig)


def main(f_ordre, f_visites, f_visites_jour, dossier):
    os.makedirs(dossier, exist_ok=True)
    onglets = charger_ordre(f_ordre)
    par_onglet, total, hors, sources, detail = charger_visites(f_visites)
    resultats = [analyser_onglet(nom, types, onglets[nom], par_onglet.get(types, {}), total, hors, detail)
                 for nom, types in TYPES_ONGLET.items()]
    graphe_tranches(resultats, os.path.join(dossier, "tranches_par_onglet.png"))
    graphe_nuage(resultats[0], os.path.join(dossier, "nuage_sans_onglet.png"))
    aa = avant_apres_nouveau(onglets["Sans onglet"], f_visites_jour)
    graphe_avant_apres(aa, os.path.join(dossier, "avant_apres_nouveaux.png"))
    print("avant/après nouveaux :", json.dumps(aa, ensure_ascii=False))
    # Top 15 de la page sans onglet (noms de partenaires : pas de données personnelles)
    top = sorted(resultats[0]["_lignes"], key=lambda p: p["position_moyenne"])[:15]
    sortie = {
        "periode": [DEBUT.isoformat(), FIN.isoformat()],
        "vues_fiches_par_source": sources,
        "avant_apres_nouveaux": aa,
        "onglets": [{k: v for k, v in r.items() if k != "_lignes"} for r in resultats],
        "top15_sans_onglet": [{"position_moyenne": round(p["position_moyenne"], 1), "nom": p["nom"],
                               "ranking": p["ranking"], "util_onglet": p["util_onglet"],
                               "util_total": p["util_total"]} for p in top],
    }
    with open(os.path.join(dossier, "resultats.json"), "w", encoding="utf-8") as f:
        json.dump(sortie, f, ensure_ascii=False, indent=1)
    f = lambda v: "—" if v is None else f"{v:+.2f}"  # noqa: E731
    print(f"{'onglet':30} {'n':>4} {'util':>5} {'ρ onglet':>9} {'ρ rk0':>7} {'ρ hors':>7} {'ρ hors rk0':>10} {'top12':>6} {'top48':>6}")
    for r in resultats:
        print(f"{r['onglet'][:30]:30} {r['partenaires_analyses']:4} {r['utilisateurs_depuis_onglet']:5} "
              f"{f(r['spearman_onglet']):>9} {f(r['spearman_ranking0']):>7} {f(r['spearman_hors']):>7} "
              f"{f(r['spearman_hors_ranking0']):>10} {r['part_top12'] or 0:6.0%} {r['part_top48'] or 0:6.0%}")
    print("\nVisiteurs venus d'ailleurs que l'onglet : utilisateurs (ρ avec la position)")
    print(f"{'onglet':30} " + " ".join(f"{k[:13]:>15}" for k in SOURCES))
    for r in resultats:
        ss = r["sources_hors_onglet"]
        print(f"{r['onglet'][:30]:30} " + " ".join(
            f"{ss[k]['utilisateurs']:6} ({f(ss[k]['spearman']):>5})" for k in SOURCES))

if __name__ == "__main__":
    main(*sys.argv[1:5])
