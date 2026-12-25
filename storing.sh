#!/bin/bash
# Storingstrainer voor Linux System Administration.
# Dit script maakt met opzet één fout op een oefen-VM. Jij zoekt ze en lost ze op.
# Enkel voor Ubuntu Server 24.04.

HIER="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
STAAT=/var/lib/storing          # hier bewaart het script alles
BACKUPS=$STAAT/backup           # één map per back-up, met datum en uur
ACTIEF=$STAAT/actief            # welke storing loopt er nu
KLAAR=$STAAT/klaar              # bestaat als installeer gelukt is
LOG=$STAAT/installeer.log       # uitvoer van apt

ONDERWERPEN=(dns samba dhcp rechten apache cron schijf netwerk)
AANTAL=4                        # fouten per onderwerp

# ---------- hulpfuncties ----------

stop() { echo "$*" >&2; exit 1; }

stil() { "$@" >/dev/null 2>&1; }

# Toont even een boodschap en veegt ze daarna weg. Enkel op een echte terminal.
wacht() { [[ -t 1 ]] && printf '%s' "${1:-Even geduld...}"; }
wis()   { [[ -t 1 ]] && printf '\r\033[K'; }

# Schrijft een bestand: schrijf PAD RECHTEN EIGENAAR:GROEP  (inhoud via stdin)
schrijf() {
    mkdir -p "$(dirname "$1")"
    cat > "$1" && chmod "$2" "$1" && chown "$3" "$1"
}

# Vervangt letterlijk één tekst in een bestand: vervang PAD OUD NIEUW
vervang() {
    OUD=$2 NIEUW=$3 perl -0pi -e 's/\Q$ENV{OUD}\E/$ENV{NIEUW}/' "$1"
}

# Zet een dienst aan en start hem opnieuw, ook als hij net te vaak mislukte.
herstart() {
    local dienst
    for dienst in "$@"; do
        stil systemctl unmask "$dienst"
        stil systemctl enable "$dienst"
        stil systemctl reset-failed "$dienst"
        stil systemctl restart "$dienst"
    done
}

# Draait een dienst, en start hij ook na een herstart van de VM?
# Is hij nog aan het opstarten, dan wachten we hoogstens 10 seconden.
draait() {
    for _ in {1..20}; do
        [[ $(systemctl is-active "$1") == activating ]] || break
        sleep 0.5
    done
    stil systemctl is-active "$1" && stil systemctl is-enabled "$1"
}

# ---------- back-up ----------

# Kopieert bestanden met rechten en eigenaar: bewaar MAP PAD...
# Lukt dat niet, dan stopt het script nog voor er iets gewijzigd is.
bewaar() {
    local map=$1 pad mislukt="De back-up is mislukt. Er is niets gewijzigd. Is de schijf vol? Kijk met: df -h"
    shift
    mkdir -p "$map/bestanden" && touch "$map/bestond" "$map/nieuw" || stop "$mislukt"
    for pad in "$@"; do
        if [[ -e $pad || -L $pad ]]; then
            { cp -a --parents "$pad" "$map/bestanden" && echo "$pad" >> "$map/bestond"; } || stop "$mislukt"
        else
            echo "$pad" >> "$map/nieuw" || stop "$mislukt"
        fi
    done
}

# Zet alle bestanden uit een back-up terug: zet_terug MAP
# De lijsten met accounts slaan we over. Anders verdwijnen accounts die je zelf maakte.
# De oefengebruikers komen in orde via basis_gebruikers.
zet_terug() {
    local map=$1 pad kopie
    while read -r pad; do
        [[ $pad =~ ^/etc/(passwd|group|shadow|gshadow)$ ]] && continue
        mkdir -p "$(dirname "$pad")"
        # eerst ernaast, dan in één keer op zijn plaats: zo is een bestand als fstab nooit even weg
        kopie=$(dirname "$pad")/.storing-kopie
        rm -f "$kopie"
        cp -a "$map/bestanden$pad" "$kopie" && mv -fT "$kopie" "$pad"
    done < "$map/bestond"
    while read -r pad; do
        rm -f "$pad"
    done < "$map/nieuw"
}

nieuwe_backupmap() { echo "$BACKUPS/$(date +%Y%m%d-%H%M%S)-$1"; }

# ---------- controles ----------

