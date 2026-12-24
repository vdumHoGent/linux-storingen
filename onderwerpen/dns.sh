# Onderwerp 1: dns (bind9)

dns_pakketten=(bind9 bind9-dnsutils)

dns_bestanden() {
    echo /etc/bind/named.conf.local
    echo /etc/bind/named.conf.options
    echo /etc/bind/db.oefen.test
    echo /etc/bind/db.192.168.77
}

dns_installeer() {
    schrijf /etc/bind/named.conf.local 644 root:bind <<'EOF'
// Zones van de storingstrainer

zone "oefen.test" {
    type master;
    file "/etc/bind/db.oefen.test";
};

zone "77.168.192.in-addr.arpa" {
    type master;
    file "/etc/bind/db.192.168.77";
};
EOF

    schrijf /etc/bind/db.oefen.test 644 root:bind <<'EOF'
$TTL 60
@          IN  SOA  ns1.oefen.test. beheer.oefen.test. (
                    1        ; serienummer
                    3600     ; refresh
                    900      ; retry
                    604800   ; expire
                    60 )     ; negatieve cache

@          IN  NS   ns1.oefen.test.

ns1        IN  A    192.168.77.1
www        IN  A    192.168.77.1
bestanden  IN  A    192.168.77.1
printer    IN  A    192.168.77.50
router     IN  A    192.168.77.254
EOF

    schrijf /etc/bind/db.192.168.77 644 root:bind <<'EOF'
$TTL 60
@          IN  SOA  ns1.oefen.test. beheer.oefen.test. (
                    1        ; serienummer
                    3600     ; refresh
                    900      ; retry
                    604800   ; expire
                    60 )     ; negatieve cache

@          IN  NS   ns1.oefen.test.

1          IN  PTR  ns1.oefen.test.
50         IN  PTR  printer.oefen.test.
254        IN  PTR  router.oefen.test.
EOF
}

dns_toestand() {
    herstart named
    stil resolvectl flush-caches
}

dns_vraag() { dig +short +time=1 +tries=1 "$@" 2>/dev/null; }

dns_werkt() {
    local server
    draait named || return 1
    stil named-checkconf || return 1
    for server in 127.0.0.1 "$SERVER"; do
        [[ $(dns_vraag "@$server" www.oefen.test) == "$SERVER" ]] || return 1
        [[ $(dns_vraag "@$server" bestanden.oefen.test) == "$SERVER" ]] || return 1
        [[ $(dns_vraag "@$server" printer.oefen.test) == 192.168.77.50 ]] || return 1
        [[ $(dns_vraag "@$server" oefen.test NS) == ns1.oefen.test. ]] || return 1
        [[ $(dns_vraag "@$server" ns1.oefen.test) == "$SERVER" ]] || return 1
        [[ $(dns_vraag "@$server" -x 192.168.77.50) == printer.oefen.test. ]] || return 1
    done
}

# ---------- fout 1: puntkomma vergeten in named.conf.local ----------

dns_1_klacht() {
    cat <<'EOF'
"Ik krijg www.oefen.test niet open.
bestanden.oefen.test lukt ook niet.
Gisteren werkte alles nog."
EOF
}

dns_1_maak() {
    vervang /etc/bind/named.conf.local $'};\n\nzone' $'}\n\nzone'
    stil systemctl restart named
}

dns_1_hints=(
    "Kijk of de dienst draait: sudo systemctl status bind9"
    "Laat de configuratie nakijken: sudo named-checkconf"
    "Kijk net boven de regel uit de foutmelding. Hoe hoort een zone te eindigen?"
)

dns_1_oplossing() {
    cat <<'EOF'
OORZAAK
In named.conf.local ontbreekt een puntkomma na de eerste zone.
Daardoor start bind9 niet.

OPLOSSING
1. sudo nano /etc/bind/named.conf.local
     verander:  }
     in:        };
2. sudo named-checkconf
3. sudo systemctl restart bind9
4. dig @localhost www.oefen.test
EOF
}

