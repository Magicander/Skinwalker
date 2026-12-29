# Jezioro Krucze · Las etapu 3

Otwórz **res://maps/krucze/jezioro_krucze.tscn** i naciśnij **F6**. Las powstaje z zapisanych danych przy uruchomieniu sceny. Edytor 3D bez uruchomienia gry pokazuje sam teren. F5 prowadzi do starego `maps/forest.tscn`. Wybierz **Forest → Quality → Wysokie** lub **Zrównoważone** w Inspektorze, zapisz i uruchom scenę. Wybór jest niezależny od **Road Detail** na węźle JezioroKrucze. Oba profile używają tego samego podłoża, układu pni i fizyki.

[Raport i porównywarka](../raport/etap3/index.html) • [Plan P5](../raport/etap3/P5.md) • [Źródła i autorzy](ATTRIBUTION.md)

## Co jest potrzebne w grze

- Instancja `forest.tscn` używa `field.res`. Zasób ma jawne referencje do siatek i materiałów, macierze MultiMesh, granice grup, promienie oraz opisy prostych brył. Klucz właściciela to sektor XZ korzenia oraz wariant. Identyfikator w obrębie wariantu zapisany jest w czwartym kanale rekordu koloru. Dla zbiorczych koron osobny rekord opisuje komórkę atlasu i wymiary obu projekcji.
- Grupy drzew mają bok 32 m, poszycia 20 m, odległego marginesu 128 m. Osiemnaście wariantów drzew ma siatki bliskie i średnie. Dalej rysowany jest wspólny dla sektora MultiMesh z dwoma nieruchomymi profilami i wypukłą koroną wykorzystującą rzut od góry. Liczba trójkątów na daleki egzemplarz wynosi 84. Położenie kamery wpływa na widoczność i kształt czapy. Oryginalne modele nie są dziećmi instancji.
- Wysokie utrzymują poziom bliski do 43 m od środka sektora, średni do 96 m, Zrównoważone odpowiednio 38 i 76 m. Histereza przy oddalaniu to 4 i 6 m. Oceniana jest odległość z mniejszą wagą pionu. Poszycie ma indywidualne zasięgi od 18 do 144 m. Profil lżejszy skraca część zakresów, zmniejsza gęstość drobnych grup do 66% z zaokrągleniem w górę i ogranicza cienie. Dalsze kępy przydrożne korzystają z połowy źdźbeł.
- Kolejka odświeża grupy co około 3 m z wyprzedzeniem w kierunku ruchu. Po pierwszym ustawieniu budżet obsługi wynosi 840 µs na klatkę, sprawdzany po całej komórce. Nieużywane węzły MultiMesh są ponownie wykorzystywane. Statyczne sektory Jolt na warstwie 2 z maską 4 są obecne przez cały czas. Znakowanie terenu gracza i jego algorytm lądowania pozostają z etapu 2.
- `ground/assets.tres` zachowuje T0–T9 i dodaje T10–T14 w 2K BC7. Teren używa tych samych map wysokości, niestandardowego shadera i atlasu drogowego. `forest/terrain/` zawiera komplet 36 regionów. W eksporcie uwzględnij katalog regionów Terrain3D oraz zasoby zależne sceny. Projekt nie ma gotowego presetu eksportowego. Katalogi źródłowe krucze_ref, narzędzia i raport nie są wymagane w grze.

## Odtwarzanie

Do odtworzenia samej sceny etapu 2 wystarczy **F6 na `res://maps/krucze/stage2.tscn`**. Zapisanie jej kopii pod nazwą roboczą odłączy również zasoby podłoża etapu 3. Zostaw `terrain_stage2`, `roads`, stare `terrain` i obie sceny historyczne.

Do przebudowy lasu potrzebny jest aktualny projekt z zaimportowanymi źródłami, pakiety odniesienia, Godot 4.7.2 z Terrain3D 1.1.0, Blender 5.3 z NumPy i renderer sprzętowy do wypalenia atlasu. Polecenia PowerShell uruchamiaj z katalogu projektu. Zmień ścieżki, jeśli narzędzia są zainstalowane gdzie indziej.

```powershell
$godot = (Resolve-Path '..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe').Path
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
$python = 'C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe'
& $python -X utf8 maps/krucze/tools/forest_build.py --stage3 --godot $godot --blender $blender
```

Skrypt robi kopię aktualnych wyników i raportu w `maps/krucze/.checks/saved-*`, po czym zapisuje wyłącznie pochodne zasoby etapu 3. Nie zmieniaj w tym czasie danych terenu w edytorze. Przywracając kopię, zachowaj układ katalogów forest oraz raport/etap3. Po zmianie geometrii lub wejściowych masek odśwież także kadry i benchmark. Przebudowa nie uruchamia poprzednich generatorów.

Tryb weryfikacji sprawdza istniejący zasób, powtarza kontrolę rozmieszczenia przy obecności plików roboczych z wypieku i ponawia wszystkie próby headless. Na czystym stanowisku bez plików roboczych porównuje z zapisanymi sumami SHA-256 i uruchamia próby sceny.

```powershell
& $python -X utf8 maps/krucze/tools/forest_build.py --stage3 --verify-only --godot $godot
$video = @('--path','.','--resolution','1920x1080','--disable-vsync')
& $godot @video --script res://maps/krucze/tests/benchmark.gd -- --native
& $godot @video --fixed-fps 60 --script res://maps/krucze/tests/forest_stream.gd
New-Item -ItemType Directory -Force 'maps/krucze/.checks' | Out-Null
foreach ($pair in @('stage2bench,base','highbench,high','balancedbench,balanced')) {
    $parts = $pair.Split(',')
    $log = Join-Path $PWD ('maps/krucze/.checks/' + $parts[0] + '.log')
    $flag = '--' + $parts[1]
    & $godot @video --log-file $log --script res://maps/krucze/tests/forest_bench.gd -- $flag --samples
    & $godot @video --script res://maps/krucze/tests/forest_views.gd -- $flag --capture
}
& $python -X utf8 maps/krucze/tools/forest_metrics.py --stage3
```

`forest_metrics.py` aktualizuje CSV, JSON i archiwum klatek. Raport HTML opisuje dostarczony wynik. `forest_views.gd -- --capture --motion` dodatkowo zapisuje 12 ujęć podczas marszu. Aby odtworzyć sam spis modeli, uruchom `tools/forest_inventory.gd` z argumentem użytkownika `--stage3`. Pomija uszkodzone podglądy i bardzo ciężką sosnę.

## Podglądy tekstur

Pięć nieużywanych scen podglądu glTF oczekiwało JPG zamiast normalnych PNG. W dwóch brakowało również zadeklarowanego ARM. Modele podglądu, powiązane BIN, pliki Blender i pliki importu zachowano w [preview_sources](../../../assets/krucze/forest/preview_sources/), z lokalnym `.gdignore`. Wszystkie 25 obrazów pozostało w katalogach tekstur. [moves.csv](../../../assets/krucze/forest/preview_sources/moves.csv) zawiera względne ścieżki od `assets/krucze/forest/` i SHA-256. W celu ręcznego odtworzenia zamknij edytor, porównaj sumy i skopiuj każdy plik z kolumny Stored na wolną ścieżkę Original. Uprzednio popraw odwołania w glTF, jeśli chcesz go znowu importować.

