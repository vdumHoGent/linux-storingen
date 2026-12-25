# Onderwerp 5: apache

apache_pakketten=(apache2 curl)

SITE=/var/www/oefen

apache_bestanden() {
    echo /etc/apache2/apache2.conf
    echo /etc/apache2/ports.conf
    echo /etc/apache2/sites-available/000-default.conf
    echo /etc/apache2/sites-available/oefen.conf
    echo /etc/apache2/sites-enabled/000-default.conf
    echo /etc/apache2/sites-enabled/oefen.conf
    echo /var/www/html/index.html
    echo $SITE/index.html
}

apache_installeer() {
    schrijf /etc/apache2/ports.conf 644 root:root <<'EOF'
# Op welke poort luistert Apache?

Listen 80

<IfModule ssl_module>
    Listen 443
</IfModule>
EOF

    schrijf /etc/apache2/sites-available/oefen.conf 644 root:root <<'EOF'
# Website van de storingstrainer
<VirtualHost *:80>
    ServerName www.oefen.test
    DocumentRoot /var/www/oefen

    ErrorLog ${APACHE_LOG_DIR}/error.log
    CustomLog ${APACHE_LOG_DIR}/access.log combined
</VirtualHost>
EOF

    mkdir -p $SITE
    schrijf $SITE/index.html 644 root:root <<'EOF'
<html>
<head><title>Oefen</title></head>
<body><h1>Welkom bij Oefen</h1></body>
</html>
EOF

    # Een korte standaardpagina leest makkelijker in een terminal.
    schrijf /var/www/html/index.html 644 root:root <<'EOF'
<html>
<head><title>Apache2 Ubuntu Default Page: It works</title></head>
<body><h1>Apache2 Default Page</h1><p>It works!</p></body>
</html>
EOF
    stil a2ensite 000-default oefen
}

apache_toestand() {
    chown root:root $SITE
    chmod 755 $SITE
    herstart apache2
}

apache_werkt() {
    draait apache2 || return 1
    curl -s --max-time 5 --noproxy '*' --resolve www.oefen.test:80:192.168.77.1 http://www.oefen.test/ |
        grep -q 'Welkom bij Oefen' || return 1
    if [[ -n $(find $SITE -perm -o+w ! -type l) ]]; then
        REDEN="Nu kan iedereen op de server de website wijzigen. Dat is niet veilig."
        return 1
    fi
}

# ---------- fout 1: typfout in de configuratie ----------

apache_1_klacht() {
    cat <<'EOF'
"Onze website www.oefen.test ligt plat.
Mijn browser zegt: kan geen verbinding maken."
EOF
}

apache_1_maak() {
    sed -i 's/DocumentRoot/DocumentRot/' /etc/apache2/sites-available/oefen.conf
    stil systemctl restart apache2
}

apache_1_hints=(
    "Kijk of Apache draait: sudo systemctl status apache2"
    "Laat de configuratie nakijken: sudo apachectl configtest"
    "De melding noemt een bestand, een regel en een woord. Lees dat woord letter voor letter."
)

apache_1_oplossing() {
    cat <<'EOF'
OORZAAK
In oefen.conf staat een typfout: DocumentRot.
Daardoor start Apache niet.

OPLOSSING
1. sudo nano /etc/apache2/sites-available/oefen.conf
     verander:  DocumentRot /var/www/oefen
     in:        DocumentRoot /var/www/oefen
2. sudo apachectl configtest
3. sudo systemctl restart apache2
4. curl http://www.oefen.test
EOF
}

# ---------- fout 2: site staat niet aan ----------

apache_2_klacht() {
    cat <<'EOF'
"Als ik naar www.oefen.test surf, zie ik niet onze site.
Ik zie een pagina met: Apache2 Default Page. It works!"
EOF
}

apache_2_maak() {
    stil a2dissite oefen
    stil systemctl reload apache2
}

apache_2_hints=(
    "Apache draait, maar toont een andere site. Welke sites staan aan? Kijk in /etc/apache2/sites-enabled"
    "Vergelijk met de sites die er zijn: ls /etc/apache2/sites-available"
    "Een site zet je aan met a2ensite. Daarna moet je Apache herladen."
)

apache_2_oplossing() {
    cat <<'EOF'
OORZAAK
De site oefen staat niet aan.
Apache toont dan de standaardpagina.

OPLOSSING
1. ls /etc/apache2/sites-available /etc/apache2/sites-enabled
2. sudo a2ensite oefen
3. sudo systemctl reload apache2
4. curl http://www.oefen.test
EOF
}

# ---------- fout 3: Apache mag het bestand niet lezen ----------

apache_3_klacht() {
    cat <<'EOF'
"Op www.oefen.test staat plots: Forbidden.
You don't have permission to access this resource.
Gisteren heeft een collega de startpagina vervangen."
EOF
}

apache_3_maak() {
    chmod 600 $SITE/index.html
}

apache_3_hints=(
    "Kijk in het logboek van Apache: sudo tail /var/log/apache2/error.log"
    "Bekijk de rechten van de bestanden: ls -l /var/www/oefen"
    "Apache leest de bestanden als gebruiker www-data. Mag die gebruiker index.html lezen?"
)

apache_3_oplossing() {
    cat <<'EOF'
OORZAAK
index.html heeft rechten 600: enkel root mag het lezen.
Apache draait als www-data en krijgt dus geen toegang.

OPLOSSING
1. ls -l /var/www/oefen
2. sudo chmod 644 /var/www/oefen/index.html
3. curl http://www.oefen.test
EOF
}

# ---------- fout 4: verkeerde poort ----------

apache_4_klacht() {
    cat <<'EOF'
"www.oefen.test gaat niet open: verbinding geweigerd.
Mijn collega zegt dat Apache gewoon draait."
EOF
}

apache_4_maak() {
    sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/ports.conf
    stil systemctl restart apache2
}

apache_4_hints=(
    "Apache draait en de configuratie heeft geen typfouten. Hoe komt een browser bij Apache terecht?"
    "Bekijk op welke poort Apache luistert: sudo ss -tlnp"
    "Een website hoort op poort 80. De poort staat in /etc/apache2/ports.conf"
)

apache_4_oplossing() {
    cat <<'EOF'
OORZAAK
Apache luistert op poort 8080.
Een browser gebruikt poort 80.

OPLOSSING
1. sudo nano /etc/apache2/ports.conf
     verander:  Listen 8080
     in:        Listen 80
2. sudo systemctl restart apache2
3. sudo ss -tlnp
4. curl http://www.oefen.test
EOF
}
