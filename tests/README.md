# Tests (hors du jeu)

Le jeu ne charge que les fichiers listés dans `TaxiRide.toc` : ce dossier est ignoré en jeu.

Prérequis : Python 3 et `pip install lupa`.

```
python tests/detect_portals.py .   # détection des demandes de portail
python tests/detect_water.py .     # détection des demandes d'eau
python tests/detect_routes.py .    # trajets "UC -> OG"
python tests/detect_sellers.py .   # annonces de mages vendeurs ignorées
python tests/sim.py .              # simulation complète (caisse, paiements, historique, messages...)
```

Chaque test de détection finit par `echecs: 0` quand tout va bien. La simulation ne doit afficher aucune ligne `ERR`.
