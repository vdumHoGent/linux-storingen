# Fouten en oplossingen

**Let op: hier staan alle oplossingen.** Oefen eerst, kijk dan pas.

## 1. dns (bind9)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Geen enkele naam van oefen.test werkt. Gisteren wel nog. | `sudo systemctl status bind9`: de dienst draait niet.<br>`sudo named-checkconf`: *missing ';'* | Puntkomma ontbreekt na de eerste zone. In `/etc/bind/named.conf.local`: `}` wordt `};`<br>`sudo systemctl restart bind9` |
| Geen enkele naam werkt, maar de DNS-server draait wel. | `sudo journalctl -u named`: *not loaded due to errors*.<br>`sudo named-checkzone oefen.test /etc/bind/db.oefen.test`: de naam `ns1.oefen.test.oefen.test` bestaat niet. | Punt ontbreekt achter de naam. In `/etc/bind/db.oefen.test`: `ns1.oefen.test` wordt `ns1.oefen.test.`<br>`sudo systemctl restart bind9` |
| www.oefen.test gaat niet open, bestanden.oefen.test wel. | `dig @localhost www.oefen.test`: een verkeerd adres.<br>Vergelijk met `ip a`. | Verkeerd A-record. In `/etc/bind/db.oefen.test`: `www` wordt `192.168.77.1`<br>`sudo systemctl restart bind9` |
| Op de laptop werkt geen naam. Op de server werkt `dig @localhost` wel. | `dig @192.168.77.1 www.oefen.test`: geen antwoord.<br>`sudo ss -tulpn`: poort 53 staat enkel open op 127.0.0.1. | Bind luistert enkel op zichzelf. In `/etc/bind/named.conf.options`: `listen-on { any; };`<br>`sudo systemctl restart bind9` |

## 2. samba

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Noor kan alles lezen, maar niets opslaan. | `testparm`: *Unknown parameter encountered: "wirtable"* | Schrijffout in een optie. In `/etc/samba/smb.conf`: `wirtable = yes` wordt `writable = yes`<br>`sudo systemctl restart smbd` |
| Het wachtwoord wordt aanvaard, maar de map gaat niet open. | `smbclient //localhost/verkoop -U noor`: *NT_STATUS_BAD_NETWORK_NAME*<br>`testparm` toont het pad, `ls -l /srv/samba` toont dat die map niet bestaat. | Verkeerd pad. In `/etc/samba/smb.conf`: `path = /srv/samba/verkoop`<br>`sudo systemctl restart smbd` |
| Noor kan niet inloggen, Wannes wel. | `smbclient //localhost/verkoop -U noor`: *NT_STATUS_LOGON_FAILURE*<br>`sudo pdbedit -L`: Noor staat niet in de lijst. | Noor ontbreekt in Samba.<br>`sudo smbpasswd -a noor` |
| Noor kan niets meer opslaan, lezen lukt wel. | `testparm`: alles in orde. Dan de Linux-rechten bekijken.<br>`ls -ld /srv/samba/verkoop`: groep `root`, en de groep mag niet schrijven. | Verkeerde Linux-rechten.<br>`sudo chgrp verkoop /srv/samba/verkoop`<br>`sudo chmod 2770 /srv/samba/verkoop` |

