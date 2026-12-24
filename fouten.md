# Fouten en oplossingen

**Let op: hier staan alle oplossingen.** Oefen eerst, kijk dan pas.

## 1. dns (bind9)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Geen enkele naam van oefen.test werkt. Gisteren wel nog. | `sudo systemctl status bind9`: de dienst draait niet.<br>`sudo named-checkconf`: *missing ';'* | Puntkomma ontbreekt na de eerste zone. In `/etc/bind/named.conf.local`: `}` wordt `};`<br>`sudo systemctl restart bind9` |
| Geen enkele naam werkt, maar de DNS-server draait wel. | `sudo journalctl -u named`: *not loaded due to errors*.<br>`sudo named-checkzone oefen.test /etc/bind/db.oefen.test`: de naam `ns1.oefen.test.oefen.test` bestaat niet. | Punt ontbreekt achter de naam. In `/etc/bind/db.oefen.test`: `ns1.oefen.test` wordt `ns1.oefen.test.`<br>`sudo systemctl restart bind9` |
| www.oefen.test gaat niet open, bestanden.oefen.test wel. | `dig @localhost www.oefen.test`: een verkeerd adres.<br>Vergelijk met `ip a`. | Verkeerd A-record. In `/etc/bind/db.oefen.test`: `www` wordt `192.168.77.1`<br>`sudo systemctl restart bind9` |
| Op de laptop werkt geen naam. Op de server werkt `dig @localhost` wel. | `dig @192.168.77.1 www.oefen.test`: geen antwoord.<br>`sudo ss -tulpn`: poort 53 staat enkel open op 127.0.0.1. | Bind luistert enkel op zichzelf. In `/etc/bind/named.conf.options`: `listen-on { any; };`<br>`sudo systemctl restart bind9` |
