# Onderwerp 4: rechten (gebruikers, groepen, chmod, setgid)

rechten_pakketten=()

MAP=/srv/verkoop

rechten_bestanden() {
    echo /etc/passwd
    echo /etc/group
    echo /etc/shadow
    echo /etc/gshadow
    echo $MAP/klanten.txt
    echo $MAP/offerte.txt
    echo $MAP/planning.txt
}

rechten_installeer() {
    mkdir -p $MAP
    rm -f $MAP/planning.txt
    schrijf $MAP/klanten.txt 660 root:verkoop <<'EOF'
Bakkerij De Korrel
Garage Het Wiel
EOF
    schrijf $MAP/offerte.txt 660 root:verkoop <<'EOF'
Offerte voor Garage Het Wiel: 4 stoelen, 180 euro
EOF
}

rechten_toestand() {
    basis_gebruikers
    mkdir -p $MAP
    chown root:verkoop $MAP $MAP/klanten.txt $MAP/offerte.txt
    chmod 2770 $MAP
    chmod 660 $MAP/klanten.txt $MAP/offerte.txt
}

# Voert een commando uit als een oefengebruiker: als GEBRUIKER COMMANDO
als() { stil runuser -u "$1" -- sh -c "umask 002; $2"; }

rechten_werkt() {
    local naam bestand proef=$MAP/.proef bestanden=(klanten.txt offerte.txt)
    [[ ${FOUT:-} != rechten_4 ]] || bestanden+=(planning.txt)
    for bestand in "${bestanden[@]}"; do
        [[ -e $MAP/$bestand ]] || { REDEN="Het bestand $bestand is weg."; return 1; }
    done
    for naam in noor wannes; do
        stil runuser -l "$naam" -c true || return 1            # inloggen
        als "$naam" "ls $MAP" || return 1
        for bestand in "${bestanden[@]}"; do
            als "$naam" "test -r $MAP/$bestand -a -w $MAP/$bestand" || return 1
        done
    done
    # een nieuw bestand van Noor moet Wannes kunnen wijzigen
    rm -f $proef
    als noor "echo a > $proef" && als wannes "echo b >> $proef" || { rm -f $proef; return 1; }
    rm -f $proef
    if als nobody "ls $MAP"; then
        REDEN="Nu kan iedereen op de server in de map. Dat is niet veilig."
        return 1
    fi
}

# ---------- fout 1: gebruikers (shell staat op nologin) ----------

rechten_1_klacht() {
    cat <<'EOF'
"Ik ben Wannes. Ik kan niet meer inloggen op de server.
Er staat: This account is currently not available.
Noor kan wel inloggen."
EOF
}

rechten_1_maak() {
    stil usermod -s /usr/sbin/nologin wannes
}

rechten_1_hints=(
    "Probeer zelf in te loggen als Wannes: sudo su - wannes"
    "Vergelijk de regels van Noor en Wannes: cat /etc/passwd"
    "Het laatste stuk van de regel is de shell. Met nologin kan niemand inloggen."
)

rechten_1_oplossing() {
    cat <<'EOF'
OORZAAK
De shell van Wannes staat op /usr/sbin/nologin.
Daarmee lukt inloggen niet.

OPLOSSING
1. sudo usermod -s /bin/bash wannes
2. getent passwd wannes
3. sudo su - wannes -c whoami
EOF
}

# ---------- fout 2: groepen (niet in de groep) ----------

rechten_2_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop. Ik kan de map /srv/verkoop niet openen.
Mijn collega Wannes kan dat wel."
EOF
}

rechten_2_maak() {
    stil gpasswd -d noor verkoop
}

rechten_2_hints=(
    "Welke groep mag in de map? Kijk met: ls -ld /srv/verkoop"
    "Vergelijk de groepen van beide gebruikers: id noor en id wannes"
    "Voeg Noor toe aan de groep met usermod. Vergeet de a van -aG niet, anders verdwijnen de andere groepen."
)

rechten_2_oplossing() {
    cat <<'EOF'
OORZAAK
Noor zit niet in de groep verkoop.
Enkel die groep mag in de map.

OPLOSSING
1. id noor
2. sudo usermod -aG verkoop noor
3. id noor
4. sudo su - noor -c "ls -l /srv/verkoop"
EOF
}

# ---------- fout 3: chmod (geen x op de map) ----------

rechten_3_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop. In de map /srv/verkoop zie ik de namen
van de bestanden, maar ik kan er geen enkel openen.
Wannes heeft hetzelfde probleem."
EOF
}

rechten_3_maak() {
    chmod 2760 $MAP
}

rechten_3_hints=(
    "Kijk zelf als Noor: sudo su - noor. Typ dan: ls -l /srv/verkoop"
    "Bekijk de rechten van de map zelf: ls -ld /srv/verkoop"
    "Om in een map te gaan heeft de groep ook x nodig. Een hoofdletter S betekent: setgid, maar zonder x."
)

rechten_3_oplossing() {
    cat <<'EOF'
OORZAAK
De groep heeft geen x op de map (drwxrwS---).
Zonder x zie je de namen, maar kun je niets openen.

OPLOSSING
1. ls -ld /srv/verkoop
2. sudo chmod g+x /srv/verkoop
3. ls -ld /srv/verkoop
4. sudo su - noor -c "ls -l /srv/verkoop"
EOF
}

# ---------- fout 4: setgid ontbreekt ----------

rechten_4_klacht() {
    cat <<'EOF'
"Ik ben Wannes van verkoop. Noor heeft planning.txt in de map
/srv/verkoop gezet. Ik kan het lezen, maar niet wijzigen.
Met de oudere bestanden lukt dat wel.
Zorg dat het ook bij nieuwe bestanden in orde is."
EOF
}

rechten_4_maak() {
    rm -f $MAP/planning.txt
    chmod g-s $MAP
    als noor "echo 'maandag: vergadering' > $MAP/planning.txt"
}

rechten_4_hints=(
    "Vergelijk de bestanden: sudo ls -l /srv/verkoop. Wat is er anders bij planning.txt?"
    "Het nieuwe bestand kreeg de groep van Noor, niet die van de map. Bekijk de map: ls -ld /srv/verkoop"
    "Met setgid op de map krijgt elk nieuw bestand de groep van de map. Je ziet dan een s bij de groep."
)

rechten_4_oplossing() {
    cat <<'EOF'
OORZAAK
Op de map ontbreekt setgid (de s bij de groep).
Nieuwe bestanden krijgen dan de groep van de maker, hier noor.

OPLOSSING
1. ls -ld /srv/verkoop
2. sudo chmod g+s /srv/verkoop
3. sudo chgrp verkoop /srv/verkoop/planning.txt
4. sudo ls -l /srv/verkoop
EOF
}
