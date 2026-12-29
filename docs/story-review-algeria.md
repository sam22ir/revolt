# Algeria story: claims and sources for the reviewer

Draft text for chapters 1 to 10 (`story.algeria.ch1` to `ch10` in `packages/locales/src/locales/{en,ar,fr}.ts`). Every
chapter is still `reviewed: false` (see `docs/story-review.md` for the gate and how to
flip a chapter). The text was written by an AI assistant from general historical knowledge, not from archival work:
please check every claim below, and correct or cut whatever does not hold.

## What the chapters cover

| Chapter | Title (en) | Time and place | Game objective |
| --- | --- | --- | --- |
| 1 | Preparations | Autumn 1954, the Aurès | Command post level 2 |
| 2 | The Night of 1 November | 31 Oct to 1 Nov 1954, across Algeria and the Aurès | Recruit a hero, own 20 troops |
| 3 | Winter in the Mountains | Winter 1954–55, the Aurès | Win 1 battle, a hero at level 2 |

| 4 | The Word Spreads | Spring 1955, the countryside | Help 2 villages, own 60 troops |
| 5 | The Valley Meeting | 20 Aug 1956, the Soummam valley | A larger command post, more heroes |
| 6 | The Silent City | 28 Jan 1957 and after, Algiers | Village lessons studied |
| 7 | The Line | End of 1957, the Tunisian border | Win battles |
| 8 | The Great Sweep | 1959, the mountains | Come through army sweeps |
| 9 | The Streets | 11 Dec 1960, Algiers and other cities | Villages helped |
| 10 | Independence | 18 March to 5 July 1962 | The last goals |

The exact goals are in `packages/rules/src/data/story.ts`.

Choices made on purpose (GDD §6):

- No real person is named. Heroes stay role-only.
- The colonial side appears only as "the colonial army" and "the colonial authorities", never as a people.
- The player's first fight (chapter 3) is against a supply column of the army, not against civilians.
- Reprisals against villages are mentioned once, as context and a cost, never as a reward or mechanic.

## Claims to check

1. **Ch1 s1.** Before 1954, many Algerians had lost faith in legal politics after years of petitions, arrests and
   rigged elections (notably the 1948 Algerian Assembly elections under Governor-General Naegelen).
2. **Ch1 s2.** In 1954 young militants broke with the old nationalist party (the MTLD split between Messalists and
   Centralists; the CRUA formed in spring 1954) and decided on armed action. "From the towns" is a simplification.
3. **Ch2 s1.** On the night of 31 October to 1 November 1954 ("Toussaint rouge"), coordinated attacks hit police and
   gendarmerie posts, barracks and depots across Algeria, and the Aurès saw the most action. Note for the reviewer:
   civilians were also killed that night (among them the teacher Guy Monnerot near Tighanimine). The text does not
   mention it; decide whether it should.
4. **Ch2 s2.** A proclamation signed "Front de libération nationale" called for national independence; the
   authorities answered with arrests and reinforcements.
5. **Ch2 s3.** The first fighters were few and poorly armed. No number is given on purpose (estimates differ).
6. **Ch3 s1.** Over the winter of 1954–55 the French army sent reinforcements to the Aurès and ran sweeps; the
   fighters avoided open battle.
7. **Ch3 s2.** Ambushes on convoys and supply columns on mountain roads were a typical early tactic. The scene is
   generic, not a specific ambush.
8. **Ch3 s3.** Villages that fed and hid fighters suffered searches and collective reprisals.

9. **Ch4 s1.** The law on the state of emergency (3 April 1955; the National Assembly voted at the start of April). "Families are moved away from the mountains": the first
   regroupments in the Aurès began in this period and grew into the camps of 1957–60. Note for the reviewer: the events of 20 August 1955 in the Constantine region, the
   civilians killed there and the reprisals that followed are **not** in the text; decide whether they should be.
10. **Ch5 s1–s2.** The Soummam congress opened on 20 August 1956 at Ifri; it fixed the wilayas, the ranks and the CNRA and CCE. "Delegates from the regions": not every region
    was there (the Aurès and the external delegation were not). The text does not say so.
11. **Ch6 s1–s2.** The eight-day strike began on 28 January 1957. Soldiers forced shops open. "Many who are taken do not return" points to the disappeared of the Battle of
    Algiers; torture is not named. Women carrying messages and more in white haiks is well attested; the bombs in public places and their victims are **not** mentioned.
12. **Ch7 s1–s2.** The Morice Line on the Tunisian border, electrified, was finished by late 1957. A second line stood on the Moroccan border.
13. **Ch8 s1–s2.** The Challe plan of 1959: large forces staying on one massif after another, helicopters, "zones interdites" and regroupment camps.
14. **Ch9 s1–s2.** The demonstrations of 11 December 1960 in Algiers (Belcourt and beyond) and other cities, and the dead. The text gives no number.
15. **Ch10 s1–s2.** The Evian Accords were signed on 18 March 1962, the ceasefire took effect on 19 March at noon; the vote was on 1 July; independence is kept on 5 July, the
    day Algiers capitulated in 1830. The violence of spring and summer 1962 is **not** in the text.

## The pictures

The ten chapter paintings, the scenes and the faces (`apps/godot/art/story`, `scenes`, `heroes`, `people`) were made with an AI image tool (Lamsa Studio) on 28 December 2026 and
checked by eye for the period only: clothes, vehicles, flags, no monument built after 1962, no emblem of the Red Cross. A reviewer should look at them with the text.

## Language notes

- Arabic uses "المجاهدون" for the fighters, the usual Algerian term; English says "fighters", French "combattants".
  Check this is the register wanted.
- "1954–55" is written "1954–1955" in Arabic and "1954-1955" in French.
- The Arabic and French were written alongside the English, not by native speakers. They need a native read too.

- The camp stories (`tale.*`) are in Algerian Darija in the Arabic version, on purpose. They need a native read.

## Sources to check the claims against

- Benjamin Stora, *Histoire de la guerre d'Algérie (1954-1962)*, La Découverte, coll. Repères.
- Mohammed Harbi, *Le FLN, mirage et réalité. Des origines à la prise du pouvoir (1945-1962)*, Éditions Jeune Afrique, 1980.
- Gilbert Meynier, *Histoire intérieure du FLN, 1954-1962*, Fayard, 2002.
- Alistair Horne, *A Savage War of Peace: Algeria 1954-1962*, Macmillan, 1977.
- James McDougall, *A History of Algeria*, Cambridge University Press, 2017.
- The text of the Proclamation of 1 November 1954 (Déclaration du 1er novembre 1954).

No page references are given: they were not checked.
