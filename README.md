# AnonSurf

AnonSurf est un script PowerShell pour Windows qui tente d'acheminer le trafic réseau du PC via Tor à l'aide d'une interface TUN. Il lance Tor et Firefox, applique des règles de pare-feu, change les DNS et désactive IPv6 sur les cartes réseau détectées. La touche `R` demande un nouveau circuit Tor et `Q` quitte le programme.

> **Attention :** ce projet modifie des paramètres réseau et de sécurité avec les privilèges administrateur. Une erreur, un arrêt brutal ou une incompatibilité peut couper l'accès réseau ou laisser des paramètres modifiés. Le script ne garantit ni l'anonymat ni l'absence de fuite. Lisez [DEPENDENCIES.md](DEPENDENCIES.md) et vérifiez le code avant toute exécution. Utilisez-le uniquement sur une machine et un réseau que vous êtes autorisé à administrer.

## Prérequis

- Windows 10 ou 11 en 64 bits.
- Windows PowerShell 5.1 et les composants réseau intégrés à Windows.
- Tor Expert Bundle pour Windows x86_64.
- `tun2socks` pour Windows amd64 et `wintun.dll`.
- Firefox installé.
- Droits administrateur ; le script les demande au démarrage.
- Le port UDP 53 sur `127.0.0.1` ou `0.0.0.0` doit être libre.

Les téléchargements et le placement des fichiers sont détaillés dans [DEPENDENCIES.md](DEPENDENCIES.md).

## Installation

1. Téléchargez les dépendances depuis leurs sources officielles et vérifiez leurs signatures ou sommes de contrôle lorsqu'elles sont fournies.
2. Créez `C:\Tor`.
3. Placez directement dans `C:\Tor` les fichiers requis : `tor.exe`, `geoip`, `geoip6`, `tun2socks-windows-amd64-v3.exe` et `wintun.dll`. Conservez aussi les DLL et fichiers fournis avec Tor dont `tor.exe` a besoin.
4. Vérifiez que Firefox est installé. Le script cherche d'abord dans `C:\Program Files\Mozilla Firefox\firefox.exe`, puis dans le registre Windows.
5. Depuis la copie locale du projet, lancez `AnonSurf.bat` ou `AnonSurf.ps1`. Une invite UAC apparaîtra.

Le script crée certains fichiers d'exécution dans `C:\Tor`, notamment `torrc_system`, `tor.log` et `tun2socks.log`.

## Utilisation

- `R` : demander à Tor un nouveau circuit.
- `Q` : quitter et lancer le nettoyage prévu par le script.

Le nettoyage tente de restaurer les DNS, IPv6, métriques réseau et le pare-feu. Il ne supprime pas les exclusions Microsoft Defender ajoutées pendant la vérification des prérequis, et remet la politique de trafic sortant du pare-feu à `Allow` au lieu de restaurer la valeur précédente. Vérifiez donc ces paramètres après utilisation ; ne comptez pas sur le nettoyage comme restauration complète de l'état initial. En cas de perte de connexion, utilisez les outils réseau de Windows pour rétablir manuellement votre configuration.

## Limites

- La sélection de relais est limitée à une liste de pays européens définie dans le script.
- Le routage dépend des versions et de la compatibilité des binaires tiers.
- Ce script n'est pas un produit audité ni un substitut à une configuration réseau vérifiée.
- Aucun fichier binaire tiers n'est inclus dans ce dépôt ; consultez leurs licences respectives.
- Aucune licence n'est encore définie pour le code de ce dépôt. Sa publication sur GitHub ne vaut pas autorisation de réutilisation.
