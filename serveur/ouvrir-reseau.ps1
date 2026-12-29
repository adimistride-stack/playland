# Développement seulement, à lancer une fois en administrateur.
# Ouvre le serveur d'essai (port 8421) sur tous les réseaux du PC, et plus sur
# la seule adresse d'un Wi-Fi donné. Sur un Wi-Fi public, les autres appareils
# peuvent alors l'atteindre.
netsh interface portproxy delete v4tov4 listenaddress=192.168.1.4 listenport=8421
netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=8421 connectaddress=127.0.0.1 connectport=8431
netsh interface portproxy show all
Read-Host "Termine. Appuyez sur Entree pour fermer"
