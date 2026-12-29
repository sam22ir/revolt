import type { colonialEn } from "./en.ts";

type Same<T> = { -readonly [K in keyof T]: T[K] extends string ? string : Same<T[K]> };

/** Words of the colonial era's daily life: battle plans, army sweeps, camp stories, the great fort, the album and the last day. */
export const colonialFr: Same<typeof colonialEn> = {
  tactic: {
    title: "Plan de bataille",
    assault: {
      name: "Assaut",
      desc: "De front, avec tout. Brise les murs, mais un camp vous entend venir.",
    },
    ambush: {
      name: "Embuscade",
      desc: "Attendre près de la route. Mortel contre une colonne, inutile contre des murs.",
    },
    night: {
      name: "Attaque de nuit",
      desc: "Attendre la nuit (+1 min). Ils dorment ; mais une colonne en route veille.",
    },
    match: {
      strong: "Leur point faible",
      even: "Combat égal",
      weak: "Ils s’y attendent",
    },
    strongEffect: "Attaque +{{attack}} %, dégâts subis −{{defense}} %",
    weakEffect: "Attaque −{{attack}} %, dégâts subis +{{defense}} %",
    foughtAs: "{{tactic}} · {{match}}",
  },
  posture: {
    seen: "Ce que voient les guetteurs",
    moving: "En route",
    camped: "Au repos, au camp",
    dug_in: "Retranchés derrière des murs",
  },
  sweep: {
    banner: "Ratissage dans {{time}}",
    bannerOrder: "{{order}} · {{time}}",
    title: "L’armée arrive",
    intro: "Les guetteurs ont vu une colonne sur la route de la vallée. Elle atteindra le camp dans {{time}}.",
    force: "Soldats en approche",
    home: "Vos combattants au camp",
    defend: {
      name: "Défendre le camp",
      desc: "Combattez parmi vos rochers. Gagnez et leurs vivres sont à vous ; perdez et ils fouillent vos réserves.",
      done: "On reste et on se bat",
    },
    hide: {
      name: "Se cacher dans les grottes",
      desc: "Personne n’est blessé. Ce qu’on ne peut emporter à temps est perdu.",
      done: "On se cache dans les grottes",
    },
    move: {
      name: "Déplacer le camp",
      desc: "Tout emballer et partir cette nuit. Le camp change de place sur la carte, et ils fouillent la mauvaise montagne pendant {{days}} jours.",
      done: "Le camp a déménagé",
    },
    loses: "Vous perdriez",
    ifLost: "En cas de défaite",
    costs: "Coûte",
    nothing: "Rien",
    noOrder: "Sans ordre, le camp se cache.",
    chosen: "Votre ordre",
    choose: "Choisir",
    odds: {
      good: "Vos combattants peuvent les tenir",
      even: "Ce serait serré",
      bad: "Trop nombreux pour vous",
    },
    later: "Décider plus tard",
    movedTitle: "Le camp a déménagé",
    movedBody: "À l’aube, il ne reste sur l’ancienne montagne que des cendres froides. Ils la fouilleront des jours entiers.",
    report: {
      held: "Le camp a tenu",
      lost: "Ils sont entrés dans le camp",
      hid: "Ils n’ont trouvé personne",
      title: "Ratissage",
      force: "L’armée",
      garrison: "Votre camp",
      left: "Perdu",
      won: "Pris à l’ennemi",
      hidBody: "Ils ont fouillé la montagne toute la journée et sont repartis les mains vides. Vous n’avez perdu que ce que vous ne pouviez emporter.",
    },
  },
  fort: {
    tab: "Fort",
    title: "Le grand fort",
    intro: "Un fort, une semaine, toute l’alliance. Chaque combat gagné par l’un de vous l’use ; le bon plan de bataille frappe plus fort.",
    ends: "L’armée le répare dans {{time}}",
    damage: "Usure : {{have}} / {{need}}",
    mine: "Votre part : {{count}}",
    part: {
      wire: "Les barbelés sont coupés",
      gate: "La porte tombe",
      tower: "La tour tombe",
    },
    at: "À {{count}}",
    claim: "Récupérer",
    claimed: "Récupéré",
    top: "Qui frappe le plus fort",
    nobody: "Personne n’a encore frappé cette semaine. Soyez le premier.",
    failed: "Impossible de charger le fort. Réessayez dans un instant.",
    down: "Le fort est tombé !",
  },
  region: {
    free: "Région libre",
    heldFor: "L’armée revient dans {{time}}. Chaque victoire ici la retient plus longtemps.",
    danger: "Bientôt perdue : {{time}}",
  },
  album: {
    title: "Album",
    open: "Ouvrir l’album",
    intro: "Ce que votre camp a vécu.",
    locked: "Pas encore vécu",
    fought: "Combats gagnés",
    sweeps: "Ratissages surmontés",
    tales: "Histoires du camp",
    heroes: "Héros",
    villages: "Villages aidés",
    hint: "Touchez une image pour la relire.",
  },
  finale: {
    date: "Le premier jour de la liberté",
    line1: "Le premier matin.",
    line2: "Votre camp a gagné {{victories}} combats et surmonté {{sweeps}} ratissages.",
    line3: "À ceux qui ne l’ont pas vu.",
    close: "Vive les libres",
  },
  tale: {
    last_flour: {
      title: "La dernière farine",
      text: "Une veuve a marché deux jours jusqu’à nous, avec trois petits. Elle demande de la farine. On en a, pas beaucoup.",
      share: {
        choice: "Remplis son sac",
        thanks: "Elle a embrassé le pain avant de le prendre. Toute la vallée le saura.",
        join: "Ses frères sont venus ce matin. « Qui nourrit notre sœur, on est avec lui. »",
      },
      keep: {
        choice: "On doit la garder",
        quiet: "Elle a compris. Elle nous a même laissé des figues sèches. J’ai mal dormi.",
      },
    },
    lost_mule: {
      title: "La mule perdue",
      text: "La mule grise a cassé sa corde cette nuit, avec le chargement sur le dos ! Je peux la chercher, mais il me faut du pain pour la route.",
      search: {
        choice: "Va, prends du pain",
        found: "Retrouvée ! Elle mangeait l’orge de quelqu’un, calme comme un juge. Tout le chargement est là.",
        cave: "Elle m’a mené à une grotte. Quelqu’un y avait caché des caisses il y a longtemps, et des pièces dans une jarre !",
      },
      leave: {
        choice: "Laisse-la partir",
        back: "Elle est revenue seule à midi. La moitié du chargement, et aucune honte.",
        gone: "Partie. Un paysan s’est fait une amie aujourd’hui.",
      },
    },
    two_brothers: {
      title: "Deux frères",
      text: "Deux frères veulent nous rejoindre. Leur mère n’a qu’eux. Elle se tient au tournant de la route et ne dit rien.",
      both: {
        choice: "Prends-les tous les deux",
        brave: "Ils sont venus avec huit cousins. Leur mère est rentrée seule. On lui portera du pain chaque semaine.",
      },
      one: {
        choice: "L’un reste avec elle",
        mother: "Le plus jeune a pleuré de colère. La mère m’a pris la main sans pouvoir parler. Trois voisins sont venus à sa place.",
      },
    },
    school_wall: {
      title: "Quatre murs",
      text: "Les enfants écrivent au charbon sur une pierre. Donne-moi du bois et je leur fais quatre murs et une porte.",
      build: {
        choice: "Construis",
        lesson: "Écoute… tu entends ? Ils lisent tous ensemble. Le matin, plus personne ne parle fort au camp.",
        teacher: "Un instituteur en a entendu parler en ville. Il est arrivé avec une caisse de livres et ses économies.",
      },
      later: {
        choice: "Le bois est pour le camp",
        shade: "J’ai tendu une vieille toile entre deux arbres. Au moins, ils ont de l’ombre.",
      },
    },
    spring_dry: {
      title: "La source à sec",
      text: "La source ne donne plus que des gouttes. Kaddour dit qu’il y a de l’eau sous le figuier. Il faudrait creuser.",
      dig: {
        choice: "Creusez",
        water: "De l’eau ! Fraîche et douce ! Le jardin boit déjà.",
        stone: "Que de la pierre. Mais tout le monde a creusé côte à côte, et on a ri de Kaddour jusqu’au soir.",
      },
      carry: {
        choice: "Porte-la de la rivière",
        tired: "Quarante voyages. Mon dos connaît chaque pierre du chemin. Mais la marmite est pleine.",
      },
    },
    old_rifle: {
      title: "Le fusil du grand-père",
      text: "Un vieil homme offre le fusil que son grand-père portait contre les premiers soldats. Il est plus vieux que moi, c’est dire.",
      accept: {
        choice: "Accepte le fusil",
        works: "Huilé et nettoyé, il chante comme au premier jour. Salah a relevé le modèle de chaque pièce.",
        rust: "De la rouille, rien que de la rouille. On l’a accroché au-dessus de la porte. Chacun le touche en entrant.",
      },
      honour: {
        choice: "Garde-le, et mange avec nous",
        tells: "Il est resté jusqu’à la fin du feu, à raconter. Les jeunes n’ont pas bougé. Moi non plus.",
      },
    },
    wedding: {
      title: "Un mariage dans la montagne",
      text: "L’aide-infirmière et un garçon du deuxième groupe veulent se marier. Ici, maintenant. Ils disent : qui sait, au printemps ?",
      feast: {
        choice: "Une vraie fête !",
        dance: "Du couscous pour tous, et les femmes ont si bien chanté que les sentinelles ont oublié le froid.",
        guests: "Trois villages sont venus, de nuit, par des chemins différents. Certains invités ne sont pas repartis.",
      },
      small: {
        choice: "Du thé et des dattes",
        tea: "Du thé, des dattes, une bougie. Elle a dit que c’était le plus beau mariage de Tamoura. Peut-être bien.",
      },
    },
    deserter: {
      title: "Celui qui a fui",
      text: "Un soldat d’en face est au sentier du bas. Un appelé, vingt ans. Sans arme. Il dit qu’il ne veut plus faire ça.",
      listen: {
        choice: "Nourris-le, écoute-le",
        map: "Il nous a dessiné tout le poste au dos d’une lettre. Les portes, les heures, tout. Sa main tremblait.",
        letter: "Il a écrit à sa mère, puis à un journal. On lui a trouvé un chemin vers la mer.",
      },
      send: {
        choice: "Montre-lui la route du nord",
        dawn: "Il est parti à l’aube. Il s’est retourné une fois, la main sur le cœur.",
      },
    },
    letter_home: {
      title: "Une lettre à la maison",
      text: "Les combattants ont écrit à leurs familles. Vingt lettres ! Je peux les porter, mais le car et les gardiens coûtent cher.",
      carry: {
        choice: "Prends l’argent, va",
        answer: "Vingt lettres parties, vingt-trois revenues. L’une est pour un homme qui ne sait pas lire. Je la lui ai lue. On a pleuré tous les deux.",
        parcel: "Ils m’ont donné tant à manger que j’avais l’air d’une mule ! Du miel, des dattes, et des chaussettes. Tant de chaussettes.",
      },
      wait: {
        choice: "Trop dangereux maintenant",
        sigh: "Je les garde dans mon sac, au sec. Je les reconnais toutes au poids.",
      },
    },
    night_singer: {
      title: "La voix dans la nuit",
      text: "Un des jeunes chante la nuit, près du feu. C’est beau, mon enfant. Mais une voix va loin dans ces montagnes.",
      sing: {
        choice: "Laisse-le chanter",
        warm: "Personne n’a eu froid cette nuit. Personne.",
        heard: "Quelqu’un a entendu, oui. Cinq hommes de la vallée voisine, qui suivaient la chanson.",
      },
      hush: {
        choice: "Doucement, ce soir",
        safe: "Il la murmure maintenant. On se penche pour entendre. C’est encore mieux.",
      },
    },
    snow_road: {
      title: "La neige au col",
      text: "Le col est fermé par la neige. Donne aux hommes un bon repas et on l’ouvre à la pelle avant midi.",
      clear: {
        choice: "Mangez, puis creusez",
        traders: "Les premiers à passer étaient les marchands du sud. Ils ont bien payé, et de bonne humeur !",
        doctor: "Un médecin attendait de l’autre côté depuis hier, sa sacoche sur les genoux.",
      },
      wait: {
        choice: "Le soleil s’en chargera",
        melt: "Il l’a fait, en quatre jours. On a fait des skis aux enfants avec de vieilles caisses.",
      },
    },
    stolen_sheep: {
      title: "À qui le mouton ?",
      text: "Deux bergers, un mouton, et chacun jure que c’est le sien. Ils veulent que tu juges. Le mouton n’a pas d’avis.",
      judge: {
        choice: "Que le mouton choisisse",
        fair: "Il est allé droit vers le vieux et s’est couché sur ses pieds. Même l’autre a ri.",
        grumble: "Il s’est enfui des deux. Ils sont repartis en se disputant, mais ensemble.",
      },
      replace: {
        choice: "Achète un second mouton",
        both_glad: "Deux bergers, deux moutons, un déjeuner pour tous. C’est ainsi qu’une montagne reste une seule montagne.",
      },
    },
  },
  taleUi: {
    waiting: "{{name}} veut vous parler",
    free: "Ne coûte rien",
    result: "Ce qu’il en est sorti",
    gained: "Vous recevez",
    fighters: "{{count}} combattants vous rejoignent",
    nothing: "Rien de plus",
    close: "Bien",
  },
  livePage: {
    title: "Événements et passe",
    open: "Événements",
    running: "En cours",
    ended: "Terminé : votre récompense vous attend",
    points: "{{count}} points",
    claimAll: "Tout récupérer ({{count}})",
    seasonOf: "Saison {{n}}",
  },
};
