# Plan: multiplayer w Godocie

> **Status: DECYZJE PODJĘTE 2026-12-18: rekomendacje z §8; M1 w budowie (#546).**
> Źródło do portu: archiwum JS `src/net/` (777 linii: `net.js`, `lobby.js`, `avatars.js`, `sharedCellar.js`), liczby w `godot/data/net.json`.

## 1. Co było w wersji JS (i co bierzemy)
| W JS | Jak działało | W Godocie |
|---|---|---|
| Pokój z kodem | Gospodarz dostaje 4-literowy kod, do 2 znajomych dołącza (max 3). PeerJS (WebRTC przez darmowy serwer PeerJS). | **Zostaje** kod i limit 3. Zmienia się „rura” (punkt 3). |
| Gospodarz = środek | Każda wiadomość gościa idzie do gospodarza, ten rozsyła dalej. | **Zostaje.** To dokładnie model Godota (serwer = gracz 1). |
| Wspólna piwnica | Zapis **gospodarza** to wspólny świat. Gość dostaje kopię, jego własny zapis czeka nietknięty. Zmiany jako „operacje”: `add` (pieniądze, kg metalu), `max` (ulepszenia, etap windy, dzień), `set` (reszta). | **Zostaje**, ale prościej: gość nie liczy różnic co 0,25 s, tylko prosi gospodarza o zmianę (punkt 4). |
| Postacie znajomych | Figurka z pudełek w kurtce gracza, imię nad głową, 10× na sekundę pozycja, kucanie, leżenie, wychylenie. Ciało znajomego jest twarde: można na nie wejść („podsadzka”, `BOOST` w `net.json`). | **Zostaje** razem z podsadzką. Figurka wg `NPC_MODEL_PIPELINE.md`. |
| Wspólny budynek | Gospodarz rozdaje ziarno (seed) generowanego budynku, więc wszyscy mają ten sam budynek. Podniesiony łup znika u innych (`took`). | **Zostaje.** W Godocie łup ma już stałe id (`GameState.is_picked/mark_picked`, `save_state.gd:182`). |
| Strażnicy | Każdy liczył swoich sam (strażnik nie był wspólny). | **Zmiana:** strażnicy i pies liczeni tylko u gospodarza (punkt 5). Inaczej strażnik goni jednego gracza u niego, a stoi w miejscu u drugiego. |

## 2. Najważniejsza rada: zacząć wcześniej niż „na końcu”
`GODOT_GAMEPLAY_PLAN.md` stawia multiplayer na samym końcu (~300–500 tys. tokenów). To najdroższa kolejność: każdy system zbudowany „tylko dla jednego gracza” trzeba potem przerabiać.
Propozycja: **etap M1 (połączenie + widzimy się) zrobić teraz**, póki gra jest mała, a resztę dokładać razem z systemami. Od M1 obowiązuje jedna zasada dla każdego nowego PR-u:

> **Stan gry zmienia się tylko przez funkcje `GameState`** (`add_item`, `add_metal`, `mark_picked`…), nigdy przez grzebanie w `GameState.state[...]` z innych plików.

Wtedy podpięcie sieci to jedno miejsce (`GameState`), a nie 40 plików.

## 3. Rura: jak gracze się łączą
| Opcja | Plusy | Minusy |
|---|---|---|
| **A. ENet (wbudowany w Godota) + UPnP** | Zero dodatków, działa od ręki, najprostszy kod. UPnP (też wbudowany) sam otwiera port na routerze gospodarza. | Gdy router nie pozwala na UPnP: gospodarz musi otworzyć port ręcznie albo użyć VPN dla graczy (Radmin VPN / Tailscale / ZeroTier, darmowe). Zamiast kodu `ABCD` podaje się adres IP. |
| B. WebRTC jak w JS | Ten sam „kod pokoju”, przechodzi przez routery bez otwierania portów. | Na Windowsie wymaga dodatku `webrtc-native` (GDExtension) i serwera sygnałowego. Dodatek = decyzja osób (zasada 5 w `CLAUDE.md`). |
| C. Steam (GodotSteam) | Zaproszenia przez listę znajomych, zero portów. | Dodatek, gra musi być na Steamie (opłata, App ID). Za wcześnie. |

**Rekomendacja: A.** Na trzech znajomych wystarczy: gospodarz klika „Załóż pokój”, gra próbuje UPnP i pokazuje adres do skopiowania; jeśli UPnP się nie uda, ekran mówi wprost „zainstalujcie Radmin VPN i wpiszcie adres z Radmina”. Kod sieci piszemy tak, żeby rurę dało się później wymienić na B lub C bez ruszania gry (Godot ma na to wspólną klasę `MultiplayerPeer`).

## 4. Jak to działa w środku (model Godota)
- **Gospodarz = serwer + gracz** (id 1). Goście (id 2, 3) tylko pytają i pokazują.
- **Nowy autoload `Net`** (`godot/scripts/net.gd`): załóż/dołącz/wyjdź, lista graczy (imię, kolor z `PLAYER_COLOURS`), sygnały „ktoś dołączył/wyszedł”. Gra działa bez niego dokładnie jak dziś (`Net.online == false`).
- **Wspólna piwnica:** gość przy dołączeniu dostaje cały `GameState.state` gospodarza (jego zapis odkładamy na bok, wraca po wyjściu, jak w JS). Każda zmiana stanu u gościa = RPC do gospodarza „dodaj 2 kg miedzi”, gospodarz zmienia swój stan i rozsyła małą wiadomość „miedź = 14,5 kg”. Dodawanie zamiast nadpisywania, więc dwóch graczy przy dwóch piecach nic sobie nie kasuje. Zapis na dysk robi tylko gospodarz.
- **Gracze w świecie:** każdy steruje swoją postacią u siebie (brak opóźnienia w chodzeniu), 10× na sekundę wysyła pozycję i postawę; u innych figurka płynnie dojeżdża (`smoothing`, `forgetAfter` z `net.json`). Węzły Godota `MultiplayerSpawner` / `MultiplayerSynchronizer` robią to prawie same.
- **Miejsca:** każdy może być w innym miejscu (jeden na działce, dwóch na rajdzie). Figurkę widać tylko, gdy jesteście w tym samym miejscu.
- **Łup na rajdzie:** podniesienie = prośba do gospodarza; pierwszy wygrywa, drugi dostaje „ktoś był szybszy” i przedmiot znika. Upuszczone przedmioty (`bag_drop`) też przez gospodarza.
- **Torba:** każdy ma swoją torbę (to nie jest wspólny stan), wspólna robi się dopiero po zrzuceniu do schowka w domu (szafa pod wiatą na działkach).
- **Rajd jest wspólny (#550, `scripts/net_raid.gd`):** na rajd jedzie się razem. Kto wybierze miejsce na mapie w stróżówce na działkach, zaczyna głosowanie (kredą na tablicy obok) (gospodarz je prowadzi, jedno naraz): kartka „Kuba chce jechać na rajd… [T] Tak / [N] Nie”. Wszyscy tak = wszyscy jadą naraz i zegar rajdu rusza u wszystkich razem; ktoś nie, wyszedł z pokoju albo 30 s ciszy = nic się nie dzieje. Każdy kończy rajd sam (auto, czas, złapany) i od razu dostaje swój wynik jak dotąd, a potem czeka na ekranie „Czekasz na kolegów” (jego figurka znika z rajdu). Gdy skończą wszyscy (kto się rozłączył, liczy się jako skończony), wszyscy razem wracają na działki (to dom pokoju, #836); ostatni wraca od razu. Wspólny jest też dzień i godzina świata (gospodarz wygrywa, jak w JS; to dopiero M2).

## 5. Strażnicy, pies, hałas (później, z etapem C planu gameplayu)
- Mózg strażnika i psa liczy **tylko gospodarz**; goście dostają ich pozycję i stan (patrol / podejrzliwy / pościg).
- Hałas i widoczność gościa liczy gość u siebie (zna swoje światło i kroki) i wysyła liczby gospodarzowi; strażnik u gospodarza „słyszy” wszystkich graczy.
- Rzucone kamienie i kiełbasa (#323, #324): rzut to zdarzenie wysłane do gospodarza, miejsce upadku liczy gospodarz.
- Koszt: robić **razem** z portem strażnika, nie osobno. Strażnik pisany od razu z myślą „mózg tylko u serwera” jest prawie tak samo tani jak wersja dla jednego gracza.

## 6. Etapy (każdy = jedno zgłoszenie, jeden PR)
| # | Co gracz zobaczy | Pliki | Szac. tokenów |
|---|---|---|---|
| **M1** | Menu „Gra ze znajomymi”: załóż pokój / dołącz po adresie, wpisz imię. Znajomy w tym samym miejscu jako figurka w kurtce swojego koloru z imieniem; chodzi, kuca. Odznaka „Pokój: 2/3” u góry. | nowe `net.gd`, `net_lobby.gd`, `net_avatar.gd`; `project.godot` (autoload, wspólny plik), `menu.gd` (przycisk) | 120–180 tys. |
| M2 | Wspólna piwnica: pieniądze, metal, schowek, winda są wspólne; dwóch graczy pali kabel naraz i oba wyniki się dodają. Gość po wyjściu wraca do swojego zapisu. | `save_state.gd` (wspólny), `net_state.gd` | 100–150 tys. |
| M3 | Wspólny rajd: ten sam budynek, podniesiony łup znika u wszystkich, upuszczone rzeczy widać u wszystkich. Podsadzka na plecach znajomego. | `pickup_spawner.gd`, `pickup_item.gd`, `net_avatar.gd` | 80–120 tys. |
| M4 | Wspólni strażnicy i pies (razem z ich portem). | pliki strażnika | +30–50% do kosztu strażnika |
| M5 (opcja) | Rura bez otwierania portów (WebRTC lub Steam), jeśli A okaże się uciążliwe. | `net.gd` | 60–100 tys. + decyzja o dodatku |

Obszary: M1 i M3 to 🔦 raider, M2 to 🔥 cellar, M2 dotyka też 💰 trader (pieniądze ze skupu). Pliki wspólne (`project.godot`, `save_state.gd`, `menu.gd`) zmieniamy minimalnie i piszemy to w PR.

## 7. Jak to testować
- **Automatycznie (headless, w `godot/test/`):** test `net_test.gd` stawia w jednym procesie gospodarza i gościa na `127.0.0.1`, łączy, gość prosi „dodaj 2 kg miedzi”, sprawdzamy, że gospodarz i gość mają po 2 kg; dwie prośby o ten sam łup = tylko jedna przechodzi. Działa w CI bez sieci.
- **Ręcznie na jednym komputerze:** dwa okna gry (Godot: Debug → Customize Run Instances → 2), jedno zakłada pokój, drugie dołącza na `127.0.0.1`.
- **Ręcznie we trójkę:** paczka Windows z PR-u (`zlomiarz-windows`), jeden zakłada pokój, dwóch dołącza. Tego workery nie sprawdzą same: to wasz test.

## 8. Decyzje dla was
1. **Kiedy:** M1 teraz (rekomendacja, punkt 2) czy na końcu, jak w `GODOT_GAMEPLAY_PLAN.md`?
2. **Rura:** ENet + UPnP + ewentualnie Radmin VPN (rekomendacja) czy od razu dodatek WebRTC/Steam?
3. **Wspólny świat:** zostajemy przy modelu JS (zapis gospodarza = wspólna piwnica, gość nic nie traci)?
4. **Strażnicy wspólni** (liczeni u gospodarza) czy każdy swoich, jak w JS?

## 9. Tryby gospodarza (M1, #546)
Jedno okno gry: gospodarz jest zwykłym graczem, a serwer działa w tle jego okna (osobnej konsoli ani osobnego programu nie ma). Gospodarz ma własną figurkę i liczy się do limitu 3 osób (on + 2 gości). Goście łączą się adresem IP z portem `NET.port` (domyślnie 24680) i rozmawiają tylko z gospodarzem, który przekazuje wiadomości dalej (nigdy gość do gościa). Strażnicy i pies liczą się u gospodarza (`multiplayer.is_server()`).

## 10. Wspólna piwnica (M2, #567)
`scripts/net_state.gd` (dziecko `Net`, jak `net_raid.gd`). Zapis gospodarza jest piwnicą wszystkich: gość przy dołączeniu dostaje jego stan (swój odkłada na bok i nic nie zapisuje na dysk, `GameState.net_guest`), po wyjściu wraca jego własny. Pieniądze, metal, schowek, winda, ulepszenia i ceny są wspólne; torba, miejsce i podniesiony łup (to M3) zostają każdego swoje. Logika piwnicy zmienia `gs.state` wprost w wielu plikach, więc nie ma jednej funkcji „wydaj”: miejscem wspólnym jest `GameState.save_game()` (hak `on_commit`) plus timer 1 s. `flush()` porównuje stan z ostatnią uzgodnioną kopią i wysyła małe operacje: liczby jako „dodaj” (dwóch graczy przy kablu: oba wyniki się sumują), dzień/etap windy/ulepszenia jako „max”, reszta „ustaw”. Gość wysyła do gospodarza, ten stosuje, zapisuje (po 3 s) i rozsyła dalej. Zegar świata liczy gospodarz (wysyła co 2 s); gość sam nie zaczyna nowego dnia (`world_clock.gd`). Test: `test/net_test.gd`.

**Wydawanie i branie (#1035): decyduje gospodarz.** Gość robi swoje od razu, a gospodarz sprawdza całą jego wiadomość na prawdziwej piwnicy: czy starczy pieniędzy, metalu i sztuk, czy rzecz jednorazowa nie jest już kupiona, czy winda stoi tak, jak gość ją widział. „Nie” = nic z tej wiadomości się nie dzieje, gość dostaje stan gospodarza (swoje późniejsze, jeszcze nieprzyjęte zmiany ma nałożone z powrotem) i czyta „Ktoś był szybszy.”, „Brakuje pieniędzy.” albo „Brakuje: N kg stali.”. Przy wolnym łączu liczba na chwilę wraca. Jedna akcja = jedna wiadomość, więc akcja, która wydaje, ma się kończyć `save_game()`. Kowadło (#1061): sztuki z plecaka gościa (plecak nie jest wspólny, gospodarz nie ma jak ich oddać) znikają z niego dopiero po „tak”; do odpowiedzi nie da się ich położyć drugi raz (`cellar_processing.scrap_batch`, test `test/net_scrap_test.gd`).
Pod autem (`catalytic_car.gd`) to też prośby: jedna osoba pod autem, jeden katalizator (daje go dopiero „tak” gospodarza). Kto się rozłączy, zwalnia auto (`net_loot.gd _on_player_left`; wózek zwalnia się sam w `scrap_cart.gd`). Testy: `test/net_spend_test.gd`, `test/net_car_test.gd`, znaleziska z podłogi `test/net_loot_test.gd`. Czego nie wolno dać przed zapłatą (felczerka przez telefon), czeka na „tak” gospodarza, a „Kupiono” po odmowie zmienia się w powód odmowy (`GameState.after_agreed`, #1038). Tak samo mniejszy pojazd wypycha rzeczy z plecaka dopiero po „tak”.

**Sen jest głosowaniem (#1038, `scripts/net_sleep.gd`).** Gdy w pokoju jest ktoś jeszcze, łóżko nie usypia od razu: rusza głosowanie tym samym mechanizmem co rajd (jedno naraz, T / N, 30 s ciszy = nie): „Kuba chce spać do 07:00.” na ekranie i kredą na tablicy („Śpimy do:”). Pytający liczy się jako tak. Wszyscy tak = u wszystkich czarny ekran, gospodarz przesuwa wspólny zegar na ogłoszoną godzinę (po północy nowy dzień i ceny), Heat spada raz (jak po śnie w pojedynkę: co najmniej 6 h i bez północy po drodze), a każdy u siebie dostaje to, co daje łóżko: po co najmniej 6 h leczy nogi i ręce (50 HP, od 7 h wszystko), zdejmuje szynę i odsypia wódkę. Ktoś nie, ktoś wyszedł albo cisza = nikt nie śpi („Nie wszyscy chcą spać.”). Nie ma głosowania w czasie głosowania na rajd, rajdu (także gdy ktoś jeszcze jest na wyprawie) ani filmu o windzie. Sam w pokoju i w grze w pojedynkę łóżko działa jak zawsze. Test: `test/net_sleep_vote_test.gd`.

**Plecak gościa (#1038, `scripts/guest_keep.gd`).** Plecak należy do zapisu gracza. Własne gościa to: **plecak i jego rany (`health`)** (to, co strażnik zabierze, przepada na zawsze, #1117; pole `confiscated` zostaje tylko dla starych zapisów), a miejsce w zapisie to zawsze dom. Tylko to jest dopisywane do jego własnego pliku, na wierzch jego stanu sprzed wejścia do pokoju; pieniądze, schowek, metale, winda i reszta gospodarza nigdy tam nie trafiają. Kiedy: przy wejściu, przy każdej zmianie w domu (zapis idzie na dysk zanim wiadomość o zmianie wyjdzie do gospodarza, więc rzecz nie może być w dwóch miejscach), po powrocie z rajdu, przy wyjściu i przy zerwaniu połączenia w domu. Na rajdzie plik tylko ubywa: co wyszło z plecaka, znika z pliku, a łup staje się jego, gdy wyjdzie z rajdu (także na ekranie czekania na kolegów). Po awarii gry ma więc plecak z ostatniej chwili w domu, bez tego, co w rajdzie zużył, wyrzucił albo mu zabrano. To, co gość wcześniej włożył do wspólnego schowka, zostaje w pokoju u gospodarza. Testy: `test/net_guest_bag_test.gd`.

**Rozłączenie i powrót (#1070, decyzja Macieja).** Liczy się, czyja strona zerwała, i to widzi tylko komputer gościa (bez nowych wiadomości od gospodarza).
- **Gość sam wychodzi** (menu, „Wyjdź z pokoju”, zamknięcie okna, awaria jego gry) w trakcie swojego rajdu: łup z tej wyprawy przepada, zostaje to, co trzyma jego plik (plecak z chwili wyjazdu bez tego, co w rajdzie z niego wyszło). „Połączenie zerwane w trakcie wypadu: łup z tej wyprawy przepadł.”
- **Znika gospodarz** (zamknął pokój, padła mu gra albo łącze, czyli `server_disconnected`): gość **zachowuje plecak z chwili zerwania**, plik zapisuje się od razu, gość ląduje w domu we własnej grze. „Gospodarz zniknął w trakcie wypadu: zabierasz to, co masz w plecaku.”
- **Wyciągnięty kabel gościa wygląda u niego tak samo jak zniknięcie gospodarza** (nie da się odróżnić). Dlatego nawet przy zniknięciu gospodarza łup przepada („…a strażnik miał cię na oku…”), gdy strażnik miał gościa: jest zakuty albo właśnie go zakuwają, trzyma go pies, albo w ciągu ostatnich 20 s (`net.json GUEST_KEEP.seenMemoryS`) był widziany (oko pokazywało „zauważą cię”) lub gonił go strażnik albo pies luzem bliżej niż 25 m (`chaseNearM`). Te 20 s liczy się tylko, gdy gospodarz jeszcze przysyła strażników, więc czekanie po wyciągnięciu kabla (rozłączenie trwa do ~30 s) niczego nie zmywa. Spokojny gość z wyciągniętym kablem łup zachowa: tego nie da się sprawdzić z jego komputera.
- Gonitwę poznaje po odległości, bo gość nie wie, kogo strażnik goni: kolega uciekający tuż obok też się liczy.

Wózek i to, co na nim leży, należy do pokoju: gość tego nie zabiera (zostaje w zapisie gospodarza pod `cart`, jeśli gospodarz zdążył go zapisać). Wspólny schowek gospodarza nie dostaje niczego z plecaka gościa. Kto już wyszedł z rajdu i czeka na kolegów, ma łup u siebie. Zerwanie w domu niczego nie zmienia. Gdy znika gość, dla reszty liczy się jako skończony i rajd trwa. Po powrocie ląduje w domu w pokoju. **Do trwającego rajdu nie da się wrócić** (poza zakresem). Test: `test/net_host_drop_test.gd`.

**Ta sama gra (#1038, `scripts/net_version.gd`).** Przy dołączaniu gość i gospodarz porównują `NET.version` i `NET.protocol` (`data/net.json`), numer formatu zapisu i odcisk plików `scripts/` i `data/` (sześć znaków), więc dwa różne pobrania nie połączą się nawet bez podbijania numeru. Niezgodność = odmowa i po obu stronach „Inna wersja gry: ty …, gospodarz …. Pobierzcie tę samą paczkę.”. Gra ze źródeł i z paczki mają inne pliki, więc między nimi odcisk się nie liczy. W `net_version.gd` **nie wolno dodawać ani zmieniać RPC**: to jedyne, co muszą rozumieć obie strony. Gość z grą sprzed tej zmiany dostaje od nowego gospodarza na 4 s linijkę „Inna wersja gry: pobierzcie tę samą paczkę.” (przez starą wiadomość `NetRaid._note_rpc`, która pokazuje nieznany klucz tak, jak przyszedł; nie zmieniać jej nazwy ani nie dodawać RPC w `net_raid.gd` bez sprawdzenia starych gier), potem w lobby „Gospodarz zamknął pokój”. Nowy gość u starego gospodarza sam widzi „… gospodarz starsza …” i nie wchodzi. Test: `test/net_version_test.gd`.

**Finał (#1037):** dźwignię rozstrzyga gospodarz i **każdy w pokoju** ogląda film: na działkach na miejscu, gdzie indziej w kopii działek nad swoim ekranem (`elevator_ending_away.gd`), bez ruszania swojego miejsca.
Uczestnikom wspólnego rajdu gra stoi (gracz, strażnicy, pies, zegar rajdu), aż gospodarz powie, że skończyli wszyscy; strażnicy nie są w tym czasie wysyłani (`net_guards.gd`).
Noc do świtu mija raz, u gospodarza: od razu, a gdy trwa rajd (wszystkie są nocne, świt by go skończył), dopiero gdy wróci ostatni.
Kto pominie (Esc), czeka po ciemku na resztę najwyżej `ending.json room.skipWaitS` (10 s). **Zasada: kto jest na rajdzie i pominie, czeka na cały pokój** (bez limitu 10 s), bo rajd stoi, dopóki ktoś ogląda. Kto dołączy po dźwigni, filmu nie widzi.
Testy: `test/net_launch_test.gd`, `test/net_launch_raid_test.gd`.

**Wózek (#852):** jeden na wyprawę, wspólny; jest tylko po naprawie wraku na działkach (płaci jeden, raz). Pcha jedna osoba (drugie E: „Ktoś już pcha”), pozycja idzie 10 razy na sekundę od pchającego przez gospodarza, u innych obraz płynnie dogania (`cart.json netSmooth`). Ładować i zdejmować może każdy, o tym, kto dostał sztukę, decyduje gospodarz. Ładunek dowieziony do wyjścia idzie we wspólnym pokoju do **wspólnego schowka**, w grze solo do torby. Gdy gospodarz wyjdzie pierwszy, wózek dalej działa u tych, co zostali, i liczy się w chwili wyjścia ostatniego (ktoś musi wyjść czysto, wózek przy wyjściu); każdy z wyprawy czyta „Na wózku przyjechało: …”. Test: `test/net_cart_test.gd`.
