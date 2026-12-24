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

Van elk onderwerp zijn er 4 fouten. Ze staan met oplossing in [fouten.md](fouten.md). Kijk daar pas na het oefenen.

## Zo hoort het te zijn

Alles draait op een virtueel netwerk in de VM. Je echte netwerkkaart blijft ongemoeid.

| Toestel | Adres |
|---|---|
| server (deze VM, kaart `oefen0`) | 192.168.77.1/24 |
| router | 192.168.77.254 |
| bijkantoor (achter de router) | 10.77.5.10 |

**dns**: domein `oefen.test`
- `ns1`, `www` en `bestanden` wijzen naar de server
- `printer` is 192.168.77.50, `router` is 192.168.77.254

## Goed om te weten

- Logs van bind9 vind je met `sudo journalctl -u named`. Met `-u bind9` krijg je niets.
- Back-ups staan in `/var/lib/storing/backup`.
- Helemaal terug naar het begin? Zet je snapshot terug.
