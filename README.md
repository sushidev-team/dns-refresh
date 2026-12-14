<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="116" alt="DNS Refresh">
</p>

<h1 align="center">DNS Refresh for macOS</h1>

<p align="center">
  Flush the DNS cache, check DNS records and compare resolver answers on your Mac.
</p>

<p align="center">
  <a href="https://github.com/sushidev-team/dns-refresh/releases"><strong>Mac downloads</strong></a> ·
  <a href="#build-from-source">Build from source</a> ·
  <a href="SECURITY.md">Security</a> ·
  <a href="#deutsch">Deutsch</a>
</p>

[![macOS build](https://github.com/sushidev-team/dns-refresh/actions/workflows/ci.yml/badge.svg)](https://github.com/sushidev-team/dns-refresh/actions/workflows/ci.yml)

DNS Refresh is a small native SwiftUI utility for macOS 14 and later. It runs on Apple silicon and Intel Macs. Use it after a DNS change to see why your Mac and a public resolver may still return different IP addresses.

## Download and use

Open [GitHub Releases](https://github.com/sushidev-team/dns-refresh/releases) and look for **DNS-Refresh-macOS.zip**. If no release is listed yet, [build from source](#build-from-source). For a published release, [verify the download](SECURITY.md#verify-a-download), unzip it and move DNS Refresh to Applications.

The full desktop app uses German controls.

| Action | Shortcut | What happens |
| --- | --- | --- |
| DNS-Cache leeren | ⌘R | Requests macOS authorization to refresh the local DNS cache. |
| DNS-Check öffnen | ⌘D | Opens the DNS lookup window. No admin rights needed. |
| Prüfen | Return | Checks a domain or URL. Select A, AAAA, CNAME, MX, TXT, NS, SRV, CAA or SOA. |
| Kopieren | | Copies the current report with available TTL values. |

The network lookup uses the default resolver, which can differ from macOS on a VPN. Public comparison is off by default. When enabled, Cloudflare and Google receive the hostname and record type over DNS over HTTPS. URL paths, fragments and query strings stay on your Mac. Flushing does not clear router, browser or upstream DNS caches.

## Build from source

With Xcode and Swift 6 installed, run the following commands. The app has no third-party runtime dependencies.

```sh
git clone https://github.com/sushidev-team/dns-refresh.git
cd dns-refresh
scripts/build-direct.sh
open "build/DerivedData/Build/Products/Release/DNS Refresh.app"
```

To run the tests, open `DNSRefresh.xcodeproj` and select the `DNSRefresh` scheme. The tests replace the privileged operation with harmless commands.

## Project

[Desktop releases](docs/DIRECT-RELEASE.md) · [Mac App Store workflow](docs/RELEASE.md) · [Store listing](Marketing/Store.md) · [Store screenshots](Marketing/screenshots)

The separate sandboxed `DNSStore` target focuses on DNS lookups, with 50 UI localizations. It does not request administrator privileges. Both targets use `dev.sushi.dns`. Install one edition at a time.

## Deutsch

Native SwiftUI-App für macOS ab Version 14 mit der Bundle-ID `dev.sushi.dns`.

| Xcode-Schema | Funktion |
| --- | --- |
| `DNSStore` | Mac App Store mit Sandbox, DNS-Abfragen und optionalem Vergleich über HTTPS in 50 Sprachvarianten |
| `DNSRefresh` | Lokale deutschsprachige Version mit Cache-Leerung und DNS-Check |

Beide Builds verwenden `dev.sushi.dns`. Installiere sie getrennt, da macOS sie als dieselbe App behandelt. Für den Store ausschließlich das Schema `DNSStore` verwenden. [Apples Richtlinie 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility) verlangt die Sandbox und schließt die Anforderung von Root-Rechten aus.

**[Mac-App-Store-Anleitung](docs/RELEASE.md)** · [Übersetzungen](Locales/ui.psv) · [Produkttexte](Marketing/Store.md) · [Textquellen](Locales/store.psv) · [Marketingbilder](Marketing/screenshots) · [Review-Hinweise](docs/review-notes.txt)

## Store-Version

Gib eine Domain oder URL ein und drücke die Eingabetaste. A und AAAA werden über macOS aufgelöst. Mit dem Schalter für den Vergleich fragst du zusätzlich Cloudflare und Google über DNS over HTTPS ab. Für CNAME, MX, TXT, NS, SRV, CAA und SOA ist der Vergleich erforderlich. Kopieren legt den Bericht inklusive verfügbarer TTL-Werte in die Zwischenablage.

## Lokale Version

Klicke auf „DNS-Cache leeren“ oder drücke ⌘R im App-Fenster. Bestätige bei Bedarf die Freigabe in macOS. Die App speichert lokal den Zeitpunkt des letzten erfolgreichen Aufrufs.

DNS Refresh sendet über `/usr/bin/killall -HUP mDNSResponder` ein Signal an den DNS-Dienst von macOS. Nur dieser feste Befehl läuft mit Adminrechten. Die App empfängt und speichert kein Passwort. Die Erfolgsmeldung bestätigt, dass das Signal gesendet wurde. Sie prüft keine einzelne Domain.

DNS-Einträge in Browsern, Routern und bei DNS-Anbietern können weiterhin zwischengespeichert sein. Die App ändert weder DNS-Server noch die Hosts-Datei.

## Entwicklung

Öffne `DNSRefresh.xcodeproj` in Xcode und starte das Schema `DNSRefresh`. Für die mitgelieferte Projektdatei sind keine weiteren Pakete nötig. Die lokale Signatur ist für den eigenen Mac gedacht.

Die Tests verwenden Ersatzbefehle und benötigen keine Adminrechte.

```sh
xcodebuild test -scheme DNSRefresh -destination 'platform=macOS' -derivedDataPath build/DerivedData
xcodebuild build -scheme DNSRefresh -configuration Release -destination 'platform=macOS' -derivedDataPath build/DerivedData
```

Die fertige App liegt in `build/DerivedData/Build/Products/Release/DNS Refresh.app`. Bei Änderungen an `project.yml` erzeugt `xcodegen generate` die Projektdatei neu. Das App-Symbol lässt sich mit `swift Tools/Icon.swift` neu zeichnen.

## DNS-Check der lokalen Version

Öffne mit ⌘D den DNS-Check. Gib eine Domain oder URL ein und drücke die Eingabetaste. Die App fragt nur den Hostnamen ab. Pfad, Suchparameter und Fragment bleiben lokal. Für den Check werden keine Adminrechte benötigt.

- Bei A und AAAA vergleicht die App die Auflösung durch macOS (`dscacheutil`) mit der Standardabfrage über `dig`. Bei VPNs und mehreren Netzwerken können beide Wege unterschiedliche DNS-Server verwenden.
- CNAME, MX, TXT, NS, SRV, CAA und SOA werden über `dig` abgefragt.
- Der Vergleich mit Cloudflare und Google ist standardmäßig ausgeschaltet. Wenn du ihn aktivierst, laufen diese Abfragen über DNS over HTTPS. Die Netzwerkabfrage über den Standard-DNS-Server kann von VPN-Regeln abweichen.
- Die TTL ist die kleinste gemeldete Gültigkeitsdauer der angezeigten Einträge in Sekunden. Unterschiedliche Antworten sind unter anderem bei geografischer Lastverteilung und nach DNS-Änderungen möglich.
- Bei A und AAAA zeigt die App passende domänenspezifische DNS-Regeln aus der aktiven macOS-Konfiguration an. Sie liest dafür lokal `scutil --dns` und verändert keine Einstellungen.
