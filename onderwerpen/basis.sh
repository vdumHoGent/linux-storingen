# Basis van de oefenomgeving: een afgesloten, virtueel netwerk.
#
#   server (deze VM)             router                 laptop en printer
#   oefen0: 192.168.77.1  -----  192.168.77.254  -----  eth0: adres via dhcp
#                                10.77.5.10 (bijkantoor)
#
# Dit raakt je echte netwerkkaart niet. De DHCP-server is van buitenaf niet bereikbaar.

SERVER=192.168.77.1

GEBRUIKERS=(noor wannes)        # oefengebruikers, zonder wachtwoord in Linux
GROEPEN=(verkoop)

basis_bestanden() {
    echo /etc/passwd
    echo /etc/group
    echo /etc/shadow
    echo /etc/gshadow
    echo /etc/hosts
    echo /etc/netplan/60-oefen.yaml
    echo /etc/systemd/system/oefen-netwerk.service
    echo /usr/local/sbin/oefen-netwerk
    echo /usr/local/bin/laptop
    echo /usr/local/bin/printer
    echo /etc/netns/laptop/dhcp/dhclient.conf
    echo /etc/netns/printer/dhcp/dhclient.conf
}

# Stopt als het oefennetwerk of een oefengebruiker al voor iets anders in gebruik is.
basis_vrij() {
    local naam
    if ip -4 route show | grep -v 'dev oefen0' | grep -q '192\.168\.77\.'; then
        stop "Het netwerk 192.168.77.0/24 is al in gebruik op deze VM. Er is niets gewijzigd."
    fi
    for naam in "${GEBRUIKERS[@]}"; do
        if stil id "$naam" && [[ $(getent passwd "$naam" | cut -d: -f5) != storingstrainer ]]; then
            stop "De gebruiker $naam bestaat al op deze VM. Er is niets gewijzigd."
        fi
    done
}

# Maakt de oefengebruikers en zet hun groepen en shell goed.
basis_gebruikers() {
    local naam
    for naam in "${GROEPEN[@]}"; do
        stil getent group "$naam" || groupadd "$naam"
    done
    for naam in "${GEBRUIKERS[@]}"; do
        stil id "$naam" || useradd -m -s /bin/bash -c storingstrainer "$naam"
        stil usermod -s /bin/bash -e "" "$naam"
    done
    stil usermod -G verkoop noor
    stil usermod -G verkoop wannes
    stil gpasswd -M noor,wannes verkoop    # altijd dezelfde volgorde
}

basis_installeer() {
    # Kent de server zijn eigen naam niet, dan klaagt sudo telkens als dns stuk is.
    stil getent -s files hosts "$(hostname)" || echo "127.0.1.1 $(hostname)" >> /etc/hosts

    schrijf /etc/netplan/60-oefen.yaml 600 root:root <<'EOF'
# Netwerk van de storingstrainer
network:
  version: 2
  ethernets:
    oefen0:
      optional: true
      addresses:
        - 192.168.77.1/24
      routes:
        - to: 10.77.5.0/24
          via: 192.168.77.254
      nameservers:
        search: [oefen.test]
        addresses: [192.168.77.1]
EOF

    schrijf /usr/local/sbin/oefen-netwerk 755 root:root <<'EOF'
#!/bin/bash
# Maakt het virtuele netwerk van de storingstrainer: oefen-netwerk start|stop

weg() {
    local naam
    for naam in laptop printer router; do
        ip netns pids "$naam" 2>/dev/null | xargs -r kill
        ip netns delete "$naam" 2>/dev/null
    done
    ip link delete oefen0 2>/dev/null
}

maak() {
    local naam
    for naam in router laptop printer; do
        ip netns add "$naam"
        ip -n "$naam" link set lo up
        mkdir -p "/etc/netns/$naam"
        touch "/etc/netns/$naam/resolv.conf"
    done

    ip link add oefen0 address 52:54:00:77:00:01 type veth peer name server netns router
    ip -n laptop link add eth0 address 52:54:00:77:00:10 type veth peer name laptop netns router
    ip -n printer link add eth0 address 52:54:00:77:00:50 type veth peer name printer netns router

    ip -n router link add br0 type bridge
    ip -n router address add 192.168.77.254/24 dev br0
    ip -n router address add 10.77.5.10/24 dev lo
    for naam in server laptop printer; do
        ip -n router link set "$naam" master br0 up
    done
    ip -n router link set br0 up
    ip -n laptop link set eth0 up
    ip -n printer link set eth0 up
    ip link set oefen0 up

    # wacht tot netplan het adres gezet heeft, anders start de DHCP-server te vroeg
    for _ in {1..40}; do
        ip -4 address show dev oefen0 | grep -q inet && break
        sleep 0.25
    done
}

case $1 in
    start) weg; maak ;;
    stop)  weg ;;
