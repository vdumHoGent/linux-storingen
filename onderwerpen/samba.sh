# Onderwerp 2: samba

samba_pakketten=(samba smbclient)

SHARE=/srv/samba/verkoop

samba_bestanden() {
    echo /etc/samba/smb.conf
    echo /var/lib/samba/private/passdb.tdb
    echo $SHARE/prijzen.txt
}

samba_installeer() {
    local naam
    schrijf /etc/samba/smb.conf 644 root:root <<'EOF'
# Samba van de storingstrainer

[global]
   workgroup = OEFEN
   server role = standalone server
   log file = /var/log/samba/log.%m
   max log size = 1000
   hosts allow = 127.0.0.1 192.168.77.0/24

[verkoop]
   comment = Map van verkoop
   path = /srv/samba/verkoop
   valid users = @verkoop
   writable = yes
   create mask = 0660
   directory mask = 2770
EOF

    mkdir -p $SHARE
    schrijf $SHARE/prijzen.txt 660 root:verkoop <<'EOF'
stoel   45 euro
tafel  120 euro
lamp    30 euro
EOF

    # "oefen" is geen echt wachtwoord: het geldt enkel voor deze oefenshare
    for naam in noor wannes; do
        printf 'oefen\noefen\n' | stil smbpasswd -s -a "$naam"
    done
}

samba_toestand() {
    basis_gebruikers
    mkdir -p $SHARE
    chown root:verkoop $SHARE
    chmod 2770 $SHARE
    herstart smbd nmbd
}

# Voert smbclient uit als een gebruiker, met welk wachtwoord hij ook heeft: samba_als GEBRUIKER COMMANDO
samba_als() {
    local hash
    hash=$(pdbedit -L -w -u "$1" 2>/dev/null | cut -d: -f4)
    [[ $hash =~ ^[0-9A-F]{32}$ ]] || return 1
    PASSWD=$hash smbclient "//$SERVER/verkoop" -U "$1" --pw-nt-hash -c "$2" 2>&1
}

samba_werkt() {
    local naam uit
    draait smbd || return 1
    for naam in noor wannes; do
        uit=$(samba_als "$naam" "get prijzen.txt /dev/null; put /etc/hostname .proef; del .proef") || return 1
        [[ $uit != *NT_STATUS* ]] || return 1
    done
    if [[ -n $(find $SHARE -maxdepth 0 -perm -o+w) ]]; then
        REDEN="Nu mag iedereen op de server in de map schrijven. Dat is niet veilig."
        return 1
    fi
}

# ---------- fout 1: schrijffout in een optie van smb.conf ----------

samba_1_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop.
In onze gedeelde map kan ik alles lezen, maar niets opslaan."
EOF
}

samba_1_maak() {
    sed -i 's/^\(\s*\)writable =/\1wirtable =/' /etc/samba/smb.conf
    stil systemctl restart smbd
}

samba_1_hints=(
    "Test zelf: smbclient //localhost/verkoop -U noor (wachtwoord: oefen). Typ dan: put /etc/hostname test.txt"
    "Laat de configuratie nakijken: testparm"
    "Testparm kent een van de opties niet. Lees die regel letter voor letter in /etc/samba/smb.conf"
)

samba_1_oplossing() {
    cat <<'EOF'
OORZAAK
In smb.conf staat een schrijffout: wirtable in plaats van writable.
Samba slaat die regel over. Een share is dan standaard alleen-lezen.

OPLOSSING
1. sudo nano /etc/samba/smb.conf
     verander:  wirtable = yes
     in:        writable = yes
2. testparm
3. sudo systemctl restart smbd
4. smbclient //localhost/verkoop -U noor
EOF
}

# ---------- fout 2: verkeerd pad in de share ----------

samba_2_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop.
Mijn wachtwoord wordt aanvaard, maar onze gedeelde map gaat niet open."
EOF
}

samba_2_maak() {
    sed -i 's/^\(\s*path = .*\)verkoop$/\1verkop/' /etc/samba/smb.conf
    stil systemctl restart smbd
}

samba_2_hints=(
    "Test zelf: smbclient //localhost/verkoop -U noor (wachtwoord: oefen). BAD_NETWORK_NAME betekent: map niet gevonden."
    "Kijk welk pad bij de share staat: testparm"
    "Bestaat dat pad echt? Vergelijk met: ls -l /srv/samba"
)

samba_2_oplossing() {
    cat <<'EOF'
OORZAAK
In smb.conf staat een verkeerd pad: /srv/samba/verkop.
Die map bestaat niet.

OPLOSSING
1. sudo nano /etc/samba/smb.conf
     verander:  path = /srv/samba/verkop
     in:        path = /srv/samba/verkoop
2. testparm
3. sudo systemctl restart smbd
4. smbclient //localhost/verkoop -U noor
EOF
}

# ---------- fout 3: gebruiker ontbreekt in samba ----------

samba_3_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop.
Ik kan niet meer inloggen op onze gedeelde map.
Bij mijn collega Wannes werkt het wel."
EOF
}

samba_3_maak() {
    stil smbpasswd -x noor
}

samba_3_hints=(
    "Test zelf: smbclient //localhost/verkoop -U noor (wachtwoord: oefen). LOGON_FAILURE gaat over de gebruiker of het wachtwoord."
    "Samba heeft een eigen lijst met gebruikers. Bekijk ze: sudo pdbedit -L"
    "Noor ontbreekt in die lijst. Voeg Noor toe met smbpasswd."
)

samba_3_oplossing() {
    cat <<'EOF'
OORZAAK
Noor bestaat in Linux, maar niet meer in Samba.
Samba heeft een eigen lijst met gebruikers en wachtwoorden.

OPLOSSING
1. sudo pdbedit -L
2. sudo smbpasswd -a noor
   (kies als wachtwoord: oefen)
3. smbclient //localhost/verkoop -U noor
EOF
}

# ---------- fout 4: verkeerde linux-rechten op de map ----------

samba_4_klacht() {
    cat <<'EOF'
"Ik ben Noor van verkoop.
Ik kan niets meer opslaan in onze gedeelde map. Lezen lukt nog wel."
EOF
}

samba_4_maak() {
    chown root:root $SHARE
    chmod 755 $SHARE
}

samba_4_hints=(
    "Laat de configuratie nakijken: testparm. Is die in orde, dan ligt het ergens anders."
    "Samba volgt ook de gewone rechten van Linux. Bekijk ze: ls -ld /srv/samba/verkoop"
    "Welke groep heeft de map? En mag die groep schrijven?"
)

samba_4_oplossing() {
    cat <<'EOF'
OORZAAK
Samba is goed ingesteld, maar de Linux-rechten op de map kloppen niet.
De map hoort bij de groep root, en enkel root mag schrijven.

OPLOSSING
1. ls -ld /srv/samba/verkoop
2. sudo chgrp verkoop /srv/samba/verkoop
3. sudo chmod 2770 /srv/samba/verkoop
4. smbclient //localhost/verkoop -U noor
EOF
}
