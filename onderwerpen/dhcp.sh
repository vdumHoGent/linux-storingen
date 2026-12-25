# Onderwerp 3: dhcp (isc-dhcp-server)
# De server luistert enkel op oefen0. Er komt dus nooit een adres op je echte netwerk.

dhcp_pakketten=(isc-dhcp-server isc-dhcp-client)

dhcp_bestanden() {
    echo /etc/dhcp/dhcpd.conf
    echo /etc/default/isc-dhcp-server
}

dhcp_installeer() {
    schrijf /etc/default/isc-dhcp-server 644 root:root <<'EOF'
# Op welke netwerkkaart luistert de DHCP-server?
INTERFACESv4="oefen0"
INTERFACESv6=""
EOF

    schrijf /etc/dhcp/dhcpd.conf 644 root:root <<'EOF'
# DHCP-server van de storingstrainer

authoritative;
default-lease-time 600;
max-lease-time 7200;

subnet 192.168.77.0 netmask 255.255.255.0 {
  range 192.168.77.100 192.168.77.150;
  option routers 192.168.77.254;
  option domain-name-servers 192.168.77.1;
  option domain-name "oefen.test";
}

host printer {
  hardware ethernet 52:54:00:77:00:50;
  fixed-address 192.168.77.50;
}
EOF
    stil systemctl disable --now isc-dhcp-server6
    stil systemctl reset-failed isc-dhcp-server6
}

dhcp_toestand() {
    toestellen_uit
    herstart isc-dhcp-server
    toestellen_aan
}

# Vraagt een adres aan als laptop of printer, zonder het in te stellen.
# Toont wat de server antwoordt: ADRES ROUTER DNS DOMEIN
dhcp_vraag() {
    local pid=/run/dhclient-proef.pid leases=/var/lib/dhcp/dhclient-proef.leases
    rm -f $leases
    stil ip netns exec "$1" dhclient -1 -sf /bin/true -pf $pid -lf $leases eth0
    stil ip netns exec "$1" dhclient -x -sf /bin/true -pf $pid -lf $leases eth0
    awk '{ gsub(/[;"]/, "") }
         $1 == "fixed-address" { adres = $2 }
         $2 == "routers" { router = $3 }
         $2 == "domain-name-servers" { dns = $3 }
         $2 == "domain-name" { domein = $3 }
         END { print adres, router, dns, domein }' $leases 2>/dev/null
    rm -f $leases $pid
}

dhcp_werkt() {
    local adres router dns domein
    draait isc-dhcp-server || return 1
    read -r adres router dns domein < <(dhcp_vraag laptop)
    [[ $adres =~ ^192\.168\.77\.1[0-5][0-9]$ ]] || return 1
    [[ "$router $dns $domein" == "192.168.77.254 192.168.77.1 oefen.test" ]] || return 1
    read -r adres router dns domein < <(dhcp_vraag printer)
    [[ "$adres $router $dns" == "192.168.77.50 192.168.77.254 192.168.77.1" ]]
}

# ---------- fout 1: puntkomma vergeten in dhcpd.conf ----------

dhcp_1_klacht() {
    cat <<'EOF'
"Mijn laptop krijgt geen verbinding meer met het netwerk.
Er staat: geen IP-adres. Bij mijn collega's is het ook zo."
EOF
}

dhcp_1_maak() {
    sed -i 's/^\(\s*option routers .*\);/\1/' /etc/dhcp/dhcpd.conf
    toestellen_uit
    stil systemctl restart isc-dhcp-server
}

dhcp_1_hints=(
    "Kijk of de dienst draait: sudo systemctl status isc-dhcp-server"
    "Laat de configuratie nakijken: sudo dhcpd -t"
    "Kijk naar de regel uit de melding en naar de regel erboven. Hoe hoort een regel te eindigen?"
)

dhcp_1_oplossing() {
    cat <<'EOF'
OORZAAK
In dhcpd.conf ontbreekt een puntkomma na option routers.
Daardoor start de DHCP-server niet.

OPLOSSING
1. sudo nano /etc/dhcp/dhcpd.conf
     verander:  option routers 192.168.77.254
     in:        option routers 192.168.77.254;
2. sudo dhcpd -t
3. sudo systemctl restart isc-dhcp-server
4. sudo laptop dhclient -v eth0
EOF
}

# ---------- fout 2: verkeerde netwerkkaart ----------

