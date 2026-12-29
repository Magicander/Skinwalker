# Rozdział zasobów • wymagane zastosowania

KATALOG.json jest indeksem ścieżek do zawartości lokalnego projektu. Nie przenoś ponownie bibliotek. Użyj wszystkich nowych zestawów, zachowując istniejące warianty etapu 3. Każdy materiał ma być widoczny w sensownym miejscu. Zapisz tabelę źródło → wynik → strefa → liczba instancji lub warstwa → przykładowe współrzędne. Wykryj przypadki zerowego użycia. Jeśli model nie działa, napraw kopię pochodną. Jeśli mimo prób jest nieprzydatny, uczciwie opisz wyjątek. Nie wstawiaj wszystkiego przy kamperze dla zaliczenia testu.

### Przygotowanie

W KATALOG.json są ścieżki res://, pliki wewnątrz ZIP, siatki, tekstury, liczby trójkątów wszystkich unikalnych siatek źródła łącznie z LOD, zgłoszone braki, active_instances, lod_meshes i sites. Puste pole missing nie gwarantuje prawidłowej alfy. Sprawdź obrazy, kanały, pivoty, skalę, materiały i jednostki po imporcie. Starsze paczki podglądowe, kopie źródłowe, warianty high i lite oraz kamper nie są dodatkowymi egzemplarzami do rozstawiania. Nie ładuj ciężkiej pine_tree_01_2k ani ciężkich przyczep.

Siedem ZIP-ów tekstur z details zawiera także .blend, .bin i podglądy .gltf. Wyodrębnij tylko właściwe obrazy do dedykowanego katalogu roboczego z unikalną nazwą zestawu. W paczkach modeli Bark Debris i Weed Plant koniecznie zachowaj GLTF, BIN i względne ścieżki obrazów. Sprawdź ścieżki archiwum przed wypakowaniem. Bez modyfikacji oryginałów i bez powielania już rozpakowanych danych. Zachowaj prawa autorskie, istniejące ATTRIBUTION.md i nazwy autorów. Dla nowych materiałów dopisz potwierdzone źródła, licencje i zmiany. Nie zgaduj licencji z nazwy. Zgłoś brakujące dane przed dystrybucją.

### assets/krucze/bushes/ • wszystkie 3

1. bush_models_pack_gameready_lods.glb. Główna warstwa wysokich i średnich krzewów. 92 siatki w pliku to także LOD i billboardy. Zidentyfikuj hierarchię 15 wariantów, dopasuj poziomy i skale. Wprowadzaj je partiami między brush, heath, pinebush i shrub, dobierając gatunki do siedliska. Nie nakładaj odległych kart na geometrię bliską.
2. real_bush.glb. Lekki krzew na drugim planie i wypełnienia cienistych kęp. Obejrzyj po obrocie kamery, nie odsłaniaj płaskich kart pod nogami gracza.
3. shrub_01_2k.gltf/shrub_01_2k.gltf. 156 012 trójkątów źródłowych. Przygotuj kilka uproszczeń, zachowaj sylwetkę i wycięcia liści. Akcenty miejsc jasnych, urozmaicenie dużych kęp, nie powielaj pełnego źródła.

### assets/krucze/details/ • wszystkie 14 modeli

