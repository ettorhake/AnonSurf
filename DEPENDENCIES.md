# Dépendances

Ce projet ne possède pas de gestionnaire de paquets : ses dépendances sont des exécutables et fichiers de données Windows à installer manuellement. Le script attend les chemins précis ci-dessous dans `C:\Tor`.

| Dépendance | Fichier attendu | Source |
| --- | --- | --- |
| Tor Expert Bundle, Windows x86_64 | `tor.exe`, `geoip`, `geoip6` et les DLL requises par Tor | [Téléchargement Tor](https://www.torproject.org/download/tor/) |
| tun2socks, Windows amd64 (v3) | `tun2socks-windows-amd64-v3.exe` | [Versions officielles de tun2socks](https://github.com/xjasonlyu/tun2socks/releases) |
| Wintun | `wintun.dll` | [Site officiel Wintun](https://www.wintun.net/) |
| Mozilla Firefox | `firefox.exe` | [Téléchargement Firefox](https://www.mozilla.org/firefox/new/) |

## Préparation des fichiers

1. Téléchargez le Tor Expert Bundle pour Windows x86_64 depuis le site du Tor Project. Extrayez-le et copiez dans `C:\Tor` `tor.exe`, les bases `geoip` et `geoip6`, ainsi que les DLL nécessaires à Tor. Le script crée lui-même `C:\Tor\Data`.
2. Téléchargez une version de tun2socks qui fournit bien le binaire Windows amd64 nommé `tun2socks-windows-amd64-v3.exe` et compatible avec les options utilisées par le script (`--device`, `--proxy`, `--interface`). Copiez-le dans `C:\Tor`.
3. Téléchargez Wintun depuis son site officiel, extrayez l'archive et copiez `wintun.dll` dans `C:\Tor`.
4. Installez Firefox. Le script le recherche dans son chemin d'installation standard ou dans la valeur d'inscription Windows `App Paths`.
5. Vérifiez l'intégrité, l'origine et les conditions de licence de chaque composant avant de l'utiliser. Ne téléversez pas ces binaires dans ce dépôt sans vérifier que leurs licences et conditions de redistribution le permettent.

Les commandes réseau, `netsh`, `ipconfig`, `curl.exe` et les modules PowerShell `NetAdapter`, `NetTCPIP`, `DnsClient` et `NetSecurity` proviennent de Windows ; aucune installation séparée n'est prévue.
