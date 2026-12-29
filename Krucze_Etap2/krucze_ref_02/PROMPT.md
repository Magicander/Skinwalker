# Skinwalker • Jezioro Krucze • Etap 2

Zaimplementuj drogi gruntowe, piesze ścieżki, polany i rezerwy pod przyszłą zabudowę w istniejącej scenie res://maps/krucze/jezioro_krucze.tscn. Wykonaj pracę w projekcie, przetestuj i popraw błędy. Zależy mi na szczegółowym, ostrym obrazie w FPP i płynnym ruchu, także podczas szybkiego lotu. Docelowo ma tu rosnąć gęsty las, więc zostaw zapas wydajności.

## Najpierw zabezpiecz stan etapu 1

Sprawdź git status i niezapisane zmiany. Przeczytaj maps/krucze/tools/bake.gd, player.gd, jezioro_krucze.tscn, tests/check.gd i tests/benchmark.gd. Projekt używa Terrain3D 1.1.0, sprawdź stan lokalny. Zapisz pomiary bazowe zanim zmienisz teren. Wygeneruj wynik w osobnym katalogu np. maps/krucze/terrain_stage2/ i podłącz po walidacji. Zachowaj pierwotne regiony i możliwość odtworzenia etapu 1. Nie nadpisuj ręcznych poprawek. Użyj działającego mechanizmu bake i wspólnych funkcji. Dodaj osobny jawny tryb --stage2. Udokumentuj polecenie przebudowy. F6 uruchamia Krucze, F5 i stary las pozostają bez zmian.

## Materiały referencyjne

Wczytaj z dysku krucze_ref_02/trasy.json. To nadrzędny projekt osi, polan i szerokości. Folder ma .gdignore, użyj FileAccess lub równoważnego odczytu podczas przygotowywania danych. plan.png to tylko pogląd. Zieleń na rysunku pokazuje docelowy las w przyszłości. Zachowaj krucze_ref/ jako źródło wysokości i maski jeziora z pierwszego etapu. Nie importuj obrazka jako tekstury świata.

- Współrzędne w metrach [x,z] liczone od NW. Godot X=x−500, Z=z−500. Pobierz Y z bieżącego terenu po ukształtowaniu. Uwzględnij margines regionów 256 m. Ta sama próbka na granicy dwóch regionów musi dawać ten sam wynik.
- routes zawiera 10 połączonych tras. axis to gotowe osie z zaokrąglonymi zakrętami, krok do ok. 1 m. anchors to punkty kontrolne przed wygładzeniem. Użyj axis, bez ponownego łączenia anchors prostymi. width_m to pełna szerokość części użytkowej. length_m jest orientacyjne. Zachowaj wspólne węzły. Dodaj tylko łagodne nieregularności w granicach korytarza.
- sites zawiera osiem rezerw. center i radii_m to środek i półosie. suggested_pad to proponowany prostokąt pod przyszły obiekt o rozmiarze size_m. Zakres dostosuj do rzeczywistych spadków, nie przecinaj tras i nie wchodź na wodę. Zapisz końcowe rozmiary i współrzędne do wykorzystania w kolejnych etapach.

## Kierunek wizualny

R01 to uczęszczana droga do tartaku, ubita ziemia, miejscami szary żwir. Dwa ślady kół o rozstawie środków ok. 1,55 m, częściowy pas trawy pośrodku, błoto w obniżeniach, rozjeżdżone zakręty. R02 jest węższa, ciemniejsza, z większym udziałem ziemi i leśnej ściółki. Zmieniaj szerokości w granicach ok. 8–12%, wygaszaj koleiny i łącz materiały na skrzyżowaniach. Utrzymaj przejazd obok kampera. Podłużny kierunek śladów musi podążać za zakrętami. Nie nakładaj poprzecznych śladów opon z tekstury.

R03 jest szerszym pieszym zejściem ku wodzie. R04 ma skaliste zakosy i odsłonięte fragmenty skały, R05 wilgotną ziemię przy jeziorze. R06 i R07 mają grząskie pobocza oraz suchy, przechodni środek w rejonie przyszłych kładek. R08 prowadzi po grani, R09 jest skrótem przez las, R10 krótkim dojściem na polanę. Zachowaj odrębny charakter. Szlaki powinny miejscami zanikać na skałach i znów być czytelne za zakrętem. Bez asfaltu, białych linii, równych krawężników, świecących znaczników i sztucznej symetrii.

Pracuj na aktualnych warstwach Terrain3D, w tym T0_ForestFloor, T1_Moss, T2_Grass, T3_DarkSoil, T4_Mud i skałach. Jeśli użytkownik dodał materiały według TEKSTURY.md, zintegruj je w lokalnej kopii biblioteki Kruczego. Zweryfikuj kanały i skalę. Bez nich wykonaj pełny etap z dostępnych zasobów. Nie uzależniaj wyniku od pobierania czegokolwiek.

## Ostry obraz i wydajność

