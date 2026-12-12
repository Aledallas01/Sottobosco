# Sottobosco · Il taccuino del naturalista

App iOS (SwiftUI) per annotare gli insetti incontrati durante le passeggiate.
Fotografi un insetto (o carichi una foto dalla libreria), Gemini lo riconosce, e la tua collezione
diventa una guida da sfogliare con una tavola illustrata per ogni specie.

Ispirazione: [Insect Explorer App di Geex Arts su Dribbble](https://dribbble.com/shots/26893458-Insect-Explorer-App).
Le illustrazioni dello shot non sono incluse: l'app disegna le sue con Gemini.

## Cosa fa

- **Nuovo avvistamento** (mirino in basso a destra): scatta una foto o caricala dalla libreria.
  Data e luogo vengono presi dall'EXIF della foto, altrimenti dalla posizione attuale.
- **Riconoscimento**: restituisce nome italiano, nome scientifico, ordine, famiglia, habitat,
  dimensioni e una curiosità.
  - Con **Apple Intelligence** (iOS 27 su iPhone compatibile) avviene sull'iPhone, senza rete, in pochi secondi.
  - Altrimenti, o con "Verifica con Gemini", usa Gemini (`gemini-flash-latest`, ragionamento ridotto al minimo).
  - Il motore si sceglie in Impostazioni › Riconoscimento (Automatico / Apple Intelligence / Gemini).
- **Tavole illustrate**: ogni specie ha la sua tavola in stile naturalistico ottocentesco
  (vista dorsale, inchiostro e acquerello, sfondo trasparente).
  - Le disegna **Apple Intelligence** sull'iPhone (Image Playground, stile libero `.any` su iOS 27,
    sfondo rimosso con Vision) oppure **Gemini**: si sceglie in Impostazioni › Tavole illustrate.
    I due motori hanno stili diversi; "Ridisegna tutte le tavole" rende la collezione uniforme.
  - Il database iniziale contiene 24 insetti comuni in Italia: la tavola viene disegnata la prima volta che apri la specie, poi resta salvata.
  - Se l'insetto fotografato non è nel database, la specie viene aggiunta e la tavola disegnata subito.
  - **Stile identico**: la prima tavola diventa il riferimento e viene inviata a Gemini insieme a ogni
    richiesta successiva, che ne copia tecnica, tratto e colori. Puoi cambiarla dal menu ••• di una specie.
- **Collezione** (schermata scura): le specie avvistate, da sfogliare come un mazzo di schede.
- **Guida da campo**: tutte le specie divise per ordine, con ricerca e filtro "solo avvistate".
- **Taccuino**: il registro degli avvistamenti con foto, luogo, mappa e note modificabili.

## Chiave Gemini

Creala gratis su <https://aistudio.google.com/apikey> e incollala nell'introduzione
o in **Guida → ⚙︎ Impostazioni**. Resta solo sull'iPhone.
Dalle impostazioni puoi anche cambiare i modelli (predefiniti: `gemini-flash-latest` e `gemini-nano-banana-3`).

## Build e installazione

La compilazione avviene su GitHub Actions (`.github/workflows/build-ios.yml`, runner `xcode-27`, serve l'SDK di iOS 27):
XcodeGen genera il progetto da `ios/project.yml`, `xcodebuild` compila senza firma e viene creato
`Sottobosco.ipa`, pubblicato come artefatto e come release di GitHub.

1. Fai push su `main` (o avvia il workflow a mano da *Actions → Build app iOS (IPA) → Run workflow*).
2. Scarica `Sottobosco.ipa` dall'ultima release (o con `scarica-app.bat`).
3. Installalo sull'iPhone con LiveContainer.

## Struttura

```
ios/
  project.yml              configurazione XcodeGen
  Sottobosco/
    App.swift              avvio, navigazione e barra in basso
    Theme.swift            colori, font e componenti grafici
    Models.swift           Species, Sighting, Identification
    Catalog.swift          database iniziale (24 specie)
    Store.swift            dati su disco, foto, tavole e stile di riferimento
    GeminiClient.swift     riconoscimento e generazione delle tavole (REST v1beta)
    Services.swift         chiave API, posizione, EXIF, ridimensionamento immagini
    CollectionView.swift   la mia collezione
    GuideView.swift        guida da campo
    LogView.swift          taccuino
    SpeciesDetailView.swift / SightingDetailView.swift
    NewSightingView.swift  foto/upload → riconoscimento → salvataggio
    SettingsView.swift / OnboardingView.swift
```
