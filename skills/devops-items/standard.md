# Standaard voor DevOps-items (met Claude of een ander AI-hulpmiddel)

Voorstel · 5 december 2026 · Menno Laan

This file is the source text of the standard. `SKILL.md` beside it says how Claude applies it. When the two disagree, this file wins. Update it when the team changes the standard.

## Doel en principes

Een mens moet elk item kunnen lezen zonder een ander item te openen. Een AI-hulpmiddel mag de tekst schrijven, maar schrijft voor die lezer.

- De lezer is de business: accountmanager, product owner, sales. Technische details staan in de taken, de wiki of de PR, niet in de Feature of de Story.
- Refinement doen we samen. De Definition of Ready bepaalt wanneer een story een sprint in kan. Een AI-hulpmiddel bereidt voor, het team beslist.
- De beschrijving is de huidige stand. Een besluit of correctie gaat de beschrijving in. Een comment is discussie en historie.
- Een link, geen nummer. Elke verwijzing naar een ander item is klikbaar en heeft een titel.
- Een afhankelijkheid is een link, geen zin in de tekst.
- De persoon die plaatst, is eigenaar van de tekst, ook als een AI-hulpmiddel de tekst schreef.
- Structuur, geen extra tekst. Kopjes, links en één vraag per besluit maken een item leesbaar. Een langere beschrijving doet dat niet.

## Sjablonen per type

Elk type heeft vaste kopjes in deze volgorde. Een kopje zonder inhoud valt weg. De titel is Nederlands en noemt de uitkomst; een story krijgt een maat (- S, - M, - L).

| Type | Kopjes in de beschrijving | Hoort er niet in |
|---|---|---|
| Feature | Doel (2-3 zinnen: wat en waarom) · Scope · Buiten scope · Afhankelijkheden · Definition of Done · Open vragen | Een lijst van de stories (dat zijn child-links), technische ontwerpkeuzes |
| User Story | Ik ben ..., wil ..., om ... · Context · Randvoorwaarden · Afhankelijkheden · Testscript · Open vragen. Acceptatiecriteria staan in het veld Acceptance Criteria, als Gegeven / Wanneer / Dan | Hoe het gebouwd wordt (dat staat in de taken) |
| Task | Wat er af is als de taak klaar is, in 1-3 zinnen. Uren in Remaining Work | Een herhaling van de story |
| Bug | Stappen om te herhalen · Verwacht · Werkelijk · Omgeving (dev of acc) · Foutmelding of schermafdruk | Een oplossing die als feit wordt gebracht |

## Definition of Ready

Een story gaat pas een sprint in als hij Ready is. De product owner en het team toetsen dat samen in de refinement. Een AI-hulpmiddel mag vooraf toetsen en meldt welke punten ontbreken.

1. Het doel staat in de zin Ik ben ..., wil ..., om ...
2. De acceptatiecriteria staan in het veld Acceptance Criteria, als Gegeven / Wanneer / Dan.
3. Elke afhankelijkheid is een Predecessor-link, en geen voorganger heeft de tag Blocked.
4. Onder Open vragen staat niets meer, of elke open vraag heeft een eigenaar en houdt de bouw niet tegen.
5. Het team heeft de story geschat en hij past in één sprint.
6. Het testscript zegt hoe de business de story controleert.

Een story die Ready is, krijgt de tag Ready. Een feature is Ready als Doel, Scope en Definition of Done zijn ingevuld en de stories als children zijn gelinkt.

## Links en afhankelijkheden

Een afhankelijkheid bestaat alleen als link op het bord. De tekst legt in één regel uit waarom.