1. Obliczaj odległość od osi i kierunek w ograniczonych prostokątach segmentów lub przez indeks przestrzenny. Wypiecz maski i przejścia offline. Nie licz wszystkich segmentów w każdym pikselu. Bez generowania świata przy uruchomieniu, odczytu JSON co klatkę i tysięcy dodatkowych węzłów.
2. Użyj mapy kontrolnej Terrain3D do dużych plam. Siatka o kroku 1 m nie odda kolein o szerokości 25–40 cm. Do bliskiego detalu zastosuj lekkie, podzielone na sektory pasy z ciągłym UV liczonym po długości drogi albo równoważną metodę. Dopasuj je do wysokości, unikaj migotania, przenikania i unoszenia przy zmianie LOD. Bez oddzielnych kolizji nawierzchni. Na skrzyżowaniach unikaj podwójnego nakładania. Łącz geometrię sektorami i współdziel materiały. Ogranicz przezroczystości i koszt cieni.
3. Z bliska zachowaj szczegóły ziemi, ziaren żwiru, drobnych kamieni i zagłębień za pomocą albedo, normalnych i roughness. Stosuj mipmapy i anizotropię dla podłoża pod kątem. Utrzymaj fizyczną skalę wzorów i rozbij widoczne powtórzenia. Bez globalnego rozmycia, nadmiernego wyostrzenia, obniżania rozdzielczości renderowania lub wyłączania mgły w celu poprawienia pomiarów.
4. Najdrobniejsze szczegóły tylko w pobliżu gracza. Zacznij od płynnego zaniku detalu między 25 a 55 m, czytelnej struktury drogi do ok. 120 m i uproszczonej warstwy podłoża dalej. Dostosuj na podstawie pomiarów i widoku z lotu. Tylko jeśli pomaga wyglądowi, użyj nielicznych drobnych kamieni przez MultiMesh w sektorach, bez indywidualnych kolizji. Nie przebudowuj ich podczas lotu.
5. Udostępnij dwa lokalne ustawienia detali, Wysokie i Zrównoważone, np. jako parametr sceny. Ten drugi może zmieniać zasięg i gęstość detali. Zachowaj ostrość przy stopach, ten sam przebieg i kolizje. Dobierz domyślne ustawienie na podstawie danych. Nie dodawaj menu.

## Teren i przygotowanie kolejnych etapów

- Koryguj spadki tylko lokalnie. Sprawdź nachylenie wzdłuż i w poprzek tras. Przy dużych spadkach preferuj łagodną korektę przebiegu zamiast głębokiego wykopu. Zostaw przejście dla gracza bez skakania. Zachowaj zgodność z referencją, brzegiem, testami etapu 1 i limitem floor_max_angle. Nie ruszaj jeziora ani wysokości pod kołami kampera.
- Polany mają nieregularne granice i łagodne przejścia. Poziomuj tylko potrzebny fragment pod fundament, zachowaj spadek wokół. Przy pomoście i kładkach przygotuj dojścia bez zasypywania brzegu lub osuszania bagna. Dodaj edytorowe Marker3D dla planowanych miejsc. Nie twórz jeszcze budynków, kładek, lasu ani mechanik fabularnych.
- Zachowaj Camper przy (-135, 22.24633, 134), model res://props/camper.glb, gracza, lot pod L i lądowanie. Nie prowadź drogi pod przyczepą. R10 ma kończyć się na polanie obok startu.
- Przygotuj dla etapu 3 trwałą maskę lub funkcję wykluczania drzew i krzewów z dróg, poboczy, placów, dojść, miejsc budowy i strefy kampera. Uwzględnij faktycznie skorygowane trasy. Opisz format, osie i marginesy.

## Odbiór

Sprawdź ciągłość wszystkich tras, suche przejścia, kontakt kół, punkt startu, skrzyżowania, granice regionów, zmianę LOD i widok pod małym kątem. Dodaj automatyczny test faktycznych osi z etapu 2, niezależnie od starych tras atlasu. Uruchom maps/krucze/tests/check.gd. Zachowaj wcześniejsze testy i ich progi. Porównaj rzut z góry z planem, wykonaj kontrolę z poziomu oczu na polanie, zakręcie i mokradłach. Uruchom drugi raz bez bake.

Użyj maps/krucze/tests/benchmark.gd z renderowaniem, przy identycznej rozdzielczości i ustawieniach przed i po. Zmierz w 1920 × 1080, jeśli dostępne. Po rozgrzewce porównaj medianę i p99 czasu klatki, FPS, draw calle oraz najgorsze skoki podczas szybkiego przelotu i chodzenia. Cel 60 FPS z zapasem na las, ok. 16,7 ms na klatkę lub mniej. Przy spadkach sprawdź przyczynę i zoptymalizuj najdroższe elementy. Nie podawaj FPS z trybu headless jako wyniku GPU. Gdy nie da się czegoś sprawdzić, powiedz dokładnie czego. Podaj zmiany, wyniki, ograniczenia i instrukcję F6. Nie kończ na samym planie.
