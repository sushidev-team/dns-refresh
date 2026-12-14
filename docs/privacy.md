# Datenschutz bei DNS Refresh für den Mac

**Entwurf für die Store-Ausgabe. Vor Veröffentlichung Anbieter, Kontakt, Stand und gegebenenfalls erforderliche rechtliche Angaben ergänzen und prüfen.**

DNS Refresh benötigt kein Konto. Die App erstellt keinen Suchverlauf auf der Festplatte und verwendet keine Werbe- oder Analyse-SDKs. Die letzte Eingabe und das Ergebnis bleiben während der Nutzung im Fenster sichtbar. Wenn du „Kopieren“ auswählst, gelangen die angezeigten Ergebnisse in die Zwischenablage des Systems.

Für A- und AAAA-Abfragen nutzt DNS Refresh die Namensauflösung von macOS. Dabei können der DNS-Dienst des Netzwerks und der Systemcache beteiligt sein. Bei einer eingegebenen URL wird der Hostname abgefragt. Pfad, Suchparameter und Fragment gehören nicht zur DNS-Anfrage.

Wenn du den Vergleich einschaltest, sendet die App den Domainnamen und den Eintragstyp per DNS over HTTPS an Cloudflare und Google. Dabei sehen die Anbieter auch die IP-Adresse der Verbindung. Für andere Eintragstypen als A und AAAA ist dieser Vergleich erforderlich. Schalte ihn für vertrauliche interne Namen aus. Die Anbieter können Abfragedaten nach ihren eigenen Regeln protokollieren und verarbeiten.

Weitere Informationen findest du in den Datenschutzhinweisen von [Cloudflare](https://developers.cloudflare.com/1.1.1.1/privacy/public-dns-resolver/) und [Google Public DNS](https://developers.google.com/speed/public-dns/privacy).
