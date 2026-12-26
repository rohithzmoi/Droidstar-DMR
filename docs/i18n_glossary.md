# DroidStar i18n terminology glossary

Terminology used in `translations/droidstar_{de,fr,it,es,pl}.ts`.
Goal: follow the usage of IARU member societies — DARC (de), REF (fr), ARI (it), URE (es), PZK (pl).

## Status legend

| Status | Meaning |
|---|---|
| **verified from society source** | The term was actually read on a web page of the national society or one of its local clubs/sections (URL given). |
| **from other ham source** | The term was actually read on an amateur-radio page that is not run by the society (URL given). |
| **unverified / own choice** | No source was read that confirms the term. Chosen by the translator (common usage / technical translation). Needs native-speaker review. |

Notes on the research:

- **IARU:** No official multilingual terminology glossary was found. IARU Region 1 only publishes an English *Glossary of Regulatory Acronyms*
  (https://www.iaru-r1.org/wp-content/uploads/2019/08/SRLC-Glossary-of-Regulatory-Acronyms.pdf) and translations of the
  *Ethics and Operating Procedures* booklet (https://www.iaru-r1.org/on-the-air/versions/). Neither is a UI term list, so national society usage was used instead.
- **DARC sources** are pages of DARC local clubs (Ortsverbände), not of the DARC head office.
- **ARI sources:** ari.it (head office) and aripz.it (ARI section Pozzuoli).
- **PZK:** The PZK BPK PDFs about DMR (bpk.pzk.org.pl) could not be downloaded/read here (only a search snippet was seen) — therefore they are **not** cited as verification.
- Items seen **only in a search-result snippet** (document not opened) are marked *unverified* with a remark, not as verified.
- The translations were produced with an LLM using this glossary as a constraint and checked automatically (completeness, placeholders). **No native-speaker review has taken place.**

### Sources used (actually read)

| Key | URL | Type |
|---|---|---|
| DARC-Q03 | https://www.darc.de/der-club/distrikte/q/ortsverbaende/03/faqs-zu-dmr/ | DARC local club Q03, DMR FAQ |
| DARC-E38 | https://www.ov-e38.de/amateurfunk-lexikon-a-z/ | DARC local club E38, ham radio lexicon |
| REF | https://www.r-e-f.org/index.php?id=1279&option=com_content&view=article | REF |
| DMR75 | https://dmr75.fr/glossaire-dmr | other ham/DMR community source (fr) |
| ARI-1 | https://www.ari.it/buono-a-sapersi/6370-un-protocollo-che-puo-interessare.html | ARI |
| ARI-2 | https://www.ari.it/buono-a-sapersi/6596-come-trovare-i-ripetitori.html | ARI |
| ARI-PZ | https://www.aripz.it/guida-dmr/ | ARI section Pozzuoli, DMR guide |
| URE | https://ure.es/repetidores/ | URE |
| PZK-OT32 | https://ot32.pzk.org.pl/przemienniki/ | PZK branch OT32, repeater list |

Seen only as search snippets (not opened, therefore not used for verification):
REF-66 PDF https://www.ref66.fr/wp-content/uploads/2018/12/TGREFLECTEURS-3f.pdf (Réflecteur, TG, Time Slot, "Déconnexion"),
URE section EA4 DMR map PDF on ea4ffi.ure.es (TG/TalkGroup, Slot, Color Code, "desconectar"),
PZK BPK DMR PDFs on bpk.pzk.org.pl (Talkgroups (TG), TS1/TS2, hotspots).

## Glossary

Format per cell: **term used in the app** — status (source key / remark).

| English | German (DARC) | French (REF) | Italian (ARI) | Spanish (URE) | Polish (PZK) |
|---|---|---|---|---|---|
| Talkgroup (TG) | **Talkgroup** — verified from society source (DARC-Q03, DARC-E38) | **Talkgroup** — from other ham source (DMR75) | **TalkGroup** — verified from society source (ARI-PZ) | **Talkgroup** — unverified / own choice (URE section PDF snippet shows "TalkGroup") | **Grupa rozmówna** — unverified / own choice (PZK snippet shows "Talkgroups (TG)") |
| Reflector | **Reflektor** — verified from society source (DARC-E38) | **réflecteur** — unverified / own choice (REF-66 snippet shows "Réflecteur") | **riflettore** — unverified / own choice (ARI-PZ uses English "reflector") | **reflector** — unverified / own choice | **reflektor** — unverified / own choice |
| Repeater | **Relais** — verified from society source (DARC-Q03, DARC-E38) | **relais** — verified from society source (REF) | **ripetitore** — verified from society source (ARI-2, ARI-PZ; ARI-1 also "ponte") | **repetidor** — verified from society source (URE) | **przemiennik** — verified from society source (PZK-OT32) |
| Hotspot | **Hotspot** — verified from society source (DARC-Q03, DARC-E38) | **hotspot** — from other ham source (DMR75) | **hotspot** — verified from society source (ARI-PZ) | **hotspot** — unverified / own choice | **hotspot** — unverified / own choice (PZK snippet shows "hotspots") |
| Callsign | **Rufzeichen** — verified from society source (DARC-Q03, DARC-E38) | **indicatif** — verified from society source (REF) | **nominativo** — verified from society source (ARI-PZ) | **indicativo** — verified from society source (URE) | **znak wywoławczy** — unverified / own choice |
| TX / RX | **TX / RX** (kept) — unverified / own choice | **TX / RX** (kept) — unverified / own choice | **TX / RX** (kept) — unverified / own choice | **TX / RX** (kept) — unverified / own choice | **TX / RX** (kept) — verified from society source (PZK-OT32) |
| PTT | **PTT** (kept) — unverified / own choice | **PTT** (kept) — unverified / own choice | **PTT** (kept) — unverified / own choice | **PTT** (kept) — unverified / own choice | **PTT** (kept) — unverified / own choice |
| Beacon (APRS) | **Bake** — verified from society source (DARC-E38) | **balise** — verified from society source (REF) | **beacon** — unverified / own choice | **baliza** — verified from society source (URE) | **beacon** — unverified / own choice |
| Locator | **Locator** — verified from society source (DARC-E38) | **Locator** — unverified / own choice | **Locator** — unverified / own choice | **Locator** — verified from society source (URE) | **Lokator** — unverified / own choice |
| Squelch (glossary only, no UI string at present) | **Squelch** / Rauschsperre — verified from society source (DARC-E38, "Squelch") | **squelch** — unverified / own choice | **squelch** — unverified / own choice | **squelch** — unverified / own choice | **blokada szumów** — unverified / own choice |
| Net (on-air net, "Nets" tab) | **Runden** — unverified / own choice (DARC-Q03 "Netz" means network, not an on-air net) | **Nets** — unverified / own choice | **Net** — unverified / own choice (ARI-1 "rete" = network) | **Ruedas** — unverified / own choice | **Kręgi** — unverified / own choice |
| Log | **Log** — unverified / own choice | **Log** — unverified / own choice | **Log** — unverified / own choice | **Registro** — unverified / own choice | **Dziennik** — unverified / own choice |
| Gateway | **Gateway** — verified from society source (DARC-E38) | **passerelle** — unverified / own choice | **gateway** — verified from society source (ARI-PZ) | **pasarela** — unverified / own choice | **bramka** — unverified / own choice |
| Timeslot (Slot) | **Zeitschlitz** — verified from society source (DARC-Q03, DARC-E38; both also use "Timeslot/Time Slot") | **Slot** — from other ham source (DMR75) | **Slot** — verified from society source (ARI-1, ARI-PZ) | **Slot** — unverified / own choice (URE section PDF snippet shows "Slot") | **Szczelina** (czasowa) — unverified / own choice (PZK snippet: "TS1/TS2") |
| Color Code (CC) | **Color Code** — verified from society source (DARC-E38) | **Code couleur** — unverified / own choice (DMR75 uses English "Color Code") | **Codice colore** — verified from society source (ARI-PZ, "codici colore") | **Código de color** — unverified / own choice (URE section PDF snippet shows "Color Code") | **Kod koloru** — unverified / own choice |
| Frequency | **Frequenz** — verified from society source (DARC-Q03, DARC-E38) | **fréquence** — unverified / own choice | **frequenza** — verified from society source (ARI-PZ) | **frecuencia** — verified from society source (URE) | **częstotliwość** — unverified / own choice |
| Mode | **Betriebsart** — verified from society source (DARC-E38) | **Mode** — verified from society source (REF) | **Modo** — verified from society source (ARI-PZ, "modi") | **Modo** — verified from society source (URE) | **Tryb** — unverified / own choice |
| Station | **Station** — unverified / own choice | **Station** — verified from society source (REF) | **Stazione** — unverified / own choice | **Estación** — verified from society source (URE) | **Stacja** — unverified / own choice |
| Scan | **Scan** — unverified / own choice | **Balayage** — unverified / own choice | **Scansione** — unverified / own choice | **Escaneo** — unverified / own choice | **Skanowanie** — unverified / own choice |
| Signal | **Signal** — unverified / own choice | **signal** — unverified / own choice | **segnale** — unverified / own choice | **señal** — unverified / own choice | **sygnał** — unverified / own choice |
| Gain | **Verstärkung** — unverified / own choice | **gain** — unverified / own choice | **guadagno** — unverified / own choice | **ganancia** — unverified / own choice | **wzmocnienie** — unverified / own choice |
| AGC | **AGC** (Automatische Verstärkungsregelung) — unverified / own choice | **CAG / AGC** — unverified / own choice | **AGC** — unverified / own choice | **AGC** — unverified / own choice | **ARW / AGC** — unverified / own choice |
| Tracking | **Tracking** — unverified / own choice | **Suivi** — unverified / own choice | **Tracking** — unverified / own choice | **Seguimiento** — unverified / own choice | **Śledzenie** — unverified / own choice |
| Connect / Disconnect | **Verbinden / Trennen** — unverified / own choice | **Connecter / Déconnecter** — unverified / own choice (REF-66 snippet: "Déconnexion") | **Connetti / Disconnetti** — unverified / own choice (ARI-1 uses "scollega") | **Conectar / Desconectar** — unverified / own choice (URE section snippet: "desconectar") | **Połącz / Rozłącz** — unverified / own choice |
| Message | **Nachricht** — unverified / own choice | **Message** — unverified / own choice | **Messaggio** — unverified / own choice | **Mensaje** — unverified / own choice | **Wiadomość** — unverified / own choice |
| Node | **Knoten** (Node kept in product names) — verified from society source (DARC-E38) | **nœud** — unverified / own choice | **nodo** — unverified / own choice | **nodo** — unverified / own choice | **węzeł** — unverified / own choice |
| Room | **Raum** — unverified / own choice | **salon** — unverified / own choice | **stanza** — unverified / own choice | **sala** — unverified / own choice | **pokój** — unverified / own choice |
| Host | **Host** — unverified / own choice | **Hôte** — unverified / own choice | **Host** — unverified / own choice | **Host** — unverified / own choice | **Host** — unverified / own choice |
| Digital voice | **Digitalsprache** — unverified / own choice | **voix numérique** — unverified / own choice | **voce digitale** — unverified / own choice | **voz digital** — unverified / own choice | **głos cyfrowy** — unverified / own choice |
| Vocoder | **Vocoder** — unverified / own choice | **Vocodeur** — unverified / own choice | **Vocoder** — unverified / own choice | **Vocoder** — unverified / own choice | **Wokoder** — unverified / own choice |

### Additional languages: Greek, Czech, Danish, Estonian, Slovak

Terminology given to the translator for these languages (society named for reference only).
**All entries: unverified / own choice** — no society page was read for these terms; a
native-speaker review (ideally a member of the society) should confirm them.

| English | Greek (RAAG) | Czech (ČRK) | Danish (EDR) | Estonian (ERAÜ) | Slovak (SZR) |
|---|---|---|---|---|---|
| Talkgroup (TG) | Talkgroup | Talkgroup | talegruppe | talkgroup | TG |
| Reflector | Reflector | reflektor | reflektor | reflektor | reflektor |
| Repeater | επαναλήπτης | převáděč | repeater | repiiter | prevádzač |
| Hotspot | hotspot | hotspot | hotspot | hotspot | hotspot |
| Callsign | διακριτικό κλήσης | volací znak | kaldesignal | kutsung | značka |
| Timeslot | Timeslot | časový slot | timeslot | timeslot | timeslot |
| Color Code (CC) | Color Code | Color Code | Color Code | color code | color code |
| Frequency | συχνότητα | kmitočet | frekvens | sagedus | frekvencia |
| Beacon (APRS) | beacon | maják | beacon | majakas | maják |
| Locator | locator | lokátor | locator | lokaator | lokátor |
| Log | ημερολόγιο (log) | deník | log | logi | log / denník |
| Gateway | πύλη | brána | gateway | lüüs | brána |
| Connect / Disconnect | σύνδεση / αποσύνδεση | připojit / odpojit | forbind / afbryd | ühenda / katkesta | pripojiť / odpojiť |
| Mode | τρόπος λειτουργίας | druh provozu / režim | mode | režiim | mód |
| Station | σταθμός | stanice | station | jaam | stanica |
| Node | κόμβος | uzel | node | sõlm | uzol |
| Settings | Ρυθμίσεις | Nastavení | Indstillinger | Seaded | Nastavenia |
| QSO Replay | — | — | — | QSO kordus | Prehrávanie QSO (replays: nahrávky) |

Estonian and Slovak: about two thirds of the strings were translated by an LLM with the rules in
`docs/i18n.md`, the rest (481 et / 341 sk strings, mostly SettingsPage, SimplePage, Wavelog,
transcription status) by hand in the same terminology. Both still need a native-speaker review.

## Always kept unchanged (all languages)

QSO, PTT, TX, RX, TG, CC, TS1/TS2, APRS, SSTV, ADIF, mode names (REF, DCS, XRF, YSF, FCS, DMR, P25, NXDN, M17, IAX, FMF, EchoLink),
network/product names (BrandMeister, BM SelfCare, TGIF, DAPNET, Wavelog, Whisper model tiers), D-STAR fields (MYCALL, URCALL, RPTR1, RPTR2), units (dB, km, hPa).

## Known inconsistencies to review

- German uses "Zeitschlitz" in the UI; DARC pages use both "Zeitschlitz" and "Timeslot".
- Angle-bracket placeholders in command help texts (e.g. `<CALLSIGN>`) are translated in de/fr/it/es (e.g. `<RUFZEICHEN>`) but kept in pl. They are display hints only, not protocol tokens.
- HostsPage format hint `<mode> <name> <host> <port>`: partially English in fr/pl, translated in it/es (display only).
- Several French/Spanish choices (Code couleur, Código de color, réflecteur) differ from the English loan words seen in DMR community material; a native-speaker review should decide.