1. realistic_fern_plant_bush.glb — szerokie paprocie w środkowej warstwie. 924 trójkąty. Sprawdź jedną teksturę pod kątem alfa i czy gałęzie stanowią jedną kępę.
2. realistic_hd_common_polypody_fern_2055.glb — mniejsza paproć przy głazach i korzeniach w cieniu, obrócona zgodnie ze szczeliną. Razem z fern i bracken tworzy trzy plany.
3. weed_plant_02_2k.gltf.zip — miejscowe chwasty w przerwach trawy, przy wilgotnych granicach polany i przy deskach po stronie lądu.
4. realistic_tree.glb — wymiany 1:1 na obrzeżu brzeziny i jeziora. Zachowaj liczbę pni oraz odległe LOD. Sprawdź kształt liści i korę na wysokości oczu.
5. realistic_cracked_tree_game-ready_prop.glb — nietypowy pęknięty pień w okolicy leśniczówki i wiatrołomu. Zastąp istniejący pień lub snag, zamiast dodawać żywe drzewo. Nie powtarzaj rozpoznawalnego pęknięcia w jednym kadrze.
6. free_rock_assets_pack.glb — rozdziel faktyczne egzemplarze z 17 siatek. Grupuj podobne kamienie pod zboczami, przy rozgałęzieniach i erodujących poboczach. Dopasuj odcień do granite, slate i erratic.
7. mossy_rocks_low_poly.glb — zacienione obrzeża torfowiska, podnóża północnych stoków. Przełam powtarzalność obecnym mchem 3D. Nie rozciągaj map UV.
8. small_ground_stone_pebble.glb — drobne, wtopione częściowo kamyki, plamy wielkości dłoni i większe rozsypiska. Mieszaj ze starym pebble, unikaj równego odstępu i kamyków stojących na czubku.
9. sticks.glb — 9 siatek. Zbuduj niezależne patyki lub niewielkie zestawy. Osadzaj końce na ziemi. Użyj częściej pod złamanymi koronami z twigs, oszczędnie na miękkim mchu.
10. bark_debris_01_2k.gltf.zip — odłamki kory przy pniach i złamaniach. Przygaś wysuszone, jasne odcienie. Dopasuj do lokalnego drewna.
11. small_log__photogrammetry_3d_game-ready_asset.glb — niewielkie kłody obok starych log, fallen i stump. Sprawdź oba końce oraz środek na zboczu. Dodaj niewielkie skupienie kory po stronie złamania.
12. pine_cone_low_poly.glb — szyszki głównie pod sosnami, częściowo przysypane igliwiem. Plik ma 0 obrazów. Sprawdź kolor materiału i wierzchołków. Nadaj naturalną matową łuskę w ciepłych brązach. 1320 trójkątów to dużo na detal kilku centymetrów, uprość przy większej liczbie.
13. realistic_mushroom_pack_hd_free.glb — rozdziel 8 wariantów. Drobne rodziny przy mchu, rozkładającym się drewnie i krawędzi wilgotnej ściółki. Pojedyncze odmiany lokalnie, różne rozmiary, kapelusze widoczne w trawie. Bez równomiernego dywanu i bez mechaniki zbierania.
14. reed_plants_pack.glb — rozpoznaj całe grupy roślin i maski przezroczystości. Przeplataj ze starymi reeds na płytkich zatokach, przy P5 i poza wejściem P2. Zachowaj odsłonięte fragmenty wody i kamieniste plaże.

### Wszystkie 7 nowych materiałów 2K oraz 2 wcześniejsze drewniane

- mud_forest_2k: wilgotny cień, okolice P5 oraz ubita ziemia w zagłębieniach. Przejście w forest_ground_06.
- brown_mud_02_2k: nieregularne plamy z grudkami przy wiatrołomie i skrajach traktu. Nie przykrywaj śladów kół T9. Kilka płytkich plam wilgoci na prawie poziomym gruncie poza drogą, bez dodatkowych kamer odbić. Zaniechaj efektu, jeśli unosi się na zboczu.
- floor_pebbles_01_2k: podłoże pod rzeczywistymi kamykami, rozproszona warstwa przy przejściu do River Small Rocks.
- forest_leaves_02_2k: mech, rozdrobnione liście i gałązki pod lasem mieszanym, łącz z moss oraz ciemniejszą ziemią. Nazwa koloru może zawierać diffuse zamiast diff.
- leaves_forest_ground_2k: liściasta ściółka pod brzozami, przy kilku korzeniach i w leśnych nieckach. Pozostaw odsłonięte igliwie pod świerkami.
- tree_bark_03_2k: dodatkowy detal bliskich pni i martwych złamań. Orientacja pionowa, płynny zanik. Zachowaj białą korę brzóz oraz charakterystyczne skany.
- moss_wood_2k: wilgotne naloty na obrzeżach starych desek P5 oraz u podstawy wybranych słupów P2. Wykorzystaj jako warstwę lokalną.
- rough_wood_2k i weathered_planks_2k z assets/krucze/wood/ na obu konstrukcjach według POMOSTY.md.

Zachowaj dotychczasowe warstwy T0–T14 i shader dróg. Nie zakładaj wolnych slotów, sprawdź format indeksów i limity. Użyj lokalnej biblioteki, kompozytów offline, ograniczonych masek albo małych plam w sektorach. Nie dodawaj siedmiu próbek PBR do każdego piksela całego świata. Ogranicz kafelkowanie przez zmiany w skali kilku metrów oraz zgodne z siedliskiem plamy. Detal normalnych, wysokość i szorstkość zachowują zgodność UV. Albedo sRGB, normalne OpenGL, pozostałe dane liniowe, mipmapy z poprawnym pokryciem alfa, anizotropia na ukośnych powierzchniach. Unikaj czarnych okręgów AO, wyostrzania całego ekranu i błyszczącej jak lakier ziemi.
