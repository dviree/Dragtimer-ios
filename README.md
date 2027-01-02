# Dragtimer iOS

Native, fristående iPhone-app för dragövningar. iOS 16.2 och senare.

- 3 sekunders förberedelse, tre drag à 10 sekunder och två viloperioder à 3 sekunder.
- Cirkulär nedräkning, svensk röst och ljudsignaler som fortsätter under passet när skärmen låses. Appen väljer automatiskt den bästa tillgängliga svenska iOS-rösten (Premium, därefter Förbättrad och Standard) med lugnare tempo och korta naturliga fraser. Ladda vid behov ner en röst av högre kvalitet via iOS hjälpmedelsinställningar; aktuell röst visas i appens informationsvy.
- Live Activity med nedräkning på låsskärmen och Dynamic Island (på kompatibla iPhone-modeller). Aktiviteten avslutas direkt när passet avslutas eller avbryts så länge iOS tillåter körning.
- Vid ljud av eller ett systemavbrott kan iOS pausa appens process. Nedräkningen använder ändå ett absolut slutdatum och visar inte negativ tid. Om iOS suspenderar appen före slutet städas aktiviteten vid nästa öppning. Ingen tyst ljudloop används.
- Dagliga lokala iOS-påminnelser 09:00, 13:00 och 19:00 med användarens notisbehörighet. De behöver ingen bakgrundsprocess eller server.
- Vid fullföljt pass spelas en tydlig dubbelsignal vid timer noll. Live Activity och träningstimern avslutas direkt; ljudsessionen stängs när slutsignalen har spelats färdigt (cirka en sekund). Vid avbrott eller ljud av spelas ingen slutsignal.

## Installera

Hämta den senaste SDK-byggda IPA-filen under [Releases](../../releases). Installera via SideStore och behåll tillägget DragtimerLive när SideStore frågar om app extensions. Tillåt notiser i iOS och kontrollera att Live Activities är aktiverade för Dragtimer.

## Bygga

Kör `bash build.sh` på en Mac med Xcode och iOS SDK. GitHub Actions testar timerlogiken, bygger SwiftUI-appen och dess ActivityKit/WidgetKit-tillägg, verifierar båda signaturerna och publicerar IPA-filen.

Appen använder endast lokala iOS-API:er. Det tidigare nedladdningspaketet under downloads var version 1.0.1 och saknar Live Activity.

## Releaser

Varje automatiskt skapad release börjar som ett utkast. GitHub Actions bygger `Dragtimer.ipa`, laddar upp filen, laddar ned den igen och jämför innehållet innan releasen publiceras. Ett manuellt publicerat release-tag får också ett IPA-bygge. Om en publicering misslyckas läggs den inte ut utan verifierad IPA. Workflowet kontrollerar även att samtliga publicerade releaser innehåller `Dragtimer.ipa`.
