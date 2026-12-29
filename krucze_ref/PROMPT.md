# Skinwalker — etap 1. Jezioro Krucze

Wybieramy wyłącznie OPCJĘ 01 „Jezioro Krucze” z atlasu. Zaimplementuj ją w otwartym projekcie Godota. Wykonaj zmiany, uruchom dostępne testy i popraw wykryte problemy. Nie kończ na planie. Rozpocznij od sprawdzenia stanu roboczego i istniejących plików. Zachowaj niezwiązane zmiany użytkownika.

## Zakres i izolacja

Projekt deklaruje Godot 4.7, Forward+, Jolt i Terrain3D 1.1.0. Sprawdź lokalne wersje i API. Przeczytaj project.godot, maps/build_forest.gd, maps/forest.tscn, player/forest_walker.gd i jego scenę. Wykorzystaj istniejące zasoby. Nie uruchamiaj generatora starego lasu na nowej mapie.

Utwórz res://maps/krucze/jezioro_krucze.tscn, własne skrypty i osobny katalog danych Terrain3D pod res://maps/krucze/. Zachowaj forest.tscn, forest_data, dotychczasowe sterowanie starej sceny, dodatki i ustawienie sceny głównej. Nowa mapa ma działać po F6, F5 nadal uruchamia dotychczasowy las. Nie modyfikuj źródłowych modeli.

## Dane do odtworzenia

W krucze_ref/ są dane projektowe. Użyj ich w narzędziu przygotowującym teren, bez zależności od tej paczki podczas gry. W razie potrzeby odczytaj pliki bezpośrednio z dysku. Plik .gdignore służy wyłącznie do wyłączenia importowania referencji przez Godota.

- mapa.png to widok kontrolny z góry. Nigdy nie używaj kolorów obrazka jako wysokości lub tekstury gruntu.
- height.f32 zawiera 1001 × 1001 liczb float32 little-endian bez nagłówka, w metrach, co 1 m. Indeks = z * 1001 + x. Zachowaj wysokości w metrach bez normalizacji.
- lake.u8 jest zgodną przestrzennie maską jeziora, 1 bajt na próbkę, 1 = woda, 0 = ląd. Powierzchnia jeziora leży na Y = 6 m. Źródłowy atlas przedstawia taflę, dno trzeba wyrzeźbić.
- atlas_01.json zawiera locations [x,z,nazwa,opis], drogi, ścieżki, pętle, bog [x,z,promieńX,promieńZ], pomocnicze siatki 201 × 201 co 5 m. Pełne dane binarne mają pierwszeństwo. Opisy fabularne nie są zadaniami do wdrożenia.
- Początek w lewym górnym rogu, północ = -Z, wschód = +X, Y w górę. Przeliczaj świat na X=x-500, Z=z-500. Bez obracania i odbicia. Obszar gry 1000 × 1000 m. Ewentualny techniczny margines regionów Terrain3D wypełnij ciągłą rzeźbą terenu poza obszarem gry. Nie rozciągaj danych do rozmiaru regionów.

## Geografia i wygląd

1. Zachowaj asymetryczny zarys jeziora na wschodzie, wysoki Kruczy Grzbiet na północnym zachodzie, siodła, południowe torfowisko oraz niższe wzgórza na południowym wschodzie. Punkt wieży wypada przy (-290, -286) na ok. 138 m. Zróżnicuj charakter zboczy, utrzymaj czytelną sylwetkę z daleka. Przygotuj naturalne zakończenie terenu poza granicą gracza.
2. Usuń lokalne artefakty siatki, nienaturalne uskoki oraz drobne nierówności przeszkadzające w chodzeniu. Nie wygładzaj całych gór. Sprawdź spadki na przyszłych trasach z JSON względem możliwości gracza. Przygotuj ciągłe przejścia i delikatne półki, lokalnie skoryguj strome odcinki lub zaproponuj zakosy. Nie wycinaj prostych rowów. Nie buduj jeszcze dróg ani ścieżek.
3. Z maski wody utwórz płytki pas przybrzeżny i dno schodzące do kilku metrów poniżej tafli. Zachowaj zatoki. Zbuduj tanią powierzchnię wody z subtelnymi falami normalnych, przyciemnieniem i łagodnym przejściem przy brzegu. Ogranicz ją do jeziora, bez zalewania obniżeń poza maską, bez dodatkowej kamery odbić. Zadbaj o widoczność z wysokości i z brzegu. Bez pływania na tym etapie, zabezpiecz gracza pieszego przed wejściem w głębię. Na mokradłach użyj wilgotnego gruntu i płytkich zagłębień. Bez rzeki i wodospadu.
4. Użyj istniejącego ForestTerrainTextures.tres w osobnej konfiguracji. Sprawdź rzeczywiste indeksy warstw. Skały na stromych zboczach, ziemia i trawa na łagodnych, błoto przy mokradłach i wilgotnym brzegu. Zróżnicuj przejścia zależnie od wysokości, nachylenia i wilgotności. Ogranicz powtarzanie tekstur z lotu. Zapewnij neutralne światło testowe, delikatną mgłę i widoczność całej panoramy w locie.
5. Pozostaw miejsce na lokalizacje z atlasu. Nie dodawaj jeszcze budynków, gęstego lasu, przeciwników, zadań, docelowej pogody ani infrastruktury. Wyjątkiem jest kamper. Znaczniki punktów mogą istnieć w edytorze.

