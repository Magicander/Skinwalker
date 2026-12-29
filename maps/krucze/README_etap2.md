# Jezioro Krucze · Etap 2

Otwórz `res://maps/krucze/jezioro_krucze.tscn` i naciśnij **F6**. **F5** nadal uruchamia las. [Porównanie z planem i pomiary](raport/etap2/index.html) otwórz lokalnie w przeglądarce. Oryginał etapu 1 jest dostępny przez F6 w `stage1.tscn`.

Startujesz pieszo przy drzwiach pierwszej przyczepy `res://props/camper.glb`. WASD służy do ruchu, Shift do sprintu, Spacja do skoku, a Esc zwalnia i przechwytuje mysz. W wodzie można brodzić do głębokości 40 cm.

**L** włącza lot. WASD porusza względem kamery, Spacja wznosi, Ctrl obniża, Shift zwiększa prędkość z 18 do 60 m/s. Drugie **L** szuka pobliskiego suchego gruntu. Nad wodą możesz wylądować na brzegu. Podczas szukania kolejne **L** anuluje lądowanie.

## Ustawienia sceny

Na głównym węźle JezioroKrucze wybierz **Road Detail** w Inspektorze, zapisz scenę i uruchom ją ponownie. **Wysokie** wygasza detal od 25 do 55 m, a ślady kół do 122 m. **Zrównoważone** stosuje odpowiednio 16, 36 i 90 m. Oba tryby mają taki sam detal tuż przed kamerą i identyczną fizykę. W oddali zostaje mapa kontrolna Terrain3D. Drogi nie wymagają dodatkowych siatek, świateł ani kolizji.

## Ponowne przygotowanie danych

Zwykła gra wczytuje gotowe zasoby bez odczytu referencji. Godot 4.7.2, Terrain3D 1.1.0, Jolt. Z katalogu głównego projektu w PowerShellu, po zaimportowaniu zasobów i zamknięciu sceny, można jawnie odbudować etap 2.

```powershell
$godot = '..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --path . --headless --script res://maps/krucze/tools/bake.gd -- --stage2
```

Skrypt sprawdza dane etapu 1 w `krucze_ref`, korzysta z istniejących regionów `terrain/`, lokalnej biblioteki `ground.tres` oraz pliku `krucze_ref_02/trasy.json` w katalogu głównym lub wewnątrz `Krucze_Etap2/`. Używa osi `axis`. Nie importuje obrazu planu. Wysokości i maska jeziora są w metrach, oś X biegnie na wschód, Z na południe, początek świata odpowiada [500,500] w atlasie.

Opcja `--stage2` nadpisuje 36 wynikowych regionów w `terrain_stage2/` oraz generowane pliki w `roads/` (biblioteka, tekstury, maski, współrzędne, znaczniki i szablon shadera). Zachowaj kopię ewentualnych ręcznych zmian w tych wynikach. Edytuj `roads/detail.gdshaderinc` lub skrypty w `tools/`, aby zmiany przetrwały ponowną generację. Osobny tryb `--bake` odbudowuje i zastępuje dane **pierwszego** etapu. Po jego użyciu można ponownie wywołać `--stage2`. Do obejrzenia wersji poprzedniej wystarczy `stage1.tscn`.

## Dane do etapu 3

- `roads/sites.json` zawiera osiem rezerw, pięć wypoziomowanych prostokątów pod fundamenty i wolny fragment przed wejściem na ognisko. Wartości `center` to światowe [X,Y,Z] po obróbce terenu. Wymiary `size_m` to pełna szerokość i długość w osiach X,Z, a `radii_m` to półosie. Odpowiadają im znaczniki w `roads/reservations.tscn`.
- `roads/exclude.res` to ImageTexture L8 bez mipmap, 1001 × 1001, co metr. Biel wyklucza drzewa i krzewy, czerń pozostawia decyzję generatorowi. Maska obejmuje drogi z 2 m zapasu od krawędzi, ścieżki z 1,62 m zapasu, dojścia, plac, nieregularne polany z buforem około 2,5 m oraz fundamenty z przejściem. Przy większych pniach powiększ strefę o ich promień. Jezioro, spadki i warunki siedliskowe należy sprawdzać oddzielnie.
- Pobierz obraz maski raz, przed rozmieszczaniem roślin. Przykład dla pozycji w świecie Godota.

```gdscript
var excluded: Image = preload("res://maps/krucze/roads/exclude.res").get_image()

func reserved(p: Vector3) -> bool:
    var px := Vector2i(roundi(p.x) + 500, roundi(p.z) + 500)
    return not Rect2i(0, 0, 1001, 1001).has_point(px) or excluded.get_pixelv(px).r > 0.5
```

## Tekstury i narzędzia

Materiały CC0 z lokalnego katalogu `assets/krucze/roads/` pozostają w oryginalnych plikach. Generator korzysta z [Gravel 033 · ambientCG](https://ambientcg.com/view?id=Gravel033) w `Gravel033_2K-PNG/` oraz [Aerial Mud 1 · Poly Haven](https://polyhaven.com/a/aerial_mud_1) w `aerial_mud_1_2k.gltf~/textures/`. Wczytuje kolor sRGB i liniowe mapy normalnych OpenGL oraz szorstkości. W warstwie żwiru uwzględnia również AO. Wynik ma 2048 × 2048, BC7 i pełny zestaw mipmap. RGB/A zawierają odpowiednio albedo i neutralną wysokość oraz normalną z AO i szorstkość. T8 zawiera żwir, T9 jest próbkowana wyłącznie w mokrych koleinach wzdłuż drogi. Tekstury źródłowe są potrzebne przy przebudowie.

`tools/road_field.gd` liczy odległości od odcinków w ich lokalnych prostokątach. Dane są podzielone na sektory 16 × 16 m z próbkami co 25 cm i wspólnym marginesem po 2 piksele. `roads/index.res` przechowuje adresy stron w `corridors.res`. Pole drogi opisuje odległość poprzeczną, szerokość, wygaszanie na węzłach i wilgoć. Druga strona przechowuje kierunek i cykliczną fazę narastającej długości. Pole piesze zawiera odległość od krawędzi, skały, wilgoć i zużycie. Shader miesza pola w oryginalnym przebiegu Terrain3D, więc odwzorowanie jest związane z każdym LOD terenu.

## Testy

```powershell
& $godot --path . --headless --fixed-fps 60 --script res://maps/krucze/tests/check.gd
& $godot --path . --headless --fixed-fps 60 --script res://maps/krucze/tests/routes.gd
& $godot --path . --headless --fixed-fps 60 --script res://maps/krucze/tests/routes.gd -- --reverse
& $godot --path . --resolution 1920x1080 --disable-vsync --script res://maps/krucze/tests/benchmark.gd -- --native --original
& $godot --path . --resolution 1920x1080 --disable-vsync --script res://maps/krucze/tests/benchmark.gd -- --native --high
& $godot --path . --resolution 1920x1080 --disable-vsync --script res://maps/krucze/tests/benchmark.gd -- --native --balanced
```

`check.gd` zachowuje progi pierwszego etapu. `routes.gd` sprawdza nowe osie, maskę, rezerwy i przejścia rzeczywistym kontrolerem. Opcja `-- --survey-only` pomija marsz. Aby odświeżyć zdjęcia raportu, użyj polecenia poniżej. Tabela pomiarów w raporcie pozostaje zapisem historycznym.

```powershell
& $godot --path . --resolution 1920x1080 --disable-vsync --script res://maps/krucze/tests/views.gd -- --capture
```
