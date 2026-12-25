# Storingstrainer Linux

Oefenen voor het examen Linux System Administration.
Een script maakt op een Ubuntu-VM met opzet iets stuk. Jij zoekt de fout en lost ze op.

## Vooraf

- Enkel voor **Ubuntu Server 24.04**, op een oefen-VM met internet.
- Neem eerst een **snapshot** van de VM.
- `installeer` vervangt bestaande instellingen, zoals die van bind9. Gebruik dus geen VM met werk dat je nog nodig hebt.

## Beginnen

```
git clone ADRES-VAN-DEZE-REPO
cd linux-storingen
sudo ./storing.sh installeer
sudo ./storing.sh start dns
```

## Commando's

| Commando | Wat doet het? |
|---|---|
| `sudo ./storing.sh installeer` | oefenomgeving klaarzetten |
| `sudo ./storing.sh start dns` | één willekeurige fout maken, je krijgt enkel de klacht |
| `sudo ./storing.sh check` | is het opgelost? |
| `sudo ./storing.sh hint` | één hint, hoogstens drie |
| `sudo ./storing.sh oplossing` | oorzaak en commando's |
| `sudo ./storing.sh herstel` | alles terugzetten zoals voor de fout |

Klacht vergeten? Typ `start` opnieuw.

## Onderwerpen

| Naam | Gaat over |
|---|---|
| `dns` | bind9 |
| `samba` | gedeelde map op de server |
| `dhcp` | isc-dhcp-server |
| `rechten` | gebruikers, groepen, chmod, setgid |
| `apache` | een website |
| `cron` | een taak die elke minuut loopt, en het script erachter |
| `schijf` | mount en fstab |
| `netwerk` | netplan |

Van elk onderwerp zijn er 4 fouten. Ze staan met oplossing in [fouten.md](fouten.md). Kijk daar pas na het oefenen.

## Zo hoort het te zijn

Alles draait op een virtueel netwerk in de VM. Je echte netwerkkaart blijft ongemoeid.

| Toestel | Adres |
|---|---|
| server (deze VM, kaart `oefen0`) | 192.168.77.1/24 |
| router | 192.168.77.254 |
| bijkantoor (achter de router) | 10.77.5.10 |
| laptop | via DHCP, van 192.168.77.100 tot .150 |
| printer | via DHCP, altijd 192.168.77.50 |

De laptop en de printer zijn virtueel. Zet `sudo laptop` of `sudo printer` voor een commando om het daar uit te voeren:

```
sudo laptop ip a                 # welk adres heeft de laptop?
sudo laptop dhclient -v eth0     # een nieuw adres vragen
sudo laptop ping www.oefen.test
```

**dns**: domein `oefen.test`
- `ns1`, `www` en `bestanden` wijzen naar de server
- `printer` is 192.168.77.50, `router` is 192.168.77.254

**samba**: gedeelde map `verkoop` in `/srv/samba/verkoop`
- eigenaar `root`, groep `verkoop`, rechten 2770: de groep mag alles, anderen niets
- Samba-gebruikers: `noor` en `wannes`, wachtwoord `oefen` (enkel voor deze map)
- testen: `smbclient //localhost/verkoop -U noor`

**dhcp**: luistert op kaart `oefen0`
- de laptop krijgt een adres uit het bereik, met router 192.168.77.254, DNS 192.168.77.1 en domein `oefen.test`
- de printer (MAC 52:54:00:77:00:50) krijgt altijd 192.168.77.50

**rechten**: map `/srv/verkoop`
- eigenaar `root`, groep `verkoop`, rechten 2770 (`drwxrws---`)
- `noor` en `wannes` zitten in de groep `verkoop` en kunnen inloggen
- een nieuw bestand van de ene kan de andere ook wijzigen
- iets proberen als Noor: `sudo su - noor`, terug met `exit`

**apache**: website `www.oefen.test` op poort 80
- configuratie in `/etc/apache2/sites-available/oefen.conf`, bestanden in `/var/www/oefen`
- testen: `curl http://www.oefen.test`. Je hoort *Welkom bij Oefen* te zien.

**cron**: elke minuut start cron het script `/home/noor/bin/backup.sh`
- de taak staat in de crontab van Noor: bekijken met `sudo crontab -u noor -l`, wijzigen met `sudo crontab -u noor -e`
- vraagt `crontab -e` welke editor je wilt? Kies `1` (nano)
- de back-up van `/srv/documenten` komt in `/srv/backup`, met een logboek `backup.log`
- is het opgelost, dan komt er elke minuut een regel bij in `backup.log`

**schijf**: een virtuele schijf van 64 MB met de naam `oefen`, aangekoppeld op `/srv/data`
- bestandssysteem ext4, Noor kan er lezen en schrijven
- de schijf staat met haar UUID (een uniek nummer) in `/etc/fstab`, zodat ze na een herstart vanzelf terugkomt
- testen: `findmnt /srv/data` en `lsblk -f`

**netwerk**: bestand `/etc/netplan/60-oefen.yaml`, enkel voor kaart `oefen0`
- adres 192.168.77.1/24 en DNS-server 192.168.77.1
- een route naar het bijkantoor, netwerk 10.77.5.0/24, via de router 192.168.77.254
- een wijziging toepassen: `sudo netplan apply`
- testen op de server: `ping 192.168.77.254`, `ping 10.77.5.10` en `ping www.oefen.test`

## Goed om te weten

- Herstart de VM niet terwijl er een storing van `netwerk` loopt. Heeft je Ubuntu de laatste updates niet, dan start je echte netwerkkaart soms ook niet op. Toch gebeurd? Typ in het venster van de VM `sudo ./storing.sh herstel` en daarna `sudo netplan apply`.
- Logs van bind9 vind je met `sudo journalctl -u named`. Met `-u bind9` krijg je niets.
- De melding *AH00558* van Apache (geen ServerName) is geen fout.
- Met `nofail` in fstab geeft `mount -a` geen fout als een schijf niet gevonden wordt. Laat fstab dan nakijken met `sudo findmnt --verify`.
- Zegt een dienst *Start request repeated too quickly*? Wacht 10 seconden en herstart opnieuw.
- Staat de firewall `ufw` aan op je VM? Laat het virtuele netwerk dan toe: `sudo ufw allow in on oefen0`
- Back-ups staan in `/var/lib/storing/backup`.
- Helemaal terug naar het begin? Zet je snapshot terug.
