# Balcony Rush

Mobilna gra zręcznościowa 2D (Godot 4 + GDScript): ogrodnik podróżuje po świecie
i przycina rośliny na balkonach. Dwa przyciski: **PRZYTNIJ** i **DALEJ**.

> Two buttons. Every second counts. A whole world to discover.

## Wersja w przeglądarce

Każdy push na `main` buduje wersję webową i publikuje ją na GitHub Pages:
**https://lecztomek.github.io/gardener/**

Sterowanie: `←` – przytnij, `→` – dalej (także Spacja/Enter). Na telefonie: lewa połowa ekranu – przytnij, prawa – dalej. `Esc` – menu, `M` – wycisz dźwięk. W menu do wyboru wersja 2D (rysowana) i 2.5D (świat 3D z boczną kamerą).

## Uruchomienie lokalnie

1. Zainstaluj [Godot 4.3+](https://godotengine.org/download).
2. Otwórz `project.godot` i naciśnij F5.

## Etapy

- [x] 0. Szkielet projektu + build webowy na GitHub Pages
- [x] 1. Logika rdzenia (cięcia, czas, combo, cele) + testy + grywalny prototyp
- [x] 2. Menu startowe, sterowanie strzałkami / połówkami ekranu, ładniejszy świat (paralaksa, życie, animacje)
- [ ] 2b. Dane: rośliny, balans, Rzym – poziomy (JSON)
- [ ] 3. Generator planszy z modułów
- [ ] 4. Grywalny prototyp (grafika z kodu, HUD, kamera)
- [ ] 5. Menu, poziomy, podsumowanie, zapis
- [ ] 6. Sklep, Endless, kolekcja, dźwięk
