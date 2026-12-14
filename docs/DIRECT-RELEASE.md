# Desktop-Releases auf GitHub

Dieses Verfahren veröffentlicht die **vollständige App mit Cache-Leerung** aus dem Schema `DNSRefresh`. Der [Mac App Store](RELEASE.md) nutzt getrennte Secrets und ein eigenes Schema.

## Einmalige Einrichtung

Das GitHub-Environment `direct-release` gehört ausschließlich der Desktop-Signatur. Verwende einen eigenen Apple-Team-API-Schlüssel für die Notarisierung und ein **Developer ID Application**-Zertifikat mit privatem Schlüssel. Exportiere die Signaturidentität aus der Schlüsselbundverwaltung als passwortgeschützte P12. Hinterlege die folgenden Werte unter **Settings → Environments → direct-release**. Private Dateien bleiben außerhalb des Projektverzeichnisses.

| Art | Name | Inhalt |
| --- | --- | --- |
| Variable | APPLE_TEAM_ID | Zehnstellige Apple-Team-ID |
| Secret | DEVELOPER_ID_P12_BASE64 | Base64 der P12 mit dem Developer-ID-Application-Zertifikat und seinem Schlüssel |
| Secret | DEVELOPER_ID_PASSWORD | Passwort der P12 |
| Secret | NOTARY_KEY_ID | Schlüssel-ID des Apple-Team-API-Schlüssels |
| Secret | NOTARY_ISSUER_ID | Issuer-ID aus App Store Connect |
| Secret | NOTARY_KEY_P8_BASE64 | Base64 der zugehörigen P8 |

Verwende für die Signatur nur geprüfte Commits auf `main`. Prüfe vor Freigabe des Environments den Commit, das Build-Skript, das Xcode-Projekt und den Release-Workflow. Gib bei fehlenden Secrets keine Ersatzsignatur frei. [Apple beschreibt das Verfahren für Notarisierung und direkten Vertrieb](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

## Eine Version veröffentlichen

1. Warte auf die grüne CI für `main`.
2. Öffne [Release DNS Refresh for macOS](https://github.com/sushidev-team/dns-refresh/actions/workflows/release.yml), klicke **Run workflow**, wähle `main` und gib eine neue Versionsnummer wie `v1.2.0` ein. Alternativ löst ein gepushter Git-Tag im Format `vX.Y.Z` auf einem Commit aus `main` denselben Ablauf aus.
3. Prüfe den Auftrag im Environment `direct-release` und erteile die Freigabe. Die Versionsnummer des Tags wird auch in die App geschrieben.
4. Der Workflow testet, baut Intel und Apple Silicon, signiert, übermittelt das Paket an Apple und heftet die Notarisierungsbestätigung an die App. Nach erneutem Entpacken prüft er Signatur, Ticket und Gatekeeper. Erst dann erzeugt er SHA-256-Prüfsumme und GitHub-Herkunftsnachweis und veröffentlicht ZIP und Prüfsumme gemeinsam.
5. Kontrolliere die [Downloads](https://github.com/sushidev-team/dns-refresh/releases) und [verifiziere die ZIP-Datei](../SECURITY.md#verify-a-download).

Verwende den Workflow vor der Veröffentlichung. Bei [unveränderlichen GitHub Releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases) lassen sich Dateien nach dem Veröffentlichen nicht mehr austauschen oder hinzufügen. Eine Korrektur braucht eine neue Versionsnummer. Bei Fehlern vor der Veröffentlichung zuerst den Workflow und gegebenenfalls den unveröffentlichten Entwurf prüfen.

Nach dem ersten stabilen Release funktionieren diese dauerhaften Links.

- [Neueste Version](https://github.com/sushidev-team/dns-refresh/releases/latest)
- [ZIP für macOS](https://github.com/sushidev-team/dns-refresh/releases/latest/download/DNS-Refresh-macOS.zip)
- [SHA256SUMS](https://github.com/sushidev-team/dns-refresh/releases/latest/download/SHA256SUMS)
