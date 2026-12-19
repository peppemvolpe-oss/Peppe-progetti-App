class BlogPost {
  const BlogPost({
    required this.slug,
    required this.date,
    required this.category,
    required this.title,
    required this.excerpt,
    required this.body,
  });

  final String slug;
  final String date;
  final String category;
  final String title;
  final String excerpt;
  final List<String> body;
}

const List<BlogPost> blogPosts = [
  BlogPost(
    slug: "la-radio-ha-un-nome-fox-radio",
    date: "2026-12-18",
    category: "App",
    title: "La radio ha un nome: Fox Radio",
    excerpt:
        "La radio dentro Fox'n Games ha trovato il suo nome definitivo: Fox Radio.",
    body: [
      "La radio dentro Fox'n Games ha trovato il suo nome definitivo: Fox Radio. Nuovo logo, fasce orarie aggiornate e la stessa idea di sempre: musica scelta con calma, da ascoltare mentre fate altro.",
      "Con la versione 1.0.39 ho anche sistemato un piccolo conteggio degli ascoltatori quando mettete in pausa. Roba da dietro le quinte, ma mi piace che le cose funzionino bene.",
      "Il resto lo scoprite dentro, come sempre.\n— Peppe",
    ],
  ),
  BlogPost(
    slug: "una-radio-in-home",
    date: "2026-12-17",
    category: "App",
    title: "Una radio in Home, e un nome più semplice",
    excerpt:
        "Oggi Fox'n Games ha una voce in più: in Home trovate la sezione di Fox Radio, la mia radio.",
    body: [
      "Oggi Fox'n Games ha una voce in più. In Home trovate la sezione di Fox Radio, la mia radio: si ascolta da lì, con calma, mentre il resto dell'app resta a portata di mano.",
      "E poi una piccola cosa che mi piace molto: su Instagram ora sono semplicemente @foxngames. Nome più pulito, stesso progetto.",
      "Il resto lo scoprite dentro, come sempre.\n— Peppe",
    ],
  ),
  BlogPost(
    slug: "foxn-games-anche-dal-browser",
    date: "2026-12-16",
    category: "App",
    title: "Fox'n Games anche dal browser",
    excerpt:
        "Da oggi Fox'n Games si apre anche dal browser, per chi ha iPhone o sta al computer.",
    body: [
      "Da oggi Fox'n Games si apre anche dal browser, per chi ha iPhone o sta al computer: giochi e sezioni principali sono lì, anche come ospite.",
      "L'app Android resta l'esperienza completa, e sulle stanze sto ancora lavorando.",
    ],
  ),
  BlogPost(
    slug: "piccoli-lavori-nuove-stanze",
    date: "2026-12-15",
    category: "App",
    title: "Piccoli lavori, nuove stanze",
    excerpt:
        "Fox'n Games cresce piano piano: qualche dettaglio sistemato e nuovi spazi da condividere.",
    body: [
      "Fox'n Games cresce piano piano. In questi giorni ho sistemato qualche dettaglio nei giochi e aperto nuovi spazi da condividere con chi passa di qui.",
      "Il resto lo trovate dentro l'app, come sempre.",
    ],
  ),
  BlogPost(
    slug: "piccoli-lavori-in-corso",
    date: "2026-12-14",
    category: "App",
    title: "Piccoli lavori in corso",
    excerpt:
        "Ho sistemato qualche dettaglio e dato più spazio alla volpe. Il resto scoprilo usando l'app.",
    body: [
      "Oggi ho fatto un po' di manutenzione: un collegamento che non portava da nessuna parte adesso porta nel posto giusto, e qualche passaggio è diventato più piacevole da guardare.",
      "La volpe, intanto, ha iniziato a farsi vedere più spesso mentre prepara le cose. E da oggi tutto questo ha anche un nome nuovo: Fox'n Games. Anche la pagina Instagram si è aggiornata: ora è @foxngames.",
    ],
  ),
  BlogPost(
    slug: "nuovo-disegno-scacchio-vicino",
    date: "2026-12-12",
    category: "Disegni",
    title: "Un nuovo disegno, e SCACCHIO sempre più vicino",
    excerpt:
        "Oggi ho pubblicato su @peppefoxx_drawings un nuovo disegno a matita: una coppia anime abbracciata.",
    body: [
      "Oggi ho pubblicato su @peppefoxx_drawings un nuovo disegno a matita: una coppia anime abbracciata. È uno di quei disegni nati senza troppi piani, solo io e la matita, e sono curioso di vedere come verrà accolto.",
      "Intanto continuo a lavorare su SCACCHIO: le stanze online tra app e sito sono state unite nel codice, così una partita potrà iniziare da una parte e continuare dall'altra. La prova definitiva arriverà con la prima versione stabile dell'app.",
    ],
  ),
  BlogPost(
    slug: "solo-progetti-pronti",
    date: "2026-12-12",
    category: "Progetti",
    title: "Solo progetti pronti da usare",
    excerpt:
        "Ho fatto pulizia nell'hub: restano i tre giochi di scacchi, il sito dei miei progetti, i disegni e la pagina Instagram. Solo cose finite, che puoi aprire e provare subito.",
    body: [
      "Oggi ho riordinato l'hub. Voglio che qui dentro ci sia solo quello che è pronto davvero: cose finite, che puoi aprire e usare subito, senza pagine «in costruzione» e senza progetti a metà.",
      "Restano i tre giochi di scacchi — classici, Multigiocatore e SCACCHIO — più il sito dei miei progetti, i disegni di @peppefoxx_drawings e la pagina @foxngames. Tutto il resto è uscito, blog compreso: anche i vecchi post su progetti non più presenti non ci sono più.",
      "Quando un progetto nuovo sarà pronto, entrerà qui e lo racconterò in questo blog. Fino ad allora, quello che vedi è quello che c'è: poco, ma tutto funzionante.",
    ],
  ),
  BlogPost(
    slug: "un-contenuto-al-giorno",
    date: "2026-12-12",
    category: "Progetti",
    title: "@foxngames: un contenuto al giorno",
    excerpt:
        "Sulla pagina Instagram dei progetti pubblico un reel o un post al giorno, con le interfacce vere dei giochi e dei siti. Solo testo e immagini, niente voce parlante.",
    body: [
      "I progetti li racconto anche su Instagram, sulla pagina @foxngames. L'idea è semplice: un reel o un post al giorno, per mostrare cosa sto facendo mentre lo faccio.",
      "Nei contenuti faccio vedere le interfacce vere dei giochi e dei siti, non pubblicità generica: così si capisce subito come funzionano. Niente voce parlante, solo testo e immagini, con una musichetta di sottofondo.",
      "Se vuoi seguire le novità giorno per giorno, la pagina è linkata nella sezione Progetti. E se hai un'idea per un gioco, un'app o un sito, scrivimela dal modulo delle idee: la leggo io.",
    ],
  ),
  BlogPost(
    slug: "hub-non-solo-scacchi",
    date: "2026-12-11",
    category: "Progetti",
    title: "L'hub non è più solo scacchi",
    excerpt:
        "Ho riorganizzato il sito: giochi, progetti e blog hanno ognuno la loro pagina. E la volpe è diventata il simbolo di tutto, non solo il cavallo dorato.",
    body: [
      "Questo spazio è nato per raccogliere le mie scacchiere, ma ormai faccio anche altro: siti web e disegni. Tenerlo solo per gli scacchi non aveva più senso.",
      "Adesso è diviso in sezioni. In Giochi ci sono i tre giochi di scacchi, ognuno con scritto cos'è e come si gioca. In Progetti ci sono il sito dei miei progetti e i disegni. E poi c'è questo blog, dove scrivo cosa sto facendo quando succede davvero.",
      "Anche lo stile è cambiato: il simbolo non è più il cavallo degli scacchi, è la volpe. L'arancione è il colore principale, il blu notte resta, e l'icona sul telefono adesso è lei. Gli scacchi ci sono ancora, ma sono una parte del tutto, non tutto.",
    ],
  ),
  BlogPost(
    slug: "scacchio-abbandona-premove",
    date: "2026-12-10",
    category: "Giochi",
    title: "SCACCHIO 2.0: abbandona partita e pre-move",
    excerpt:
        "Due funzioni nuove in SCACCHIO: puoi abbandonare una partita persa senza aspettare il matto, e impostare la mossa mentre tocca all'avversario.",
    body: [
      "Ieri sera ho aggiunto due cose a SCACCHIO. La prima è il pulsante Abbandona, con conferma: contro il Bot perdi tu, online la resa arriva all'avversario. Se la partita è persa, non serve aspettare il matto.",
      "La seconda è la pre-move. Mentre tocca all'avversario, o al Bot, puoi già impostare la tua mossa: al tuo turno parte da sola. Se nel frattempo la posizione cambia e quella mossa non si può più fare, viene annullata in automatico.",
      "Sono due dettagli piccoli, ma cambiano il ritmo delle partite, soprattutto online. Provale e dimmi se girano bene.",
    ],
  ),
  BlogPost(
    slug: "un-solo-account",
    date: "2026-12-10",
    category: "Giochi",
    title: "Un solo account per i miei giochi online",
    excerpt:
        "SCACCHIO e Scacchi Multigiocatore usano la stessa email e la stessa password. Ti registri una volta e giochi a entrambi.",
    body: [
      "Prima sembrava che servissero due registrazioni, una per gioco. Non è così: SCACCHIO e Scacchi Multigiocatore usano lo stesso account, stessa email e stessa password.",
      "Ti registri una volta sola e poi accedi a entrambi. L'accesso viene ricordato, così non devi reinserire la password ogni volta. In SCACCHIO, nel profilo, vedi anche l'ultimo accesso e quanti ne hai fatti.",
      "Se vuoi solo allenarti, in SCACCHIO puoi entrare come ospite: giochi in locale contro il Bot, senza account. Per le partite online invece l'account serve.",
    ],
  ),
  BlogPost(
    slug: "matita-grafite-fantasy",
    date: "2026-12-10",
    category: "Disegni",
    title: "Matita, grafite e mondi fantasy",
    excerpt:
        "La pagina dei disegni ha una nuova bio e un nuovo post: il gatto sphynx. Solo io e la mia matita.",
    body: [
      "Disegno a mano libera da sempre: matita e grafite su carta, linee espressive, tratteggio e ombreggiature. I soggetti sono quasi sempre anime e fantasy, più qualche personaggio originale che invento io.",
      "Ieri ho sistemato la pagina @peppefoxx_drawings: nuova bio, «Solo io e la mia matita», e l'ultimo post è un gatto sphynx, uno dei disegni che mi sono venuti meglio. Ogni foglio lo firmo a mano.",
      "Mi piacciono i mondi fantasy, Il Signore degli Anelli e Harry Potter su tutti, e si vede anche nei disegni. Se ti va di vederli, la pagina è linkata nella sezione Progetti.",
    ],
  ),
];
