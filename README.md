# Dragtimer iOS

Native, fristående iPhone-app för dragövningar. iOS 16 och senare.

- 3 sekunders förberedelse.
- 3 drag på 10 sekunder och 3 sekunders vila mellan dragen.
- Cirkulär nedräkning, svensk röst och av/på-knapp för ljud.
- Starta nu hoppar över förberedelsen. Timern pausas när appen blir inaktiv.
- Ingen internetanslutning eller inloggning behövs.

## Installera

Hämta `Dragtimer.ipa` från [Releases](../../releases). IPA:n måste signeras med en giltig iOS-profil, exempelvis via AltStore eller SideStore.

## Bygga

Kör `bash build.sh` på en Mac med Xcode och iOS SDK. GitHub Actions testar timerlogiken, bygger appen och publicerar IPA-filen som både byggartefakt och en preliminär release.

Testa enbart tiderna med `cc test.c -o /tmp/test-drag && /tmp/test-drag`.

Appen är skriven i Objective-C med UIKit. Interfaces.h är enbart till för korskompilering utan SDK. Mac-bygget använder Apples officiella SDK.