## Najstarszy kamper i gracz

Tylko w nowej scenie użyj PIERWSZEGO modelu res://props/camper.glb (~20,8 MB). Pomiń props/camper/camper.tscn oraz obie wersje Kamper_1_wersja*.glb. Nie ładuj cięższego modelu pośrednio. Starego kampera używamy jako znacznika skali. Bez przenoszenia skryptów drzwi, które zakładają inną hierarchię.

Polana z atlasu (365,634) to w świecie X=-135, Z=134, Y terenu ok. 22,25 m. Przygotuj płaskie miejsce pod kołami z łagodnym przejściem w stok. Zmierz wymiary, dopasuj proporcjonalnie skalę i ustal faktyczny punkt podparcia kół. Dodaj proste kolizje. Gracz ma pojawić się na suchym podłożu kilka metrów od kampera, z widokiem na wejście. Sprawdź położenie po załadowaniu kolizji.

## Tryb lotu pod L

Przygotuj kontroler tylko dla nowej sceny. Zachowaj odczucia chodzenia, sprint, skok, obrót myszą i Esc. W forest_walker.gd są granice ±60 m, _keep_on_map(), _snap_to_ground() i zapasowa pozycja startowa. Na nowej mapie dostosuj je do pełnego terenu i nowego spawnu. Nie modyfikuj wspólnego kontrolera w sposób zmieniający starą mapę.

- L przełącza chodzenie i swobodny lot jednym naciśnięciem. Ignoruj powtórzenia systemowe. Domyślnie gracz chodzi.
- W locie WASD porusza względem kierunku patrzenia, mysz rozgląda się niemal pionowo w dół i w górę, Spacja wznosi, Ctrl obniża, Shift przyspiesza. Prędkość 18 m/s, szybki lot 60 m/s. Normalizuj kierunek, użyj delta.
- Wyłącz w locie grawitację, skok, przyciąganie do ziemi i blokowanie przez obiekty. Ogranicz poziomo do mapy, pionowo od 1 m nad gruntem lub wodą do 600 m nad poziomem jeziora. Nie dopuszczaj do przenikania pod teren. Dostosuj widoczność kamery do panoramy.
- Po drugim L znajdź najbliższy bezpieczny suchy grunt pod graczem lub obok. Sprawdź nachylenie, podparcie i wolne miejsce dla kapsuły. Jeśli kolizje jeszcze się ładują, poczekaj w locie. W ostateczności wróć na ostatnią bezpieczną pozycję lub polanę. Wyzeruj prędkość i przywróć fizykę bez upadku z wysokości.
- Mały HUD podczas lotu z trybem, współrzędnymi, wysokością nad terenem, FPS i przypomnieniem klawiszy. Po lądowaniu ukryj HUD.

## Wydajność

Wygeneruj teren jednorazowo narzędziem edytorowym lub skryptem przygotowującym dane. Zapisz regiony i materiały. Zapewnij powtarzalność i świadome ponowne generowanie tylko w katalogu nowej mapy. Kolejne uruchomienia mają wczytywać gotowe zasoby bez przebudowy mapy i bez zapisywania do res:// podczas gry.

Wykorzystaj natywny LOD Terrain3D i właściwy dla dostępnej wersji tryb kolizji wokół gracza. Nie kopiuj bez pomiarów FULL_GAME z małej sceny. Sprawdź kolizje po szybkim locie i na granicach regionów. Unikaj osobnych węzłów na próbkę, pełnych skanów mapy w klatce, ciągłych alokacji, zbędnych świateł oraz cieni na kilometrowym dystansie. Nie zmieniaj globalnych ustawień renderingu. Cel testowy 60 FPS w 1080p na dostępnym sprzęcie, bez gwarantowania wyniku.

## Odbiór

Sprawdź poprawność danych, uruchom scenę dwukrotnie i zweryfikuj, że drugi start nie regeneruje terenu. Porównaj rzut z góry z mapa.png, współrzędne polany, wieży, pomostu i obrys jeziora. Przetestuj chodzenie poza ±60 m, L w obie strony, szybki przelot po przekątnej, lądowanie nad wodą i stromym stokiem, granice świata i powrót do starej sceny. Sprawdź błędy konsoli i brak zmian w plikach starej mapy.

Podaj listę zmian, ścieżkę sceny, instrukcję F6 oraz sposób ponownego przygotowania danych. Raportuj tylko zmierzone czasy ładowania, FPS i spadki płynności wraz z rozdzielczością i warunkami pomiaru. Jeśli brakuje środowiska do testów wizualnych, zaznacz to i wykonaj możliwe testy automatyczne.