controleer_systeem() {
    local boodschap="Dit script werkt enkel op Ubuntu Server 24.04. Er is niets gewijzigd."
    [[ $(. /etc/os-release 2>/dev/null; echo "$ID $VERSION_ID") == "ubuntu 24.04" ]] || stop "$boodschap"
    [[ -d /run/systemd/system ]] || stop "$boodschap"
    # Ubuntu Desktop en WSL hebben geen ubuntu-server en gebruiken geen systemd-networkd.
    dpkg-query -W -f='${db:Status-Status}\n' ubuntu-server ubuntu-server-minimal 2>/dev/null | grep -qx installed ||
        stil systemctl is-active systemd-networkd || stop "$boodschap"
}

controleer_root() {
    [[ $EUID -eq 0 ]] || stop "Gebruik sudo: sudo ./storing.sh $*"
}

controleer_klaar() {
    [[ -e $KLAAR ]] || stop "De oefenomgeving is er nog niet. Typ eerst: sudo ./storing.sh installeer"
}

# Leest de lopende storing in: FOUT (zoals dns_1), ONDERWERP, HINTS en BACKUP.
lees_actief() {
    [[ -r $ACTIEF ]] || return 1
    . "$ACTIEF"
    ONDERWERP=${FOUT%_*}
}

schrijf_actief() {
    printf 'FOUT=%s\nHINTS=%s\nBACKUP=%s\n' "$FOUT" "$HINTS" "$BACKUP" > "$ACTIEF"
}

geen_storing() { stop "Er loopt geen storing. Typ: sudo ./storing.sh start ONDERWERP"; }

# ---------- commando's ----------

gebruik() {
    cat <<EOF
Storingstrainer voor Ubuntu Server 24.04

sudo ./storing.sh installeer       oefenomgeving klaarzetten
sudo ./storing.sh start ONDERWERP  één fout maken
sudo ./storing.sh check            is het opgelost?
sudo ./storing.sh hint             één hint, hoogstens drie
sudo ./storing.sh oplossing        oorzaak en commando's
sudo ./storing.sh herstel          alles terugzetten

Onderwerpen: ${ONDERWERPEN[*]}
EOF
}

installeer() {
    local antwoord onderwerp pakketten=() map mislukt=0

    echo "Dit script maakt met opzet dingen stuk. Gebruik het enkel op een oefen-VM."
    read -r -p "Heb je een snapshot van deze VM? (ja/nee) " antwoord
    [[ ${antwoord,,} == ja ]] || stop "Maak eerst een snapshot. Er is niets gewijzigd."

    basis_vrij

    if lees_actief; then
        zet_terug "$BACKUP"
        rm -f "$ACTIEF"
        FOUT=
    fi

    install -d -m 700 "$STAAT"
    echo "Pakketten installeren. Dit duurt enkele minuten..."
    for onderwerp in "${ONDERWERPEN[@]}"; do
        local -n lijst=${onderwerp}_pakketten
        pakketten+=("${lijst[@]}")
    done
    export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
    {
        # net na het opstarten is Ubuntu soms zelf nog met apt bezig
        for _ in {1..6}; do apt-get update && break; sleep 10; done
        apt-get install -y -o DPkg::Lock::Timeout=300 -o Dpkg::Options::=--force-confold "${pakketten[@]}"
    } > "$LOG" 2>&1 || stop "Het installeren is mislukt. Heeft de VM internet? Kijk in $LOG"

    map=$(nieuwe_backupmap installeer)
    # shellcheck disable=SC2046
    bewaar "$map" $(basis_bestanden)
    for onderwerp in "${ONDERWERPEN[@]}"; do
        # shellcheck disable=SC2046
        bewaar "$map" $("${onderwerp}_bestanden")
    done

    echo "Oefenomgeving klaarzetten..."
    basis_installeer
    basis_gebruikers
    basis_toestand
    for onderwerp in "${ONDERWERPEN[@]}"; do
        "${onderwerp}_installeer"
        "${onderwerp}_toestand"
    done

    for onderwerp in "${ONDERWERPEN[@]}"; do
        if "${onderwerp}_werkt"; then
            echo "  $onderwerp: in orde"
        else
            echo "  $onderwerp: werkt niet"
            mislukt=1
        fi
    done
    [[ $mislukt -eq 0 ]] || stop "Niet alles werkt. Zet je snapshot terug en probeer opnieuw."
    touch "$KLAAR"
    echo "Klaar. Begin met: sudo ./storing.sh start dns"
}

