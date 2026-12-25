# Onderwerp 7: schijf (mount en fstab)
# We oefenen op een virtuele schijf van 64 MB. Je echte schijven blijven ongemoeid.

schijf_pakketten=()

DATA=/srv/data
SCHIJF=$STAAT/schijf.img
SCHIJF_UUID=3f1c7a52-9d0e-4b6f-8a21-5c77e0d41977

schijf_bestanden() {
    echo /etc/fstab
    echo /etc/systemd/system/oefen-schijf.service
}

schijf_installeer() {
    mkdir -p $DATA
    # Maakt van het bestand schijf.img een schijf, vroeg tijdens het opstarten.
    schrijf /etc/systemd/system/oefen-schijf.service 644 root:root <<EOF
[Unit]
Description=Virtuele schijf van de storingstrainer
DefaultDependencies=no
RequiresMountsFor=$STAAT
Wants=modprobe@loop.service
After=modprobe@loop.service systemd-remount-fs.service systemd-udevd.service
Before=local-fs.target
ConditionPathExists=$SCHIJF

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'losetup -j $SCHIJF | grep -q . || losetup --find $SCHIJF'

[Install]
WantedBy=local-fs.target
EOF

    # Enkel onze eigen regel in fstab, de andere regels blijven staan.
    sed -i -E '/^# Schijf van de storingstrainer$/d; \|^[^#]\S*\s+/srv/data\s|d' /etc/fstab
    [[ -z $(tail -c 1 /etc/fstab) ]] || echo >> /etc/fstab
    cat >> /etc/fstab <<EOF
# Schijf van de storingstrainer
UUID=$SCHIJF_UUID $DATA ext4 defaults,nofail 0 2
EOF
}

# De naam van de schijf, zoals /dev/loop5
schijf_naam() { losetup -n -O NAME -j "$SCHIJF" | head -1 | tr -d ' '; }

# Ontkoppelt de schijf, waar ze ook aangekoppeld is.
# Lukt niet zolang er een terminal in de map staat of een bestand open is.
schijf_los() {
    local naam doel
    naam=$(schijf_naam)
    [[ -n $naam ]] || return 0
    while read -r doel; do
        stil umount "$doel"
    done < <(findmnt -rn -o TARGET -S "$naam" | tac)
    ! stil findmnt -S "$naam"
}

schijf_toestand() {
    schijf_los
    if [[ ! -e $SCHIJF || $(blkid -p -s UUID -o value "$SCHIJF") != "$SCHIJF_UUID" ]]; then
        [[ -z $(schijf_naam) ]] || losetup -d "$(schijf_naam)"
        rm -f "$SCHIJF"
        truncate -s 64M "$SCHIJF"
        stil mkfs.ext4 -F -L oefen -U $SCHIJF_UUID "$SCHIJF"
    fi
    systemctl daemon-reload
    herstart oefen-schijf
    stil udevadm settle -t 10
    stil mount $DATA || stil mount -o remount,rw $DATA     # het tweede als ze niet los kon
    chown noor:noor $DATA
    [[ -s $DATA/archief.txt ]] || schrijf $DATA/archief.txt 644 noor:noor <<'EOF'
Archief van Noor: facturen van vorig jaar.
EOF
}

schijf_werkt() {
    local bron soort opties tijdelijk gelukt=1
    # nu in orde: de juiste schijf, de bestanden zijn er en Noor kan opslaan
    [[ $(findmnt -n -o UUID --mountpoint $DATA | tail -1) == "$SCHIJF_UUID" ]] || return 1
    stil runuser -u noor -- sh -c "test -s $DATA/archief.txt && echo a > $DATA/.proef && rm $DATA/.proef" || return 1
    # ook na een herstart: probeer de regel uit fstab op een andere plaats
    REDEN="Nu werkt het. Maar na een herstart van de server is het probleem er weer."
    read -r bron soort opties < <(findmnt --fstab -n -o SOURCE,FSTYPE,OPTIONS --mountpoint $DATA)
    [[ -n $bron && ",$opties," != *,noauto,* ]] || return 1
    tijdelijk=$(mktemp -d)
    if stil mount -t "$soort" -o "$opties" "$bron" "$tijdelijk"; then
        [[ $(findmnt -n -o UUID --mountpoint "$tijdelijk") == "$SCHIJF_UUID" ]] && gelukt=0
        stil umount "$tijdelijk"
    fi
    rmdir "$tijdelijk"
    [[ $gelukt -ne 0 ]] || REDEN=
    return $gelukt
}

# Past onze regel in fstab aan en doet alsof de server net herstart is: schijf_fstab 's/oud/nieuw/'
schijf_fstab() {
    if ! schijf_los; then
        terugzetten
        wis
        stop "De schijf is nog in gebruik. Staat er een terminal in $DATA? Typ daar eerst: cd"
    fi
    sed -i -E "\\|^UUID=\\S+ $DATA |$1" /etc/fstab
    systemctl daemon-reload
    stil mount $DATA
}

# ---------- fout 1: verkeerde UUID ----------

