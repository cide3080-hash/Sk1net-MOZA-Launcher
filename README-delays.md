# Sk1net MOZA Launcher — délais et ordre personnalisables

Cette branche ajoute :
- un délai individuel (0 à 600 secondes, pas de 0,5 s) pour chaque action au démarrage de la base ;
- un délai individuel pour chaque action à l'extinction ;
- le déplacement des actions vers le haut ou le bas dans chacune des listes ;
- la sauvegarde des délais dans le Registre Windows, en conservant la compatibilité des anciennes configurations.

Le workflow GitHub Actions reconstruit les deux projets à partir des archives sources déjà présentes sur la branche main, applique les modifications stockées dans `patches/`, puis publie les exécutables dans l'artefact `Sk1net-MOZA-Launcher-Delays`.

Pour récupérer les exécutables : ouvrir l'onglet Actions, sélectionner le dernier workflow réussi, puis télécharger l'artefact.