dhcp_2_klacht() {
    cat <<'EOF'
"Niemand op kantoor krijgt nog een IP-adres.
Gisteren heeft iemand aan de server gewerkt."
EOF
}

dhcp_2_maak() {
    sed -i 's/^INTERFACESv4=.*/INTERFACESv4="oefen1"/' /etc/default/isc-dhcp-server
    toestellen_uit
    stil systemctl restart isc-dhcp-server
}

dhcp_2_hints=(
    "De controle met sudo dhcpd -t geeft geen fout. Kijk dan in de logs: sudo journalctl -u isc-dhcp-server"
    "In de logs staat de naam van een netwerkkaart. Bestaat die kaart? Kijk met: ip a"
    "De kaart staat ingesteld in /etc/default/isc-dhcp-server"
)

dhcp_2_oplossing() {
    cat <<'EOF'
OORZAAK
De DHCP-server moet luisteren op oefen1, maar die kaart bestaat niet.
De juiste kaart is oefen0.

OPLOSSING
1. sudo nano /etc/default/isc-dhcp-server
     verander:  INTERFACESv4="oefen1"
     in:        INTERFACESv4="oefen0"
2. sudo systemctl restart isc-dhcp-server
3. sudo systemctl status isc-dhcp-server
4. sudo laptop dhclient -v eth0
EOF
}

# ---------- fout 3: verkeerde dns-server doorgegeven ----------

dhcp_3_klacht() {
    cat <<'EOF'
"Mijn laptop heeft een IP-adres, maar www.oefen.test gaat niet open.
Met ping 192.168.77.1 krijg ik wel antwoord."
EOF
}

dhcp_3_maak() {
    sed -i 's/^\(\s*option domain-name-servers\) .*/\1 192.168.77.10;/' /etc/dhcp/dhcpd.conf
    toestellen_uit
    stil systemctl restart isc-dhcp-server
    toestellen_aan
}

dhcp_3_hints=(
    "Het adres is in orde. Een laptop krijgt via DHCP nog meer mee dan een adres. Wat heb je nodig om namen op te zoeken?"
    "Bekijk welke DNS-server de laptop kreeg: sudo laptop cat /etc/resolv.conf"
    "De DNS-server is 192.168.77.1. Zoek domain-name-servers in /etc/dhcp/dhcpd.conf"
)

dhcp_3_oplossing() {
    cat <<'EOF'
OORZAAK
De DHCP-server geeft een verkeerde DNS-server door: 192.168.77.10.
De juiste is 192.168.77.1.

OPLOSSING
1. sudo nano /etc/dhcp/dhcpd.conf
     verander:  option domain-name-servers 192.168.77.10;
     in:        option domain-name-servers 192.168.77.1;
2. sudo dhcpd -t
3. sudo systemctl restart isc-dhcp-server
4. sudo laptop dhclient -v eth0
5. sudo laptop cat /etc/resolv.conf
EOF
}

# ---------- fout 4: verkeerd mac-adres bij de printer ----------

dhcp_4_klacht() {
    cat <<'EOF'
"Niemand kan nog printen. De printer had altijd adres 192.168.77.50.
Nu heeft hij plots een ander adres.
Op de sticker van de printer staat: MAC 52:54:00:77:00:50"
EOF
}

dhcp_4_maak() {
    sed -i 's/^\(\s*hardware ethernet\) .*/\1 52:54:00:77:00:05;/' /etc/dhcp/dhcpd.conf
    toestellen_uit
    stil systemctl restart isc-dhcp-server
    toestellen_aan
}

dhcp_4_hints=(
    "Bekijk welk adres de printer nu heeft: sudo printer ip a"
    "Hoe weet de server dat het de printer is? Bekijk het stuk host printer in /etc/dhcp/dhcpd.conf"
    "Vergelijk het MAC-adres in dhcpd.conf cijfer voor cijfer met dat op de sticker."
)

dhcp_4_oplossing() {
    cat <<'EOF'
OORZAAK
In dhcpd.conf staat een verkeerd MAC-adres bij de printer.
De server herkent hem niet en geeft een gewoon adres.

OPLOSSING
1. sudo nano /etc/dhcp/dhcpd.conf
     verander:  hardware ethernet 52:54:00:77:00:05;
     in:        hardware ethernet 52:54:00:77:00:50;
2. sudo dhcpd -t
3. sudo systemctl restart isc-dhcp-server
4. sudo printer dhclient -v eth0
EOF
}
