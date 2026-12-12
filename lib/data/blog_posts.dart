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
    slug: "me-tube-nell-hub",
    date: "2026-12-12",
    category: "Progetti",
    title: "Me-tube è arrivato nell'hub: provalo",
    excerpt: "Da oggi nella pagina Progetti c'è anche Me-tube, il mio lettore di video senza distrazioni. L'ho messo qui perché voglio che la gente inizi a vederlo e a usarlo.",
    body: [
      "Oggi ho aggiunto Me-tube alla pagina Progetti. È il mio lettore di video: incolli il link di un video di YouTube e lo guardi in una pagina pulita, senza distrazioni intorno. Niente consigli a lato, niente commenti, solo il video.",
      "Dentro ci sono i preferiti, la coda «Guarda dopo» e la cronologia con le anteprime, così ritrovi subito quello che hai guardato. Ci sono anche la modalità cinema e il mini player, il tema chiaro e scuro, e si può installare sul telefono come un'app.",
      "Finora Me-tube stava per conto suo e lo conoscevo solo io. Adesso è qui, in mezzo agli altri progetti: aprilo dalla pagina Progetti, incolla un link e dimmi come ti trovi.",
    ],
  ),
  BlogPost(
    slug: "solo-progetti-pronti",
    date: "2026-12-12",
    category: "Progetti",
    title: "Solo progetti pronti da usare",
    excerpt: "Ho fatto pulizia nell'hub: restano i tre giochi di scacchi, Me-tube, questo sito, i disegni e la pagina Instagram. Solo cose finite, che puoi aprire e provare subito.",
    body: [
      "Oggi ho riordinato l'hub. Voglio che qui dentro ci sia solo quello che è pronto davvero: cose finite, che puoi aprire e usare subito, senza pagine «in costruzione» e senza progetti a metà.",
      "Restano i tre giochi di scacchi — classici, Multigiocatore e SCACCHIO — più Me-tube, questo sito, i disegni di @peppefoxx_drawings e la pagina @progetti.di.peppe. Tutto il resto è uscito, blog compreso: anche i vecchi post su progetti non più presenti non ci sono più.",
      "Quando un progetto nuovo sarà pronto, entrerà qui e lo racconterò in questo blog. Fino ad allora, quello che vedi è quello che c'è: poco, ma tutto funzionante.",
    ],
  ),
  BlogPost(
    slug: "un-contenuto-al-giorno",
    date: "2026-12-12",
    category: "Progetti",
    title: "@progetti.di.peppe: un contenuto al giorno",
    excerpt: "Sulla pagina Instagram dei progetti pubblico un reel o un post al giorno, con le interfacce vere dei giochi e dei siti. Solo testo e immagini, niente voce parlante.",
    body: [
      "I progetti li racconto anche su Instagram, sulla pagina @progetti.di.peppe. L'idea è semplice: un reel o un post al giorno, per mostrare cosa sto facendo mentre lo faccio.",
      "Nei contenuti faccio vedere le interfacce vere dei giochi e dei siti, non pubblicità generica: così si capisce subito come funzionano. Niente voce parlante, solo testo e immagini, con una musichetta di sottofondo.",
      "Se vuoi seguire le novità giorno per giorno, la pagina è linkata nella sezione Progetti. E se hai un'idea per un gioco, un'app o un sito, scrivimela dal modulo delle idee: la leggo io.",
    ],
  ),
  BlogPost(
    slug: "hub-non-solo-scacchi",
    date: "2026-12-11",
    category: "Progetti",
    title: "L'hub non è più solo scacchi",
    excerpt: "Ho riorganizzato il sito: giochi, progetti e blog hanno ognuno la loro pagina. E la volpe è diventata il simbolo di tutto, non solo il cavallo dorato.",
    body: [
      "Questo sito è nato per raccogliere le mie scacchiere, ma ormai faccio anche altro: siti web, disegni e Me-tube. Tenerlo solo per gli scacchi non aveva più senso.",
      "Adesso è diviso in pagine. In Giochi ci sono i tre giochi di scacchi, ognuno con scritto cos'è e come si gioca. In Progetti ci sono Me-tube, questo sito e i disegni. E poi c'è questo blog, dove scrivo cosa sto facendo quando succede davvero.",
      "Anche lo stile è cambiato: il simbolo non è più il cavallo degli scacchi, è la volpe. L'arancione è il colore principale, il blu notte resta, e l'icona sul telefono adesso è lei. Gli scacchi ci sono ancora, ma sono una parte del tutto, non tutto.",
    ],
  ),
  BlogPost(
    slug: "scacchio-abbandona-premove",
    date: "2026-12-10",
    category: "Giochi",
    title: "SCACCHIO 2.0: abbandona partita e pre-move",
    excerpt: "Due funzioni nuove in SCACCHIO: puoi abbandonare una partita persa senza aspettare il matto, e impostare la mossa mentre tocca all'avversario.",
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
    excerpt: "SCACCHIO e Scacchi Multigiocatore usano la stessa email e la stessa password. Ti registri una volta e giochi a entrambi.",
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
    excerpt: "La pagina dei disegni ha una nuova bio e un nuovo post: il gatto sphynx. Solo io e la mia matita.",
    body: [
      "Disegno a mano libera da sempre: matita e grafite su carta, linee espressive, tratteggio e ombreggiature. I soggetti sono quasi sempre anime e fantasy, più qualche personaggio originale che invento io.",
      "Ieri ho sistemato la pagina @peppefoxx_drawings: nuova bio, «Solo io e la mia matita», e l'ultimo post è un gatto sphynx, uno dei disegni che mi sono venuti meglio. Ogni foglio lo firmo a mano.",
      "Mi piacciono i mondi fantasy, Il Signore degli Anelli e Harry Potter su tutti, e si vede anche nei disegni. Se ti va di vederli, la pagina è linkata nella sezione Progetti.",
    ],
  ),
];