schijf_1_klacht() {
    cat <<'EOF'
"Ik ben Noor. Gisteren is de schijf voor mijn map /srv/data vervangen.
Sinds de server herstart is, is de map leeg."
EOF
}

schijf_1_maak() {
    schijf_fstab 's/^UUID=\S+/UUID=0b8e6c14-5d2f-4e7a-9c33-1fa2b4d60815/'
}

schijf_1_hints=(
    "Is de schijf aangekoppeld? Kijk met findmnt /srv/data. Door nofail in fstab geeft sudo mount -a hier geen foutmelding."
    "Laat fstab nakijken met sudo findmnt --verify. Bekijk ook welke schijven er zijn: sudo blkid"
    "Vergelijk de UUID van de schijf met naam (LABEL) oefen met die in /etc/fstab"
)

schijf_1_oplossing() {
    cat <<EOF
OORZAAK
In /etc/fstab staat nog de UUID van de oude schijf.
De nieuwe schijf wordt daarom niet aangekoppeld.

OPLOSSING
1. sudo blkid
2. sudo nano /etc/fstab
     verander:  UUID=0b8e6c14-5d2f-4e7a-9c33-1fa2b4d60815 $DATA ext4 defaults,nofail 0 2
     in:        UUID=$SCHIJF_UUID $DATA ext4 defaults,nofail 0 2
3. sudo systemctl daemon-reload
4. sudo mount -a
5. ls -l /srv/data
EOF
}

# ---------- fout 2: enkel lezen (ro) ----------

schijf_2_klacht() {
    cat <<'EOF'
"Ik ben Noor. Ik kan mijn bestanden in /srv/data lezen,
maar ik kan niets meer opslaan. Er staat: Read-only file system."
EOF
}

schijf_2_maak() {
    schijf_fstab 's/ defaults,nofail / ro,nofail /'
}

schijf_2_hints=(
    "Bekijk hoe de schijf aangekoppeld is: findmnt /srv/data. Let op de opties."
    "ro betekent read-only: enkel lezen. Waar staat welke opties een schijf krijgt?"
    "Zet in /etc/fstab defaults in plaats van ro. Koppel de schijf daarna opnieuw aan."
)

schijf_2_oplossing() {
    cat <<EOF
OORZAAK
In /etc/fstab staat de optie ro bij de schijf: enkel lezen.

OPLOSSING
1. sudo nano /etc/fstab
     verander:  UUID=$SCHIJF_UUID $DATA ext4 ro,nofail 0 2
     in:        UUID=$SCHIJF_UUID $DATA ext4 defaults,nofail 0 2
2. sudo systemctl daemon-reload
3. sudo mount -o remount,rw /srv/data
4. findmnt /srv/data
EOF
}

# ---------- fout 3: geen regel in fstab ----------

schijf_3_klacht() {
    cat <<'EOF'
"Ik ben Noor. Telkens als de server herstart is, is mijn map /srv/data leeg.
Een collega koppelt de schijf dan met de hand weer aan.
Zorg dat dit voortaan vanzelf gaat."
EOF
}

schijf_3_maak() {
    schijf_fstab d
}

schijf_3_hints=(
    "Welke schijven koppelt de server aan bij het opstarten? Kijk in /etc/fstab"
    "Zoek de UUID en het bestandssysteem (TYPE) van de schijf met naam (LABEL) oefen: sudo blkid"
    "Een regel in fstab ziet er zo uit: UUID=... /map ext4 defaults,nofail 0 2"
)

schijf_3_oplossing() {
    cat <<EOF
OORZAAK
In /etc/fstab staat geen regel voor /srv/data.
Bij het opstarten wordt de schijf dus niet aangekoppeld.

OPLOSSING
1. sudo blkid
2. sudo nano /etc/fstab
     voeg toe onderaan:  UUID=$SCHIJF_UUID $DATA ext4 defaults,nofail 0 2
3. sudo systemctl daemon-reload
4. sudo mount -a
5. ls -l /srv/data
EOF
}

# ---------- fout 4: verkeerd bestandssysteem ----------

schijf_4_klacht() {
    cat <<'EOF'
"Ik ben Noor. Mijn map /srv/data is leeg.
Gisteren heeft een collega /etc/fstab aangepast en de server herstart."
EOF
}

schijf_4_maak() {
    schijf_fstab 's/ ext4 / xfs /'
}

schijf_4_hints=(
    "Probeer alles uit fstab aan te koppelen en lees de melding: sudo mount -a"
    "Een schijf heeft een bestandssysteem, zoals ext4 of xfs. Bekijk welk: lsblk -f"
    "Vergelijk met het derde veld van de regel voor /srv/data in /etc/fstab"
)

schijf_4_oplossing() {
    cat <<EOF
OORZAAK
In /etc/fstab staat xfs als bestandssysteem.
De schijf gebruikt ext4.

OPLOSSING
1. lsblk -f
2. sudo nano /etc/fstab
     verander:  UUID=$SCHIJF_UUID $DATA xfs defaults,nofail 0 2
     in:        UUID=$SCHIJF_UUID $DATA ext4 defaults,nofail 0 2
3. sudo systemctl daemon-reload
4. sudo mount -a
5. ls -l /srv/data
EOF
}
