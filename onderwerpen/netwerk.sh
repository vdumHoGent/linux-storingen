# Onderwerp 8: netwerk (netplan)
# Enkel de virtuele kaart oefen0 gaat stuk. Je echte netwerkkaart blijft ongemoeid.

netwerk_pakketten=(iputils-ping)

NETPLAN=/etc/netplan/60-oefen.yaml

netwerk_bestanden() {
    # ook de andere bestanden, voor als je per ongeluk het verkeerde wijzigt
    find /etc/netplan -name '*.yaml'
}

netwerk_installeer() { :; }     # het netwerk zelf komt uit basis.sh

# basis_toestand past netplan opnieuw toe. Is de server opgestart zonder adres op oefen0,
# dan ligt enkel de DHCP-server nog plat.
netwerk_toestand() {
    stil systemctl is-active isc-dhcp-server || herstart isc-dhcp-server
}

netwerk_werkt() {
    local instellingen
    # na "netplan apply" duurt het even voor alles klaar is
    stil /usr/lib/systemd/systemd-networkd-wait-online -i oefen0 --timeout=5
    # nu in orde: het adres, de router, het bijkantoor en de namen
    ip -4 address show dev oefen0 | grep -q "inet $SERVER/24 " || return 1
    stil ping -c 1 -W 2 192.168.77.254 || return 1
    stil ping -c 1 -W 2 10.77.5.10 || return 1
    timeout 5 resolvectl query --cache=no -4 www.oefen.test 2>/dev/null | grep -q "$SERVER" || return 1
    # ook na een herstart: wat maakt netplan van het bestand?
    REDEN="Nu werkt het. Maar na een herstart van de server is het probleem er weer."
    instellingen=$(netplan_uitkomst) || return 1
    grep -qx "Address=$SERVER/24" <<< "$instellingen" || return 1
    grep -qx "DNS=$SERVER" <<< "$instellingen" || return 1
    grep -A 3 -x "Destination=10.77.5.0/24" <<< "$instellingen" | grep -qx "Gateway=192.168.77.254" || return 1
    REDEN=
}

# ---------- fout 1: verkeerd ingesprongen ----------

netwerk_1_klacht() {
    cat <<'EOF'
"Niemand op kantoor kan de server nog bereiken op 192.168.77.1.
Gisteren heeft een collega de netwerkinstellingen aangepast
en de server herstart."
EOF
}

netwerk_1_maak() {
    sed -i 's/^      addresses:$/     addresses:/' $NETPLAN
    netplan_oefen0
    ip -4 address flush dev oefen0
}

netwerk_1_hints=(
    "Heeft de kaart oefen0 nog een adres? Kijk met: ip a"
    "Pas de netwerkinstellingen opnieuw toe en lees de melding: sudo netplan apply"
    "In YAML telt elke spatie. Regels die bij elkaar horen, staan even ver naar rechts. Vergelijk addresses: met optional:"
)

netwerk_1_oplossing() {
    cat <<'EOF'
OORZAAK
In het netplan-bestand staat addresses: een spatie te ver naar links.
Netplan kan het bestand niet lezen en oefen0 krijgt geen adres.

OPLOSSING
1. sudo nano /etc/netplan/60-oefen.yaml
     verander:  [5 spaties]addresses:
     in:        [6 spaties]addresses:
2. sudo netplan apply
3. ip a show oefen0
4. ping -c 2 192.168.77.254
EOF
}

# ---------- fout 2: verkeerd netwerkmasker ----------

netwerk_2_klacht() {
    cat <<'EOF'
"Vanaf de server krijg ik geen antwoord van de andere toestellen.
Zelfs de router 192.168.77.254 antwoordt niet op ping."
EOF
}

netwerk_2_maak() {
    sed -i 's|- 192.168.77.1/24$|- 192.168.77.1/30|' $NETPLAN
    netplan_oefen0
}

netwerk_2_hints=(
    "Bekijk het adres van de server en wat erachter staat: ip a show oefen0"
    "Het getal na de schuine streep bepaalt hoe groot het netwerk is. Valt 192.168.77.254 binnen dat netwerk?"
    "Het netwerk is 192.168.77.0/24. Pas /etc/netplan/60-oefen.yaml aan."
)

netwerk_2_oplossing() {
    cat <<'EOF'
OORZAAK
Het adres van de server staat op /30 in plaats van /24.
De server denkt dat zijn netwerk maar loopt van .1 tot .2.

OPLOSSING
1. sudo nano /etc/netplan/60-oefen.yaml
     verander:  - 192.168.77.1/30
     in:        - 192.168.77.1/24
2. sudo netplan apply
3. ip a show oefen0
4. ping -c 2 192.168.77.254
EOF
}

# ---------- fout 3: verkeerde router ----------

netwerk_3_klacht() {
    cat <<'EOF'
"Vanaf de server kan ik ons bijkantoor niet bereiken:
ping 10.77.5.10 geeft geen antwoord.
De toestellen in ons eigen netwerk antwoorden wel."
EOF
}

netwerk_3_maak() {
    sed -i 's/via: 192.168.77.254$/via: 192.168.77.253/' $NETPLAN
    netplan_oefen0
}

netwerk_3_hints=(
    "Het bijkantoor zit in een ander netwerk. Langs waar stuurt de server dat verkeer? Kijk met: ip route"
    "Achter via staat het adres van de router. Antwoordt dat adres op ping?"
    "De router is 192.168.77.254. Pas de route aan in /etc/netplan/60-oefen.yaml"
)

netwerk_3_oplossing() {
    cat <<'EOF'
OORZAAK
De route naar 10.77.5.0/24 gaat via 192.168.77.253.
Dat toestel bestaat niet. De router is 192.168.77.254.

OPLOSSING
1. sudo nano /etc/netplan/60-oefen.yaml
     verander:  via: 192.168.77.253
     in:        via: 192.168.77.254
2. sudo netplan apply
3. ip route
4. ping -c 2 10.77.5.10
EOF
}

# ---------- fout 4: verkeerde dns-server ----------

netwerk_4_klacht() {
    cat <<'EOF'
"Als ik op de server ping www.oefen.test typ, wordt de naam niet gevonden.
Met ping 192.168.77.1 lukt het wel.
Op de laptops van mijn collega's werkt de naam gewoon."
EOF
}

netwerk_4_maak() {
    sed -i 's/addresses: \[192.168.77.1\]$/addresses: [192.168.77.10]/' $NETPLAN
    netplan_oefen0
}

netwerk_4_hints=(
    "Welke DNS-server gebruikt deze server zelf? Kijk met: resolvectl status oefen0"
    "De DNS-server is 192.168.77.1. Vraag het hem rechtstreeks: dig www.oefen.test @192.168.77.1"
    "Zoek nameservers in /etc/netplan/60-oefen.yaml"
)

netwerk_4_oplossing() {
    cat <<'EOF'
OORZAAK
Bij nameservers staat een verkeerd adres: 192.168.77.10.
De DNS-server is 192.168.77.1.

OPLOSSING
1. sudo nano /etc/netplan/60-oefen.yaml
     verander:  addresses: [192.168.77.10]
     in:        addresses: [192.168.77.1]
2. sudo netplan apply
3. resolvectl status oefen0
4. ping -c 2 www.oefen.test
EOF
}
