# P5 • Kładka i mokradła

## Etap 3 — wykonaj teraz

Przeczytaj kladka.json. Węzeł P5 ma X=-250, Z=320. Osie wychodzą ze wspólnego punktu na północ po R06, na wschód po R06 i na zachód po R07. Razem ok. 154 m. Sprawdź każdy odcinek na rzeczywistym terrain_stage2. Dane są w światowych metrach XZ. Pobierz wysokości pod osią i po bokach w odstępach najwyżej 1 m. Zmierz spadki na wejściach. Sprawdź, czy R06 oraz R07 nadal pokrywają się z osiami. Przy ręcznych korektach terenu lub przebiegu preferuj bieżący szlak i opisz zmianę.

Wyznacz pas 3 m w każdą stronę od osi, a wokół rozgałęzienia zachowaj pełną rezerwę P5 z roads/sites.json. Żadnych drzew, korzeni, kłód, dużych skał, wysokich trzcin ani ich kolizji w tej strefie. Szczególnie chroń trzy wejścia. Pozostaw przejście pieszo oraz działające testy tras. Wzdłuż zewnętrznych brzegów pasa zaprojektuj nieregularne plamy trzcin, ciemny torf, mech i wilgotne pnie. Nie okalaj szlaku dwiema prostymi liniami zieleni. Niskie rośliny poza szlakiem mogą ukryć w przyszłości podstawy pali. Nie zmieniaj poziomu jeziora. Nie zalewaj R06/R07.

Wynik tego etapu to gotowe otoczenie, wolny korytarz i zapisane próbki XYZ do późniejszej budowy. Sprawdź z wysokości gracza każdy z trzech kierunków. Nie buduj teraz kolizji nieistniejącej kładki.

## Etap 4 — projekt do zachowania

Proponowana szerokość użytkowa 1,4 m. W węźle wspólna platforma ok. 3,6 × 3,6 m i trzy łagodne wejścia. Układaj konstrukcję po długości łuku, wyrównaj profil wysokości na podstawie pomiarów etapu 3. Zostaw prześwit nad mokrym gruntem, unikaj ostrych załamań i schodów na końcach. Deski poprzeczne o zmiennej szerokości 15–24 cm, małe szczeliny, nierówne końce i sporadyczne uszkodzenia poza bezpiecznym środkiem. Podłużnice i pale w odstępach zależnych od krzywizny. Częściowo urwane poręcze, zużyte krawędzie, pojedyncze zardzewiałe łączenia, ciemne podstawy i porosty. Zachowaj przejrzystą sylwetkę z daleka.

Wygeneruj elementy w lokalnym układzie opartym na stycznej do osi. UV wzdłuż włókien deski. Losowe przesunięcie UV i subtelne różnice koloru. Na pojedynczą deskę najlepiej wykorzystać jednolite usłojenie Rough Wood. Wielodeskową teksturę Weathered Planks stosuj tylko po wyborze pojedynczych pasów lub na zbiorczych modułach. Nie maluj miniaturowego pomostu na każdej desce. Grupuj powtarzalne elementy w sektorach i uprość modele w oddali. Kolizja ciągła, bez haczenia na szczelinach. Krótkie proste bryły dopasowane do łuków, z minimalnymi zakładkami. Sprawdź lądowanie po L na właściwej powierzchni. Przygotuj oznaczenie powierzchni drewnianej pod przyszłe kroki i skrzypienie.

## Materiały opcjonalne na później

Nie są wymagane w etapie 3. Nie trzeba pobierać gotowego modelu kładki. Obie tekstury są dostępne w Poly Haven na licencji CC0.

- Rough Wood — https://polyhaven.com/a/rough_wood
- Weathered Planks — https://polyhaven.com/a/weathered_planks

Wybierz 2K oraz ZIP. Wystarczą Diffuse, Normal (GL) i Rough. AO opcjonalnie, jeśli dostępne. Nie zaznaczaj Blend ani glTF w paczce tekstur. Zachowaj oryginalne nazwy. Archiwa można włożyć do assets/krucze/wood/ do późniejszego przygotowania.
