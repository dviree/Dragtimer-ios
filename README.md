# Dragtimer iOS

Native, fristående iPhone-app för dragövningar. iOS 16 och senare.

- 3 sekunders förberedelse.
- 3 drag på 10 sekunder och 3 sekunders vila mellan dragen.
- Cirkulär nedräkning, svensk röst och av/på-knapp för ljud.
- Starta nu hoppar över förberedelsen. Timern pausas när appen blir inaktiv.
- Ingen internetanslutning eller inloggning behövs.

## Installera

Hämta [Dragtimer.ipa](https://raw.githubusercontent.com/dviree/Dragtimer-ios/main/downloads/Dragtimer.ipa) direkt, eller välj ett senare SDK-bygge från [Releases](../../releases). Den direkta filen är ett korskompilerat ARM64-paket för iPhone med en verifierad ad hoc-signatur i binären. Den är testad för timerlogik och paketstruktur men inte provkörd på en fysisk iPhone. IPA:n måste signeras med en giltig iOS-profil, exempelvis via AltStore eller SideStore.

## Bygga

Kör `bash build.sh` på en Mac med Xcode och iOS SDK. GitHub Actions testar timerlogiken, bygger appen och publicerar IPA-filen som både byggartefakt och en preliminär release.

Testa enbart tiderna med `cc test.c -o /tmp/test-drag && /tmp/test-drag`.

Appen är skriven i Objective-C med UIKit. Interfaces.h är enbart till för korskompilering utan SDK. Mac-bygget använder Apples officiella SDK.

Korskompilera samma källkod på Linux med `python3 -m pip install ziglang==0.13.0` och `python3 scripts/build-cross.py`. Skriptet kör timer-testet, verifierar kodsignaturens SHA-256-hashar och ZIP-paketet före leverans. Det officiella SDK-bygget i Actions rekommenderas när det är tillgängligt.
