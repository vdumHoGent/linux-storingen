# Onderwerp 6: cron en scripts

cron_pakketten=(cron)

SCRIPT=/home/noor/bin/backup.sh
KOPIE=/srv/backup

cron_bestanden() {
    echo $SCRIPT
    echo /var/spool/cron/crontabs/noor
    echo /srv/documenten/verslag.txt
    echo $KOPIE/documenten.tar.gz
    echo $KOPIE/backup.log
    # hier komt de back-up terecht als je het kapotte script als root start
    echo /documenten.tar.gz
    echo /backup.log
}

cron_installeer() {
    mkdir -p /srv/documenten $KOPIE /home/noor/bin
    schrijf /srv/documenten/verslag.txt 644 noor:noor <<'EOF'
Verslag van de vergadering: alles is goedgekeurd.
EOF

    schrijf $SCRIPT 755 noor:noor <<'EOF'
#!/bin/bash
# Maakt een back-up van de documenten.

BRON=/srv/documenten
DOEL=/srv/backup

if [ -d "$BRON" ]; then
    tar -czf "$DOEL/documenten.tar.gz" -C "$BRON" .
    echo "$(date '+%d/%m %H:%M') back-up gemaakt" >> "$DOEL/backup.log"
fi
EOF

    crontab -u noor - <<'EOF'
# minuut uur dag maand weekdag commando
* * * * * /home/noor/bin/backup.sh
EOF
}

cron_toestand() {
    chown noor:noor /srv/documenten $KOPIE /home/noor/bin
    chmod 755 /srv/documenten $KOPIE /home/noor/bin
    herstart cron
}

# Start de taken van Noor zoals cron dat doet: als Noor en met de omgeving die cron meegeeft.
# Zo moet je bij check niet wachten tot de volgende minuut.
cron_werkt() {
    local crontab taak instellingen ref gelukt=1
    draait cron || return 1
    crontab=$(crontab -u noor -l 2>/dev/null) || return 1
    mapfile -t instellingen < <(sed -nE 's/^\s*([A-Za-z_]+)\s*=\s*"?([^"]*)"?\s*$/\1=\2/p' <<< "$crontab")
    ref=$(mktemp)
    while read -r taak; do
        stil runuser -u noor -- env -i HOME=/home/noor LOGNAME=noor SHELL=/bin/sh \
            PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
            "${instellingen[@]}" timeout 20 sh -c 'cd && exec "$SHELL" -c "$1"' sh "$taak" < /dev/null
    done < <(sed -nE 's/^\s*(\*(\/1)?\s+){5}//p' <<< "$crontab")       # enkel taken die elke minuut lopen
    [[ $KOPIE/documenten.tar.gz -nt $ref ]] &&
        tar -tzf $KOPIE/documenten.tar.gz 2>/dev/null | grep -q verslag.txt && gelukt=0
    rm -f "$ref"
    if [[ $gelukt -eq 0 && -n $(find $SCRIPT -perm -o+w 2>/dev/null) ]]; then
        REDEN="Nu kan iedereen op de server het script wijzigen. Dat is niet veilig."
        return 1
    fi
    return $gelukt
}

# Doet alsof de laatste back-ups op deze tijdstippen gemaakt zijn.
cron_laatste() {
    local tijd
    rm -f $KOPIE/backup.log
    for tijd in "$@"; do
        echo "$(date -d "$tijd" '+%d/%m %H:%M') back-up gemaakt" >> $KOPIE/backup.log
    done
    chown noor:noor $KOPIE/backup.log
    touch -d "$tijd" $KOPIE/backup.log $KOPIE/documenten.tar.gz
}

# ---------- fout 1: verkeerd tijdstip in de crontab ----------

cron_1_klacht() {
    cat <<'EOF'
"Ik ben Noor. Er hoort elke minuut een nieuwe back-up te komen
in /srv/backup. In het logboek backup.log staan er veel te weinig."
EOF
}

cron_1_maak() {
    local uur
    uur=$(date '+%F %H:00')
    crontab -u noor -l | sed 's/^\* \* \* \* \*/0 * * * */' | crontab -u noor -
    cron_laatste "$uur 2 hours ago" "$uur 1 hour ago" "$uur"
}

cron_1_hints=(
    "Bekijk de tijden in het logboek: cat /srv/backup/backup.log. Bekijk ook de taken van Noor: sudo crontab -u noor -l"
    "De eerste vijf velden zijn: minuut, uur, dag, maand en weekdag. Wat staat er bij minuut?"
    "Een 0 bij minuut betekent: enkel om het uur stipt. Een * betekent: elke minuut."
)

