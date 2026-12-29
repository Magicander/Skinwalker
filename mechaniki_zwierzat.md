# Mechaniki zwierząt

Wspólna baza jest w `maps/world/animal.gd`. Każde kolejne zwierzę dziedziczy z niej i dopisuje tylko swoje spokojne zachowania.

Owca (`maps/world/sheep.gd`) jest pierwszym przykładem.

## Dom

Każde zwierzę ma punkt `home` i promień `home_radius`.

- W spokoju trzyma się swojego pola.
- Może wyjść poza pole, na przykład podczas ucieczki.
- Gdy strach minie i zwierzę jest poza polem, wraca do domu, a dopiero potem wraca do jedzenia i odpoczynku.

## Strach

Zwierzę płoszy się tylko wtedy, gdy gracz **biegnie** (Shift) w jego stronę albo przebiega tuż obok.

Nie płoszy się, gdy gracz:

- idzie zwykłym krokiem,
- kuca (Ctrl),
- stoi,
- biegnie, ale oddala się od zwierzęcia i jest dalej niż kilka metrów.

Zasięg strachu to około 16 m. Tuż przy zwierzęciu wystarczy sam bieg, nawet jeśli gracz nie celuje idealnie w nie.

## Ucieczka i uspokojenie

- Przestraszone zwierzę ucieka od gracza.
- Ucieczka może wyprowadzić je poza pole.
- Gdy gracz przestanie biec, zwierzę uspokaja się po **5 sekundach**.
- Jeśli w tych 5 sekundach gracz znowu zacznie biec w jego stronę, licznik startuje od nowa.
- Po uspokojeniu, jeśli jest poza polem, wraca do domu.

## Spokojne życie owcy

Owca nie korzysta z biegu, dopóki nic jej nie goni. Nie kładzie się w kółko w jednym miejscu. Ma dwa liczniki, niewidoczne dla gracza:

- **Jedzenie 0–100**, w czasie skubania rośnie o **1 na sekundę**.
- **Odpoczynek 0–100**, w czasie leżenia rośnie o **2 na sekundę**.

Jedzenia nie da się napełnić w jednym miejscu. Co **25** punktów owca rusza na inny skrawek polany i skubie dalej: 25, 50, 75, 100. Nie stoi i nie kręci się w miejscu. Zaczyna iść w lewo albo w prawo; jeśli musi zawrócić, robi łuk. Gdy jedzenie dojdzie do 100, kładzie się. Leżąc napełnia odpoczynek, a jedzenie spada. Gdy odpoczynek dojdzie do 100, wstaje i od razu idzie, bez stania w miejscu.

Kolejność dnia:

1. Idzie do kępy kwiatów i skubie.
2. Zmienia miejsce co ćwiartkę jedzenia, łukiem, nie obrotem w miejscu.
3. Po pełnym brzuchu kładzie się na ziemi.
4. Po pełnym odpoczynku wstaje i od razu spaceruje, potem znowu je.

Chód i bieg mają normalne tempo, nie slow-motion. Model jest obrócony o 180°, bo klip chodu był nagrany tyłem. Punkt obrotu siedzi w środku tułowia. Owca nigdy nie robi 180° w miejscu.

Kopyta stoją na ziemi. Przy leżeniu brzuch siada w trawę, nie unosi się nad ziemią.

Owca omija drzewa, krzaki, kamienie, pniaki i kampera. Nie przechodzi przez nie i nie zacina się w nich. Gdy droga jest zajęta, skręca w bok i idzie dalej.

## Jak dodać inne zwierzę

1. Nowy skrypt dziedziczy z `maps/world/animal.gd`.
2. W `setup` woła `bind_world(teren, środek_pola, promień)`.
3. W `_process` najpierw woła `tick_fear(delta)`.
4. Gdy `scared` jest prawdziwe, ucieka przez `flee_step`.
5. Gdy jest poza domem, wraca przez `walk_toward`.
6. W spokoju odgrywa własne zachowania gatunku.

Nie trzeba pisać od nowa strachu, kucania, powrotu do pola ani 5 sekund uspokojenia.