1. Linktype. Predecessor (voorganger) betekent: dat item moet eerst klaar zijn. Successor (opvolger) is de andere kant. Related is geen afhankelijkheid. Parent/Child is de hiërarchie. Alleen Predecessor/Successor geeft een afhankelijkheidslijn in Delivery Plans (bron).
2. Niveau. Leg de link op het niveau waar je plant. Voor de roadmap: feature naar feature, zodat Delivery Plans de lijn tonen. Voor de sprint: story naar story, zodat het team ziet welke story precies wacht. Alleen een link tussen features verbergt welke story geblokkeerd is.
3. In de tekst. Onder Afhankelijkheden staat per link één regel: de klikbare link met nummer en titel, en waarom.
4. Verwijzingen. Schrijf nooit alleen een nummer. Schrijf altijd een klikbare link met titel, bijvoorbeeld #120 Inschrijving vastleggen in het ledenportaal.
5. Via een AI-hulpmiddel of de API. Een #120 die een script of de API in een beschrijving of comment zet, wordt geen link. Op #135 Ledenimport uit het oude systeem staan de nummers daarom als platte tekst (gecontroleerd op 5 december 2026). Het hulpmiddel schrijft een gewone link naar `https://dev.azure.com/example-org/Example%20Project/_workitems/edit/<nummer>` en legt daarnaast de echte link (Predecessor, Successor of Related) op het item.

## Geblokkeerd

Een geblokkeerd item is op het bord te zien, niet alleen in een comment. Ons proces heeft geen veld Blocked op Feature en User Story (gecontroleerd op 5 december 2026). We gebruiken daarom de tag Blocked, die in Azure DevOps gangbaar is.

1. Zet de tag Blocked. Een stijlregel op het bord (Board settings > Styles, regel op de tag) kleurt die kaarten rood.
2. Leg een Predecessor-link naar het item dat de blokkade oplost, bijvoorbeeld #131 Leesproef oude ledenadministratie.
3. Zet in een comment wat blokkeert, wie het oplost en wanneer we het weer bekijken. Hangt het af van een besluit, dan staat de persoon die beslist als @mention in de comment.
4. Haal de tag weg zodra de blokkade weg is. Zeg dat in één regel in een comment.

## Refinement en reviewcomments

Refinement doen we samen, in de refinementsessie. Een AI-hulpmiddel bereidt die voor: het toetst het item aan de Definition of Ready en zet open vragen onder Open vragen in de beschrijving. Een geschreven review plaatsen we alleen als een besluit niet tot de sessie kan wachten. Dan heeft de comment deze vorm.

### Vorm

1. Oordeel in één zin: Ready, niet Ready (met het punt van de Definition of Ready dat ontbreekt), of Blocked. Blocked krijgt ook de tag (zie Geblokkeerd).
2. Bevindingen, genummerd. Elk punt in maximaal 3 zinnen: wat we zagen, waarom het ertoe doet, ons voorstel.
3. Vragen, genummerd. Dezelfde vragen staan onder Open vragen in de beschrijving. Elke vraag heeft:
   - de bevinding waar hij bij hoort ("bij punt 6");
   - context in 2-3 zinnen gewone taal;
   - de opties, met het gevolg van elke optie;
   - ons advies;
   - wie beslist (@mention) en voor wanneer.
4. Schatting als voorstel, per taak in uren. Het team stelt de schatting vast in de refinement.

### Regels

- Elk nummer van een item is een klikbare link met titel.
- Gebruik echte opmaak: kopjes, genummerde lijsten, witregels. Geen blok tekst. Via de API schrijft het hulpmiddel HTML met alinea's en lijsten.
- Gebruik geen interne term zonder uitleg. Voorbeelden uit ons project: L-reeks, worker, Blob, poorten, nachtelijke run. Zeg wat het voor de gebruiker betekent, of laat het weg.
- Een correctie gaat de beschrijving of de eerste comment in, met "Bijgewerkt op <datum>: ...". Plaats geen losse correctie die de lezer zelf met de eerste comment moet combineren.
- Een beantwoorde vraag gaat de beschrijving in. De comment krijgt één regel: "Besloten op <datum>, verwerkt in de beschrijving."
- Detail dat alleen de bouwer nodig heeft, gaat naar een taak of de wiki, met een link.

## Voorbeeld: zo nu, zo volgens de standaard

De voorbeelden komen van #120 Inschrijving vastleggen in het ledenportaal en #135 Ledenimport uit het oude systeem.

### Vraag 1 op #120

Nu: "1. Eén ledenmodel met L-reeks?"

Volgens de standaard:

Vraag 1 (bij punt 1): Hoe slaan we een inschrijving op die een accountmanager in het ledenportaal vastlegt?

De matching werkt nu alleen met opdrachten uit het oude systeem en Webshop. Volgens de story komt een inschrijving uit het ledenportaal in de tabellen van de intake. Daar doet hij niet mee in de matching van elke nacht en staat hij niet in Leden.

