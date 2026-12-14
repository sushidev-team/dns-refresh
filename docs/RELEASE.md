# DNS Refresh im Mac App Store

Das Xcode-Schema `DNSStore` liefert eine Universal-App für Intel und Apple Silicon ab macOS 14. Es enthält keine AppleScripts, privilegierten Helfer oder Cache-Leerung. [App Review 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility) verlangt eine Sandbox und untersagt die Anforderung von Root-Rechten. Die lokale Ausgabe bleibt im Schema `DNSRefresh`.

## GitHub

Das [öffentliche Repository](https://github.com/sushidev-team/dns-refresh) enthält getrennte Workflows für die [Desktop-Downloads](DIRECT-RELEASE.md) und den Mac App Store. Pushes und Pull Requests starten die CI ohne Apple-Zugangsdaten. Die CI prüft die beiden Test-Suiten, baut die Desktop-App und ein lokal signiertes Store-Archiv, prüft die Sprachressourcen und Sandbox-Rechte und stellt die Texte als Vorschau bereit. Das Vorschauarchiv dient nur der Prüfung.

## Einmalig bei Apple einrichten

1. Im Apple-Developer-Konto eine explizite App-ID für `dev.sushi.dns` registrieren. In App Store Connect eine macOS-App mit derselben ID anlegen. Verfügbarkeit von „DNS Refresh“ prüfen. Als Primärsprache ist Deutsch vorgesehen. Die SKU kannst du frei wählen, zum Beispiel `DNSREFRESH-MAC`.
2. Im App-Store-Entwurf die Version aus `project.yml` verwenden. Vor dem ersten Textimport die Kontaktdaten für App Review hinterlegen. Die Hinweise in [review-notes.txt](review-notes.txt) gehen mit den Texten an Apple.
3. Ein Zertifikat für Apple Distribution oder Mac App Distribution und eines für Mac Installer Distribution mit den zugehörigen privaten Schlüsseln in **eine** passwortgeschützte P12 exportieren. Das Mac-App-Store-Provisioning-Profil für diese App-ID und das App-Zertifikat erstellen. Die Zertifikate für den direkten Vertrieb per Developer ID sind für diesen Workflow ungeeignet.
4. Für den Upload einen Team-API-Schlüssel für App Store Connect mit ausreichenden Rechten für diese App und ihre Metadaten einrichten. Die P8-Datei sicher außerhalb des Repos aufbewahren. Den API-Zugriff und die betreffenden Verträge im Apple-Konto prüfen.
5. [Supportentwurf](support.md) und [Datenschutzentwurf](privacy.md) mit tatsächlichem Anbieter und Kontakt ergänzen, prüfen und über öffentliche HTTPS-Seiten verfügbar machen. Die Links in einem privaten GitHub-Repo sind dafür ungeeignet. Die App zeigt den Datenschutzlink aus dem Release-Build im Datenschutzfenster.
6. In App Store Connect vor dem Einreichen Datenschutzangaben, Altersfreigabe, Kategorie, Preis, Vertriebsgebiete, Inhaltsrechte, Exportfragen und ggf. EU-Händlerangaben prüfen. Das Privacy Manifest beschreibt die App. Für die Angaben im Store zusätzlich die Datenverarbeitung der optionalen DNS-Anbieter beurteilen. [Apple erklärt die Angaben zum Datenschutz](https://developer.apple.com/app-store/app-privacy-details/).

## GitHub-Environment

Unter **Settings → Environments** das Environment `app-store` auf `main` begrenzen. Eine Freigabe durch den Release-Verantwortlichen ist empfehlenswert. Bei allen Dateien Base64 ohne Zeilenumbruch verwenden. Die Dateien und Passwörter gehören ausschließlich in den geschützten Secret-Speicher.

| Variable | Wert |
| --- | --- |
| APPLE_TEAM_ID | Zehnstellige Team-ID für Signatur und Profil |
| PRIVACY_URL | Öffentliche HTTPS-URL der Datenschutzerklärung mit Pfad |
| SUPPORT_URL | Öffentliche HTTPS-URL der Supportseite mit Pfad |
| MARKETING_URL | Optionale Produktseite |
| STORE_COPYRIGHT | Jahr und tatsächlicher Rechteinhaber |

| Secret | Wert |
| --- | --- |
| MAC_CERTIFICATES_P12_BASE64 | Gemeinsame P12 beider Signaturidentitäten als Base64 |
| MAC_CERTIFICATES_PASSWORD | Passwort der P12 |
| MAC_PROFILE_BASE64 | Mac App Store .provisionprofile als Base64 |
| ASC_KEY_ID | Key-ID des Team-API-Schlüssels |
| ASC_ISSUER_ID | Issuer-ID aus App Store Connect |
| ASC_KEY_P8_BASE64 | P8 des Team-API-Schlüssels als Base64 |

Beispiel für den Import ohne Ausgabe im Terminal. Den Pfad anpassen und den Befehl nur im richtigen GitHub-Repo ausführen.

```sh
base64 -i "$HOME/private/distribution.p12" | tr -d '\n' | gh secret set MAC_CERTIFICATES_P12_BASE64 --env app-store
```

## Manuell freigeben

Unter **Actions → Mac App Store → Run workflow** den Branch `main` wählen. Der Workflow läuft auf einem GitHub-gehosteten Mac und richtet für das Signieren einen temporären Schlüsselbund ein.

| Auswahl | Wirkung |
| --- | --- |
| `package` | Signiert die App und das Installationspaket. Stellt PKG und dSYM für sieben Tage als Artefakt bereit. Keine Übertragung an Apple. |
| `upload` | Erstellt ein neues signiertes Paket und lädt nur das Binary zu App Store Connect hoch. |
| `metadata` | Aktualisiert Produkttexte, URLs, Copyright und Review-Hinweise in der bearbeitbaren Version. Bestehende Screenshots bleiben erhalten. |
| `replace_screenshots` | Synchronisiert auch die Texte und ersetzt die Store-Screenshots. Vorher sichern, wenn in App Store Connect andere Bilder gepflegt wurden. |

Zuerst `package`, dann `upload` und für die erste vollständige Produktseite `replace_screenshots` wählen. Nach der Verarbeitung bei Apple den Build in App Store Connect auswählen und Texte, Bilder und Datenschutzangaben prüfen. Einreichung und Veröffentlichung bleiben manuell. Siehe [Apple zum Build-Upload](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/) und [Fastlane Deliver](https://docs.fastlane.tools/actions/deliver/).

Bei einer Folgeversion die Marketingversion in `project.yml` erhöhen und `xcodegen generate` ausführen. Die Buildnummer kommt aus der GitHub-Laufnummer und dem Versuch. Bei bestehender App den Startwert in `scripts/package.sh` mit der zuletzt hochgeladenen Nummer abgleichen. Versionshinweise für Updates vor der Einreichung in App Store Connect ergänzen.

## Texte und Bilder pflegen

- `Locales/ui.psv` enthält die UI der Store-Ausgabe. Jede Zeile enthält einen Sprachcode und alle Texte, getrennt durch das Zeichen |. Nach Änderungen `python3 scripts/localize.py` ausführen und den String-Katalog mit einchecken.
- `Locales/store.psv` enthält Untertitel, Keywords, Überschriften, Werbetexte und Beschreibungsteile. Die englische Fassung wird für Großbritannien und die USA verwendet. Die 24 Lokalisierungen entsprechen den 23 europäischen Produktseitensprachen und US-Englisch. [Apple unterstützt je nach Store unterschiedliche Sprachen](https://developer.apple.com/help/app-store-connect/reference/app-information/app-store-localizations/).
- `python3 scripts/listing.py` schreibt die einzelnen Fastlane-Dateien nach `build/listing/metadata`. Gib die drei URL-Variablen vor dem Aufruf an, um sie auch in der lokalen Vorschau zu sehen.
- `scripts/marketing.sh` erzeugt je zwei [Mac-Screenshots](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) in 2880 × 1800 Pixeln. `scripts/marketing.sh de-DE` rendert nur Deutsch. Die SwiftUI-Ansicht wird mit festen Beispieldaten ohne Live-Abfragen gerendert. Das Layout steht in `Marketing/Render.swift`. Bilder und `Marketing/manifest.json` gemeinsam einchecken.
- Der manuelle Workflow **Render Mac screenshots** liefert alternativ den regenerierten Inhalt von `Marketing/` als ZIP. Prüfe das Ergebnis visuell und übernimm die Dateien ins Repo. Der Workflow schreibt keine Commits.
- Die CI prüft die Zuordnung der Texte zu den Bildern, Größe und Farbraum sowie Fastlanes Erkennung aller Mac-Screenshots. Bei einem neuen macOS- oder Xcode-Design die Bilder erneut ansehen. Vor der Veröffentlichung insbesondere die Übersetzungen fachlich und muttersprachlich prüfen.

## Lokal prüfen

Xcode mit Swift 6, Python 3, Ruby aus `.ruby-version` und Bundler verwenden. XcodeGen ist nur nötig, wenn sich die Projektdefinition ändert.

```sh
bundle install
scripts/ci.sh
bundle exec ruby scripts/validate_listing.rb
bundle exec fastlane lanes
```

Für die Store-Ausgabe sind alle 24 EU-Amtssprachen sowie weitere europäische Sprachen und Varianten enthalten. Die vollständige Liste steht in `Locales/ui.psv`. Regionale und Minderheitensprachen sind nur teilweise abgedeckt. Die Sprachwahl folgt den macOS-Einstellungen.