## 3. dhcp (isc-dhcp-server)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| De laptop krijgt geen IP-adres, bij de collega's ook niet. | `sudo systemctl status isc-dhcp-server`: de dienst draait niet.<br>`sudo dhcpd -t`: *semicolon expected* | Puntkomma ontbreekt. In `/etc/dhcp/dhcpd.conf`: `option routers 192.168.77.254;`<br>`sudo systemctl restart isc-dhcp-server` |
| Niemand op kantoor krijgt nog een IP-adres. | `sudo dhcpd -t` geeft geen fout.<br>`sudo journalctl -u isc-dhcp-server`: *No subnet declaration for oefen1*<br>`ip a`: de kaart oefen1 bestaat niet. | Verkeerde netwerkkaart. In `/etc/default/isc-dhcp-server`: `INTERFACESv4="oefen0"`<br>`sudo systemctl restart isc-dhcp-server` |
| De laptop heeft een IP-adres, maar namen werken niet. Ping naar een IP-adres wel. | `sudo laptop cat /etc/resolv.conf`: DNS-server 192.168.77.10. Die bestaat niet. | Verkeerde DNS-server. In `/etc/dhcp/dhcpd.conf`: `option domain-name-servers 192.168.77.1;`<br>`sudo systemctl restart isc-dhcp-server` |
| De printer heeft plots een ander adres dan 192.168.77.50. | `sudo printer ip a`: verkeerd adres.<br>`cat /etc/dhcp/dhcpd.conf`: het MAC-adres is niet dat van de sticker. | Verkeerd MAC-adres. In `/etc/dhcp/dhcpd.conf`: `hardware ethernet 52:54:00:77:00:50;`<br>`sudo systemctl restart isc-dhcp-server` |

## 4. rechten (gebruikers, groepen, chmod, setgid)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Wannes kan niet inloggen: *This account is currently not available*. | `getent passwd wannes`: de regel eindigt op `/usr/sbin/nologin`. | Verkeerde shell.<br>`sudo usermod -s /bin/bash wannes` |
| Noor kan de map `/srv/verkoop` niet openen, Wannes wel. | `ls -ld /srv/verkoop`: enkel de groep verkoop mag erin.<br>`id noor`: de groep verkoop staat er niet bij. | Niet in de groep.<br>`sudo usermod -aG verkoop noor` |
| Je ziet de namen van de bestanden, maar kunt er geen openen. | `ls -ld /srv/verkoop`: `drwxrwS---`. De groep heeft geen x. | Geen x op de map.<br>`sudo chmod g+x /srv/verkoop` |
| Wannes kan het nieuwe bestand van Noor niet wijzigen, oudere bestanden wel. | `sudo ls -l /srv/verkoop`: `planning.txt` heeft groep noor.<br>`ls -ld /srv/verkoop`: `drwxrwx---`, de s ontbreekt. | Geen setgid op de map.<br>`sudo chmod g+s /srv/verkoop`<br>`sudo chgrp verkoop /srv/verkoop/planning.txt` |

## 5. apache

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| De website ligt plat: kan geen verbinding maken. | `sudo systemctl status apache2`: de dienst draait niet.<br>`sudo apachectl configtest`: *Invalid command 'DocumentRot'* | Typfout. In `/etc/apache2/sites-available/oefen.conf`: `DocumentRoot /var/www/oefen`<br>`sudo systemctl restart apache2` |
| Je ziet *Apache2 Default Page* in plaats van de eigen site. | `ls /etc/apache2/sites-enabled`: `oefen.conf` staat er niet bij. | De site staat niet aan.<br>`sudo a2ensite oefen`<br>`sudo systemctl reload apache2` |
| Op de site staat *Forbidden*. | `sudo tail /var/log/apache2/error.log`: *file permissions deny server access*<br>`ls -l /var/www/oefen`: `-rw-------` | Apache mag het bestand niet lezen.<br>`sudo chmod 644 /var/www/oefen/index.html` |
| Verbinding geweigerd, maar Apache draait. | `sudo ss -tlnp`: Apache luistert op poort 8080. | Verkeerde poort. In `/etc/apache2/ports.conf`: `Listen 80`<br>`sudo systemctl restart apache2` |