cron_1_oplossing() {
    cat <<'EOF'
OORZAAK
In de crontab van Noor staat 0 bij de minuten.
De taak loopt dan maar één keer per uur.

OPLOSSING
1. sudo crontab -u noor -e
     verander:  0 * * * * /home/noor/bin/backup.sh
     in:        * * * * * /home/noor/bin/backup.sh
2. sudo crontab -u noor -l
3. cat /srv/backup/backup.log
     (na een minuut komt er een regel bij)
EOF
}

# ---------- fout 2: geen volledig pad in de crontab ----------

cron_2_klacht() {
    cat <<'EOF'
"Ik ben Noor. De back-up in /srv/backup is van gisteren.
Er hoort elke minuut een nieuwe te komen.
Als ik zelf backup.sh typ, werkt het wel."
EOF
}

cron_2_maak() {
    crontab -u noor -l | sed 's|/home/noor/bin/backup.sh|backup.sh|' | crontab -u noor -
    cron_laatste "yesterday 17:28" "yesterday 17:29" "yesterday 17:30"
}

cron_2_hints=(
    "Start cron de taak wel? Kijk met: sudo journalctl -u cron -n 20. Bekijk ook de taak: sudo crontab -u noor -l"
    "Word Noor met sudo su - noor en vraag waar het script staat: which backup.sh"
    "Cron kijkt niet in de map bin van Noor. Schrijf in een crontab altijd het volledige pad."
)

cron_2_oplossing() {
    cat <<'EOF'
OORZAAK
In de crontab staat backup.sh zonder pad.
Cron kijkt niet in /home/noor/bin en vindt het script dus niet.

OPLOSSING
1. sudo su - noor -c "which backup.sh"
2. sudo crontab -u noor -e
     verander:  * * * * * backup.sh
     in:        * * * * * /home/noor/bin/backup.sh
3. cat /srv/backup/backup.log
     (na een minuut komt er een regel bij)
EOF
}

# ---------- fout 3: script is niet uitvoerbaar ----------

cron_3_klacht() {
    cat <<'EOF'
"Ik ben Noor. Gisteren heb ik een nieuwe versie van mijn script
/home/noor/bin/backup.sh op de server gezet.
Sindsdien komt er geen back-up meer bij in /srv/backup."
EOF
}

cron_3_maak() {
    chmod 644 $SCRIPT
    cron_laatste "yesterday 17:28" "yesterday 17:29" "yesterday 17:30"
}

cron_3_hints=(
    "Word Noor met sudo su - noor en start het script zelf: /home/noor/bin/backup.sh"
    "Bekijk de rechten van het script: sudo ls -l /home/noor/bin/backup.sh"
    "Een script moet uitvoerbaar zijn. Dan staat er een x bij de rechten."
)

cron_3_oplossing() {
    cat <<'EOF'
OORZAAK
Het script is niet uitvoerbaar: er staat geen x bij de rechten.

OPLOSSING
1. sudo ls -l /home/noor/bin/backup.sh
2. sudo chmod 755 /home/noor/bin/backup.sh
3. sudo ls -l /home/noor/bin/backup.sh
4. cat /srv/backup/backup.log
     (na een minuut komt er een regel bij)
EOF
}

# ---------- fout 4: fout in het script ----------

cron_4_klacht() {
    cat <<'EOF'
"Ik ben Noor. Gisteren heb ik mijn script backup.sh wat netter gemaakt.
Sindsdien komt er geen back-up meer bij in /srv/backup.
Aan de crontab heb ik niets veranderd."
EOF
}

cron_4_maak() {
    sed -i 's/^DOEL=/DOEL = /' $SCRIPT
    cron_laatste "yesterday 17:28" "yesterday 17:29" "yesterday 17:30"
}

cron_4_hints=(
    "Start het script zelf als Noor en lees de eerste melding: sudo -u noor /home/noor/bin/backup.sh"
    "De melding noemt een regelnummer. Toon het script met nummers: sudo cat -n /home/noor/bin/backup.sh"
    "Vergelijk de regels met BRON en DOEL. Een spatie telt in bash."
)

cron_4_oplossing() {
    cat <<'EOF'
OORZAAK
In het script staat DOEL = /srv/backup, met spaties rond het = teken.
Bash denkt dan dat DOEL een commando is.

OPLOSSING
1. sudo nano /home/noor/bin/backup.sh
     verander:  DOEL = /srv/backup
     in:        DOEL=/srv/backup
2. sudo -u noor /home/noor/bin/backup.sh
3. ls -l /srv/backup
EOF
}
