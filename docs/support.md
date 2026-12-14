# DNS Refresh für macOS

**Supportentwurf. Vor Veröffentlichung einen erreichbaren Supportkontakt und die Datenschutzseite verlinken.**

Gib eine Domain oder eine Webadresse ein. Wähle A für IPv4 oder AAAA für IPv6 und drücke die Eingabetaste. Die App zeigt an, welche Adressen macOS für diese Domain liefert.

## Warum unterscheiden sich die Ergebnisse?

DNS-Dienste können Antworten unterschiedlich lange speichern. Auch ein VPN, eine eigene Regel für eine Domain oder die regionale Verteilung eines Dienstes kann für abweichende Ergebnisse sorgen. TTL gibt bei den öffentlichen Antworten die kürzeste gemeldete Gültigkeitsdauer in Sekunden an. Sie ist keine Garantie dafür, wann alle Server dieselbe Antwort liefern.

## Wie prüfe ich andere Einträge?

Schalte den Vergleich mit Cloudflare und Google ein. Dann stehen auch MX, TXT, NS, CNAME, SRV, CAA und SOA zur Verfügung. Beim Vergleich erhalten beide Dienste den Domainnamen, den Eintragstyp und die IP-Adresse deiner Verbindung. Für interne Domains empfiehlt sich die Abfrage über macOS allein.

## Wie melde ich einen Fehler?

Gib die verwendete macOS-Version, die App-Version und den Eintragstyp an. Mit „Kopieren“ erhältst du den Bericht. Entferne vor dem Teilen vertrauliche Domainnamen, interne Adressen und sensible TXT-Inhalte.