## 6. cron en scripts

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Er hoort elke minuut een back-up te komen, maar er zijn er veel te weinig. | `cat /srv/backup/backup.log`: één per uur.<br>`sudo crontab -u noor -l`: `0 * * * *` | Verkeerd tijdstip.<br>`sudo crontab -u noor -e`: maak er `* * * * *` van. |
| Geen nieuwe back-up. Typt Noor zelf `backup.sh`, dan werkt het wel. | `sudo journalctl -u cron -n 20`: cron start de taak.<br>`sudo crontab -u noor -l`: `backup.sh` zonder pad. | Geen volledig pad.<br>`sudo crontab -u noor -e`: schrijf `/home/noor/bin/backup.sh`. |
| Geen nieuwe back-up sinds er een nieuwe versie van het script is. | `sudo su - noor` en dan `/home/noor/bin/backup.sh`: *Permission denied*<br>`ls -l /home/noor/bin/backup.sh`: `-rw-r--r--` | Script niet uitvoerbaar.<br>`sudo chmod 755 /home/noor/bin/backup.sh` |
| Geen nieuwe back-up sinds Noor het script aanpaste. | `sudo -u noor /home/noor/bin/backup.sh`: *line 5: DOEL: command not found* | Spaties rond het = teken. In `/home/noor/bin/backup.sh`: `DOEL=/srv/backup` |

## 7. schijf (mount en fstab)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| De schijf is vervangen en `/srv/data` is leeg. | `findmnt /srv/data`: niets, dus niet aangekoppeld.<br>`sudo findmnt --verify`: *unreachable on boot required source*<br>`sudo blkid`: de schijf heeft een andere UUID. | Verkeerde UUID. Zet in `/etc/fstab` de UUID van de schijf `oefen`.<br>`sudo systemctl daemon-reload`<br>`sudo mount -a` |
| Lezen gaat, opslaan niet: *Read-only file system*. | `findmnt /srv/data`: optie `ro` | In `/etc/fstab`: `defaults` in plaats van `ro`.<br>`sudo systemctl daemon-reload`<br>`sudo mount -o remount,rw /srv/data` |
| Na elke herstart is `/srv/data` leeg. | `cat /etc/fstab`: geen regel voor `/srv/data`. | Voeg een regel toe aan `/etc/fstab`:<br>`UUID=... /srv/data ext4 defaults,nofail 0 2`<br>De UUID vind je met `sudo blkid`.<br>`sudo systemctl daemon-reload`<br>`sudo mount -a` |
| `/srv/data` is leeg sinds iemand fstab aanpaste. | `sudo mount -a`: *wrong fs type*<br>`lsblk -f`: de schijf gebruikt ext4, in fstab staat xfs. | Verkeerd bestandssysteem. In `/etc/fstab`: `ext4` in plaats van `xfs`.<br>`sudo systemctl daemon-reload`<br>`sudo mount -a` |

## 8. netwerk (netplan)

| Klacht | Hoe vind je de fout? | Oplossing |
|---|---|---|
| Niemand kan de server nog bereiken op 192.168.77.1. | `ip a`: oefen0 heeft geen adres.<br>`sudo netplan apply`: *Invalid YAML: inconsistent indentation* | Verkeerd ingesprongen. In `/etc/netplan/60-oefen.yaml`: zet `addresses:` even ver als `optional:` (6 spaties).<br>`sudo netplan apply` |
| De server krijgt van geen enkel toestel antwoord op ping. | `ip a show oefen0`: 192.168.77.1/30 | Verkeerd netwerkmasker. In `/etc/netplan/60-oefen.yaml`: `192.168.77.1/24`<br>`sudo netplan apply` |
| Het bijkantoor (10.77.5.10) antwoordt niet, het eigen netwerk wel. | `ip route`: 10.77.5.0/24 via 192.168.77.253. Dat adres bestaat niet. | Verkeerde router. In `/etc/netplan/60-oefen.yaml`: `via: 192.168.77.254`<br>`sudo netplan apply` |
| Op de server werken namen niet, IP-adressen wel. | `resolvectl status oefen0`: DNS-server 192.168.77.10<br>`dig www.oefen.test @192.168.77.1`: die server antwoordt wel. | Verkeerde DNS-server. In `/etc/netplan/60-oefen.yaml`, bij `nameservers`: `addresses: [192.168.77.1]`<br>`sudo netplan apply` |