# start ONDERWERP [NUMMER]   (het nummer dient enkel om te testen)
start() {
    local onderwerp=${1:-} nummer=${2:-} vorige keuze
    [[ " ${ONDERWERPEN[*]} " == *" $onderwerp "* && -n $onderwerp ]] ||
        stop "Kies een onderwerp: ${ONDERWERPEN[*]}"

    if lees_actief; then
        wacht
        if ! "${ONDERWERP}_werkt"; then
            wis
            echo "Er loopt al een storing:"
            echo
            "${FOUT}_klacht"
            echo
            stop "Los ze eerst op, of typ: sudo ./storing.sh herstel"
        fi
        terugzetten             # opgelost: begin weer met een schone omgeving
        wis
    fi

    wacht
    if ! "${onderwerp}_werkt"; then
        basis_toestand
        "${onderwerp}_toestand"
        if ! "${onderwerp}_werkt"; then
            wis
            stop "De oefenomgeving voor $onderwerp werkt niet. Typ: sudo ./storing.sh installeer"
        fi
    fi

    toestellen_aan
    vorige=$(cat "$STAAT/vorige_$onderwerp" 2>/dev/null)
    keuze=$nummer
    while [[ -z $keuze || ( -z $nummer && $keuze == "$vorige" ) ]]; do
        keuze=$((RANDOM % AANTAL + 1))
    done
    [[ $keuze =~ ^[1-$AANTAL]$ ]] || { wis; stop "Kies een nummer van 1 tot $AANTAL."; }

    ONDERWERP=$onderwerp
    FOUT=${onderwerp}_$keuze
    HINTS=0
    BACKUP=$(nieuwe_backupmap "$onderwerp")
    # shellcheck disable=SC2046
    bewaar "$BACKUP" $("${onderwerp}_bestanden")
    schrijf_actief
    "${FOUT}_maak"
    echo "$keuze" > "$STAAT/vorige_$onderwerp"

    if "${onderwerp}_werkt"; then
        wis
        terugzetten
        stop "Er ging iets mis: de fout is niet gelukt. Alles staat terug. Probeer opnieuw."
    fi
    wis
    "${FOUT}_klacht"
}

check() {
    REDEN=                      # soms zegt een onderwerp waarom een oplossing niet goed is
    lees_actief || geen_storing
    wacht "Even controleren..."
    if "${ONDERWERP}_werkt"; then
        wis
        echo "OPGELOST. Goed gedaan!"
    else
        wis
        echo "NIET opgelost. ${REDEN:-Zoek verder.}"
        return 1
    fi
}

hint() {
    lees_actief || geen_storing
    local -n lijst=${FOUT}_hints
    if (( HINTS >= ${#lijst[@]} )); then
        stop "Je hebt alle hints gehad. Typ: sudo ./storing.sh oplossing"
    fi
    echo "Hint $((HINTS + 1)) van ${#lijst[@]}: ${lijst[HINTS]}"
    HINTS=$((HINTS + 1))
    schrijf_actief
}

oplossing() {
    lees_actief || geen_storing
    "${FOUT}_oplossing"
}

# Zet de bestanden van voor de storing terug en brengt de diensten in orde.
terugzetten() {
    zet_terug "$BACKUP"
    basis_toestand
    "${ONDERWERP}_toestand"
    rm -f "$ACTIEF"
    FOUT=
}

herstel() {
    lees_actief || stop "Er loopt geen storing. Er is niets om terug te zetten."
    wacht
    terugzetten
    if "${ONDERWERP}_werkt"; then
        wis
        echo "Alles staat terug."
    else
        wis
        stop "De bestanden staan terug, maar $ONDERWERP werkt nog niet. Typ: sudo ./storing.sh installeer"
    fi
}

# ---------- hoofdprogramma ----------

controleer_systeem
commando=${1:-}

for bestand in basis "${ONDERWERPEN[@]}"; do
    . "$HIER/onderwerpen/$bestand.sh" || stop "Het bestand onderwerpen/$bestand.sh ontbreekt."
done

case $commando in
    installeer)
        controleer_root "$@"
        installeer ;;
    start|check|hint|oplossing|herstel)
        controleer_root "$@"
        controleer_klaar
        shift
        "$commando" "$@" ;;
    *)
        gebruik ;;
esac
