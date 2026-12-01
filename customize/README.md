# customize/ — scripts exécutés pendant la construction de l'ISO

Chaque fichier `*.sh` de ce dossier est exécuté **en root, dans le système de
l'ISO**, une fois tous les paquets installés (ordre alphabétique : préfixe
`10-`, `20-`…). Le résultat se retrouve sur le live et sur le système installé.

Utile pour : activer un service, modifier un fichier fourni par un paquet,
télécharger un dépôt Git de TP, créer des dossiers, régler `/etc/default/…`.

- Pas d'accès à l'écran ni à l'utilisateur final (il n'existe pas encore) :
  pour son dossier personnel, passe par `overlay/etc/skel/`.
- Un script qui échoue (`exit` ≠ 0) fait échouer le build : c'est voulu.
- Les fichiers `*.sh.example` sont ignorés : renomme-les pour les activer.