- Optie A: de inschrijving wordt een gewone opdracht in het ledenportaal, met eigen nummers (L1, L2, ...). Gevolg: hij staat in Leden, wordt elke nacht gematcht en volgt dezelfde regels als een opdracht uit het oude systeem (Onvolledig, Gesloten).
- Optie B: de inschrijving blijft in de tabellen van de intake, zoals de story nu zegt. Gevolg: hij wordt niet gematcht en staat niet in Leden, tot dat apart gebouwd is.

Advies: optie A. Beslist door: de product owner, in de volgende refinement.

### Vraag 3 op #120

Nu: "3. Welk veld voor de volledigheidsindicator?"

Volgens de standaard:

Vraag 3 (bij punt 6): Welke tekst meet de volledigheidsindicator bij een inschrijving uit het ledenportaal?

De volledigheidsindicator uit #12 Inschrijving controleren waarschuwt als een inschrijving te weinig tekst heeft om goed te matchen. Hij meet nu de interne beschrijving uit het oude systeem. Een inschrijving die in het ledenportaal is vastgelegd, heeft dat veld niet.

- Optie A: de omschrijving plus de eisenlijst. Gevolg: de waarschuwing werkt op dezelfde manier voor inschrijvingen uit het ledenportaal.
- Optie B: alleen de omschrijving. Gevolg: een inschrijving met een volledige eisenlijst maar een korte omschrijving krijgt toch de waarschuwing.

Advies: optie A. Beslist door: de product owner, in de volgende refinement.

### Afhankelijkheden op #135

Nu: een regel met zes nummers zonder link, en geen link op het item.

Volgens de standaard, als links op het item en zo in de tekst:

- Predecessor #118 Lid en lidmaatschap: de migratie vult de leden, contactpersonen en inschrijvingen die deze feature bouwt.
- Predecessor #127 Marketing consent contactpersonen: de migratie mag geen consent-mail versturen.
- Predecessor #124 Optiesets beheren in Beheer: de keuzelijsten starten met de waarden uit het oude systeem.
- Successor #140 Go-live: Ledenportaal leidend voor leden en inschrijvingen: de go-live wacht op de definitieve migratie.

## Werken met een AI-hulpmiddel

Iedereen die items met Claude of een ander hulpmiddel schrijft, geeft het hulpmiddel deze standaard mee. Zo schrijven beide kanten in dezelfde vorm.

- Instructie. Zet deze standaard in de instructies of de skill van het hulpmiddel, zodat het elk item in deze vorm schrijft en de checklist hieronder controleert.
- Eigenaar. De persoon wiens account plaatst, leest het item voor het plaatsen en is eigenaar van de tekst.
- Geen verborgen werk. Wat het hulpmiddel uitzocht en de lezer nodig heeft, staat in het item of achter een link. Wat alleen het hulpmiddel nodig heeft, blijft van het bord.

## Checklist voor plaatsen

1. Elk nummer is een klikbare link met titel.
2. Elke afhankelijkheid is een Predecessor- of Successor-link op het item, op het niveau waar we plannen.
3. Een geblokkeerd item heeft de tag Blocked en een link naar de blokkade.
4. De acceptatiecriteria staan in het veld Acceptance Criteria.
5. Open vragen staan onder Open vragen in de beschrijving, en elke vraag is te beantwoorden zonder een ander item te openen.
6. Er staat geen interne term zonder uitleg in.
7. De tekst heeft kopjes en lijsten, geen blok tekst.
8. Besluiten staan in de beschrijving, niet alleen in een comment.

## Nog samen te beslissen

- Wie de Definition of Ready vaststelt: de product owner alleen, of de product owner en het team samen.
- Waar deze standaard staat en wie hem bijhoudt: in de wiki van het project of in dit document.
- Passen we bestaande open items aan, of alleen nieuwe? Voorstel: alleen de items die in de volgende refinement komen.

## Bronnen

- Track dependencies by using Delivery Plans, Microsoft Learn, gelezen op 5 december 2026.
- Link types reference, Microsoft Learn, gelezen op 5 december 2026.
- Bord example-org: de beschrijving en de linktypen van de feature Ledenimport uit het oude systeem, en de velden van Feature en User Story, gelezen via de REST API op 5 december 2026.
