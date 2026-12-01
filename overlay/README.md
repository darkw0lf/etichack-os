# overlay/ — tes fichiers, copiés tels quels dans le système

Tout ce que tu places ici est copié à la racine du système live **et donc du
système installé** (l'installation copie le live). L'arborescence est la même que `/`.

Exemples :

| Chemin dans `overlay/`                         | Effet                                              |
|------------------------------------------------|----------------------------------------------------|
| `etc/skel/.config/…`                           | réglages par défaut des nouveaux utilisateurs      |
| `etc/skel/Bureau/TP-01.pdf`                    | un support de cours dans chaque compte créé        |
| `usr/local/bin/mon-outil`                      | un script disponible pour tous                     |
| `etc/sysctl.d/90-lab.conf`                     | réglage noyau                                      |
| `etc/NetworkManager/system-connections/…`      | un Wi-Fi ou VPN préconfiguré (droits 600 !)        |

⚠️ Ne mets pas ici un fichier fourni par un paquet (sauf fichiers de configuration
de `/etc`) : pacman refuserait de l'écraser et le build échouerait. Pour modifier un
fichier de paquet, utilise un script dans `customize/`.