esac
exit 0
EOF

    schrijf /etc/systemd/system/oefen-netwerk.service 644 root:root <<'EOF'
[Unit]
Description=Virtueel netwerk van de storingstrainer
After=systemd-networkd.service
Before=named.service smbd.service nmbd.service isc-dhcp-server.service apache2.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/oefen-netwerk start
ExecStop=/usr/local/sbin/oefen-netwerk stop

[Install]
WantedBy=multi-user.target
EOF

    # "sudo laptop COMMANDO" en "sudo printer COMMANDO"
    # Elk toestel heeft een eigen /etc/dhcp en /etc/resolv.conf (zie: man ip-netns).
    # Zo verandert de dhcp-client van de laptop niets aan de server.
    local naam
    for naam in laptop printer; do
        mkdir -p "/etc/netns/$naam/dhcp/dhclient-enter-hooks.d" "/etc/netns/$naam/dhcp/dhclient-exit-hooks.d"
        schrijf "/etc/netns/$naam/dhcp/dhclient.conf" 644 root:root <<EOF
send host-name "$naam";
request subnet-mask, broadcast-address, routers, domain-name, domain-name-servers;
timeout 10;
EOF
        schrijf "/usr/local/bin/$naam" 755 root:root <<'EOF'
#!/bin/bash
# Voert een commando uit op de virtuele laptop of printer van de storingstrainer.
naam=$(basename "$0")
[[ $EUID -eq 0 ]] || { echo "Gebruik sudo: sudo $naam $*"; exit 1; }
[[ $# -gt 0 ]] || { echo "Voorbeeld: sudo $naam ip a"; exit 1; }
if [[ $1 == dhclient ]]; then
    # begin telkens opnieuw, zoals een toestel dat net opstart
    pkill -F "/run/dhclient-$naam.pid" 2>/dev/null
    rm -f "/run/dhclient-$naam.pid" "/var/lib/dhcp/dhclient-$naam.leases"
    ip -n "$naam" -4 address flush dev eth0
    shift
    set -- dhclient -pf "/run/dhclient-$naam.pid" -lf "/var/lib/dhcp/dhclient-$naam.leases" "$@"
fi
exec ip netns exec "$naam" "$@"
EOF
    done
    systemctl daemon-reload
}

# Zet laptop en printer uit: geen dhcp-client meer en geen adres.
toestellen_uit() {
    local naam
    for naam in laptop printer; do
        stil pkill -F "/run/dhclient-$naam.pid"
        rm -f "/run/dhclient-$naam.pid" "/var/lib/dhcp/dhclient-$naam.leases"
        stil ip -n "$naam" -4 address flush dev eth0
        : > "/etc/netns/$naam/resolv.conf"
    done
}

# Zet laptop en printer aan: ze vragen een adres, tenzij ze er al een hebben.
toestellen_aan() {
    local naam
    for naam in laptop printer; do
        ip -n "$naam" -4 address show dev eth0 2>/dev/null | grep -q inet ||
            stil "/usr/local/bin/$naam" dhclient -1 eth0 &
    done
    wait
}

# Zet het netplan-bestand om naar instellingen voor systemd-networkd en toont ze. Lukt enkel zonder fouten.
netplan_uitkomst() {
    local map rc
    map=$(mktemp -d)
    install -D -m 600 /etc/netplan/60-oefen.yaml "$map/etc/netplan/60-oefen.yaml"
    stil netplan generate --root-dir "$map"
    cat "$map/run/systemd/network/10-netplan-oefen0.network" 2>/dev/null
    rc=$?
    rm -rf "$map"
    return $rc
}

# Past het netplan-bestand toe op oefen0, zonder "netplan apply".
# Zo wordt je echte netwerkkaart niet opnieuw ingesteld.
netplan_oefen0() {
    local instellingen=/run/systemd/network/10-netplan-oefen0.network uitkomst
    if uitkomst=$(netplan_uitkomst); then
        mkdir -p "$(dirname $instellingen)"
        echo "$uitkomst" | schrijf $instellingen 640 root:systemd-network
    else
        rm -f $instellingen
    fi
    stil resolvectl revert oefen0
    stil networkctl reload
    stil networkctl reconfigure oefen0
}

basis_toestand() {
    stil systemctl start systemd-networkd
    stil systemctl enable oefen-netwerk
    if ! ip link show oefen0 >/dev/null 2>&1 || [[ $(ip netns list | grep -cE '^(router|laptop|printer)\b') -ne 3 ]]; then
        stil systemctl restart oefen-netwerk
    fi
    ip link set oefen0 up
    netplan_oefen0
    for _ in {1..40}; do
        ip -4 address show dev oefen0 | grep -q "$SERVER/24" && break
        sleep 0.25
    done
    stil resolvectl flush-caches
}