# ---------- fout 2: punt vergeten in het zonebestand ----------

dns_2_klacht() {
    cat <<'EOF'
"Geen enkele naam van oefen.test werkt nog.
Mijn collega zegt dat de DNS-server gewoon draait."
EOF
}

dns_2_maak() {
    sed -i -E '/\sNS\s/ s/\.\s*$//' /etc/bind/db.oefen.test
    stil systemctl restart named
}

dns_2_hints=(
    "De dienst draait. Maar is de zone wel geladen? Kijk in de logs: sudo journalctl -u named"
    "Laat het zonebestand nakijken: sudo named-checkzone oefen.test /etc/bind/db.oefen.test"
    "In de melding staat oefen.test twee keer na elkaar. Welk teken ontbreekt er achter de naam?"
)

dns_2_oplossing() {
    cat <<'EOF'
OORZAAK
In het zonebestand ontbreekt de punt achter ns1.oefen.test.
Bind plakt er dan zelf nog eens oefen.test achter.
Die naam bestaat niet, dus de zone wordt niet geladen.

OPLOSSING
1. sudo nano /etc/bind/db.oefen.test
     verander:  @  IN  NS  ns1.oefen.test
     in:        @  IN  NS  ns1.oefen.test.
2. sudo named-checkzone oefen.test /etc/bind/db.oefen.test
3. sudo systemctl restart bind9
4. dig @localhost www.oefen.test
EOF
}

# ---------- fout 3: verkeerd adres bij www ----------

dns_3_klacht() {
    cat <<'EOF'
"De site www.oefen.test gaat niet open.
bestanden.oefen.test werkt wel."
EOF
}

dns_3_maak() {
    sed -i -E 's/^(www\s+IN\s+A\s+).*/\1192.168.77.11/' /etc/bind/db.oefen.test
    stil systemctl restart named
    stil resolvectl flush-caches
}

dns_3_hints=(
    "Vraag de naam zelf op: dig @localhost www.oefen.test"
    "Klopt dat adres? De website staat op deze server. Vergelijk met: ip a"
    "Kijk naar de regel van www in /etc/bind/db.oefen.test"
)

dns_3_oplossing() {
    cat <<'EOF'
OORZAAK
In de zone staat bij www een verkeerd IP-adres.
De controles geven geen fout, want de schrijfwijze klopt.

OPLOSSING
1. sudo nano /etc/bind/db.oefen.test
     verander:  www  IN  A  192.168.77.11
     in:        www  IN  A  192.168.77.1
2. sudo named-checkzone oefen.test /etc/bind/db.oefen.test
3. sudo systemctl restart bind9
4. dig @localhost www.oefen.test
EOF
}

# ---------- fout 4: bind luistert enkel op 127.0.0.1 ----------

dns_4_klacht() {
    cat <<'EOF'
"Op mijn laptop werkt geen enkele naam van oefen.test.
Mijn collega test op de server zelf met:
dig @localhost www.oefen.test
Daar werkt het wel."
EOF
}

dns_4_maak() {
    sed -i -E 's/^(\s*)listen-on-v6 .*/\1listen-on { 127.0.0.1; };\n&/' /etc/bind/named.conf.options
    stil systemctl restart named
}

dns_4_hints=(
    "Vraag de naam op via het netwerkadres: dig @192.168.77.1 www.oefen.test"
    "Kijk op welk adres poort 53 open staat: sudo ss -tulpn"
    "Zoek naar listen-on in /etc/bind/named.conf.options"
)

dns_4_oplossing() {
    cat <<'EOF'
OORZAAK
Bind luistert enkel op 127.0.0.1.
Andere toestellen krijgen dus geen antwoord.

OPLOSSING
1. sudo nano /etc/bind/named.conf.options
     verander:  listen-on { 127.0.0.1; };
     in:        listen-on { any; };
2. sudo named-checkconf
3. sudo systemctl restart bind9
4. dig @192.168.77.1 www.oefen.test
EOF
}
