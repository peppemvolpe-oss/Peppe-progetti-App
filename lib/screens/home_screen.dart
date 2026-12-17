import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/blog_posts.dart';
import '../firebase_options.dart';
import '../services/auth_service.dart';
import '../services/idea_email_service.dart';
import '../services/presence_service.dart';
import '../services/progress_service.dart';
import '../services/public_profile_service.dart';
import '../services/social_service.dart';
import '../widgets/fox_worker_animation.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/radio_card.dart';
import 'radio_project_screen.dart';
import '../widgets/online_now_card.dart' show InGameNowLine;
import 'classic_game_screen.dart';
import 'common_area_screen.dart';
import 'multiplayer_game_screen.dart';
import 'scacchio_game_screen.dart';
import '../l10n/app_locale.dart';

const _fox = Color(0xFFC2571B);
const _navy = Color(0xFF232C42);
const _gold = Color(0xFFB97D16);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<GameInvite>>? _inviteSub;
  final Set<String> _shownInvites = {};
  bool _inviteDialogOpen = false;
  final _scrollControllers = List.generate(6, (_) => ScrollController());

  bool _projectsLoading = false;
  bool _commonVisited = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncSocial();
    _authSub = AuthService.instance.userChanges?.listen((_) {
      if (mounted) {
        _syncSocial();
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncSocial();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      PresenceService.instance.stop();
    }
  }

  /// Presenza online e ascolto inviti, solo da loggati.
  /// Se il servizio non è ancora attivo, gli errori si assorbono:
  /// le schermate mostrano un messaggio semplice.
  void _syncSocial() {
    if (AuthService.instance.isSignedIn) {
      PresenceService.instance.start();
      _inviteSub?.cancel();
      _inviteSub = SocialService.instance.watchInvites().listen(
            _onInvites,
            onError: (_) {},
          );
    } else {
      _inviteSub?.cancel();
      _inviteSub = null;
      PresenceService.instance.stop();
    }
  }

  void _onInvites(List<GameInvite> invites) {
    if (!mounted || _inviteDialogOpen) return;
    for (final invite in invites) {
      if (_shownInvites.contains(invite.id)) continue;
      _shownInvites.add(invite.id);
      _showInviteDialog(invite);
      break;
    }
  }

  Future<void> _showInviteDialog(GameInvite invite) async {
    _inviteDialogOpen = true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Invito a giocare')),
        content: Text(
          tr('${invite.fromNickname} ti invita a giocare a '
              '${invite.game.label}. Vuoi entrare nella sua stanza?'),
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Rifiuta')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Accetta')),
          ),
        ],
      ),
    );
    _inviteDialogOpen = false;
    await SocialService.instance.deleteInvite(invite.id);
    if (accepted != true || !mounted) return;
    final Widget screen = switch (invite.game) {
      PresenceGame.classic => ClassicGameScreen(joinRoomCode: invite.roomCode),
      PresenceGame.scacchio =>
        ScacchioGameScreen(joinRoomCode: invite.roomCode),
      PresenceGame.multi =>
        MultiplayerGameScreen(joinRoomCode: invite.roomCode),
      PresenceGame.watch => const CommonAreaScreen(),
    };
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _go(int tab) {
    if (tab == 4) _commonVisited = true;
    final openingProjects = tab == 2 && _tab != 2;
    setState(() => _tab = tab);
    if (openingProjects && !_projectsLoading) {
      _projectsLoading = true;
      withFoxLoading(
        context,
        tr('La volpe sta aprendo i progetti e sistemando gli attrezzi.'),
        () async {},
      ).whenComplete(() => _projectsLoading = false);
    }
  }

  void _handleNavPointer(PointerDownEvent event, double width) {
    final tab = (event.localPosition.dx / (width / 6)).floor().clamp(0, 5);
    if (tab == _tab) _selectTab(tab);
  }

  void _selectTab(int tab) {
    if (tab == _tab) {
      final controller = _scrollControllers[tab];
      if (controller.hasClients && controller.offset > 0) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    _go(tab);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _inviteSub?.cancel();
    for (final controller in _scrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final pages = [
      _HomePage(go: _go, controller: _scrollControllers[0]),
      _GamesPage(controller: _scrollControllers[1]),
      _ProjectsPage(go: _go, controller: _scrollControllers[2]),
      _BlogPage(controller: _scrollControllers[3]),
      _commonVisited
          ? const CommonAreaScreen(embedded: true)
          : const SizedBox.shrink(),
      _IdeaPage(controller: _scrollControllers[5]),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/images/icon-192.png',
                  width: 38, height: 38, fit: BoxFit.cover),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fox\'n Games',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(tr('giochi, app e disegni'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: tr('Temi scacchiera'),
            onPressed: () => Navigator.pushNamed(context, '/temi'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: tr('Impostazioni'),
            onPressed: () => Navigator.pushNamed(context, '/impostazioni'),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: tr('Profilo'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _ProfilePage()),
            ).then((_) => setState(() {})),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: Theme(
        // Etichette a 11: a 360px stanno tutte su una riga.
        data: Theme.of(context).copyWith(
          navigationBarTheme: const NavigationBarThemeData(
            labelTextStyle: WidgetStatePropertyAll(
              TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2),
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) =>
                _handleNavPointer(event, constraints.maxWidth),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined), label: tr('Home')),
                NavigationDestination(
                    icon: Icon(Icons.sports_esports_outlined),
                    label: tr('Giochi')),
                NavigationDestination(
                    icon: Icon(Icons.folder_outlined), label: tr('Progetti')),
                NavigationDestination(
                    icon: Icon(Icons.article_outlined), label: tr('Blog')),
                NavigationDestination(
                    icon: Icon(Icons.groups_outlined),
                    selectedIcon: Icon(Icons.groups),
                    label: tr('Area comune')),
                NavigationDestination(
                  icon: Icon(Icons.lightbulb_outline),
                  selectedIcon: Icon(Icons.lightbulb),
                  label: tr('Proponi idea'),
                  tooltip: tr("Proponi un'idea"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _open(BuildContext context, String url) async {
  final ok =
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Non riesco ad aprire il link.'))),
    );
  }
}

String _fmtDate(String iso) {
  const monthsIt = [
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre'
  ];
  const monthsEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];
  final p = iso.split('-');
  if (p.length != 3) return iso;
  final day = int.parse(p[2]);
  final month = int.parse(p[1]) - 1;
  if (AppLocale.isEnglish) return '${monthsEn[month]} $day, ${p[0]}';
  return '$day ${monthsIt[month]} ${p[0]}';
}

class _Page extends StatelessWidget {
  const _Page({required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: children,
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.sub});
  final String text;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(text),
              style: const TextStyle(
                  fontSize: 30, fontWeight: FontWeight.bold, height: 1.1)),
          if (sub != null) ...[
            const SizedBox(height: 8),
            Text(tr(sub!), style: const TextStyle(fontSize: 16, height: 1.45)),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
      child: Text(tr(text),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.body,
    this.status,
    this.subtitle,
    this.details = const [],
    this.button,
    this.onButton,
    this.icon,
    this.footer,
  });

  final String title;
  final String body;
  final String? status;
  final String? subtitle;
  final List<String> details;
  final String? button;
  final VoidCallback? onButton;
  final IconData? icon;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _fox.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: _fox),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(tr(title),
                              style: const TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.bold)),
                          if (status != null)
                            Chip(
                              label: Text(tr(status!)),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      if (subtitle != null)
                        Text(tr(subtitle!),
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(tr(body), style: const TextStyle(height: 1.45)),
            for (final d in details) ...[
              const SizedBox(height: 6),
              Text(tr(d), style: const TextStyle(height: 1.4)),
            ],
            if (footer != null) ...[
              const SizedBox(height: 8),
              footer!,
            ],
            if (button != null) ...[
              const SizedBox(height: 14),
              FilledButton(onPressed: onButton, child: Text(tr(button!))),
            ],
          ],
        ),
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({required this.go, required this.controller});
  final ValueChanged<int> go;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    final progress = ProgressService.instance;
    return _Page(controller: controller, children: [
      Card(
        color: _navy,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/images/icon-192.png',
                      width: 64, height: 64, fit: BoxFit.cover),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    auth.isSignedIn
                        ? tr('Ciao ${auth.displayName}!')
                        : tr('Ciao!'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                if (auth.isAdmin) Chip(label: Text(tr('Amministratore'))),
              ]),
              const SizedBox(height: 14),
              Text(
                tr('Ciao, sono Peppe. Qui ci sono i miei progetti.'),
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                    height: 1.15),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Faccio giochi, app e disegni a matita. '
                    'Qui li trovi tutti, e nel blog scrivo cosa sto facendo.'),
                style: TextStyle(color: Color(0xFFF3EAD6), height: 1.5),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton(
                    onPressed: () => go(1), child: Text(tr('Vedi i giochi'))),
                OutlinedButton(
                  onPressed: () => go(2),
                  style:
                      OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(tr('Gli altri progetti')),
                ),
                OutlinedButton(
                  onPressed: () => go(3),
                  style:
                      OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(tr('Leggi il blog')),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                tr('La volpe è il mio simbolo.'),
                style: TextStyle(color: Color(0xFFF3EAD6), height: 1.4),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Partite giocate: ${progress.gamesPlayed}  •  Minuti di gioco: ${progress.playMinutes}  •  Tema: ${tr(progress.boardTheme.name)}'),
                style: const TextStyle(color: Color(0xFFF3EAD6)),
              ),
            ],
          ),
        ),
      ),
      _Section(tr('Radio')),
      const RadioCard(),
      _Section(tr('Da dove vuoi partire?')),
      _InfoCard(
        icon: Icons.sports_esports_outlined,
        title: tr('Giochi'),
        body: tr(
            'Gli scacchi classici da giocare qui, gli Scacchi Multigiocatore da 3 a 6 persone e SCACCHIO, la mia variante. Tre giochi di scacchi, ognuno spiegato per bene.'),
        button: tr('Vai ai giochi'),
        onButton: () => go(1),
      ),
      _InfoCard(
        icon: Icons.folder_outlined,
        title: tr('Progetti'),
        body: tr(
            'Il sito dei miei progetti, i miei disegni a matita e le pagine Instagram dove racconto tutto.'),
        button: tr('Vedi i progetti'),
        onButton: () => go(2),
      ),
      _InfoCard(
        icon: Icons.article_outlined,
        title: tr('Blog'),
        body: tr(
            'Aggiornamenti veri, scritti quando succede qualcosa: una funzione nuova, un progetto che parte, un disegno finito.'),
        button: tr('Leggi gli ultimi post'),
        onButton: () => go(3),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Section(tr('Ultimo dal blog')),
          TextButton(onPressed: () => go(3), child: Text(tr('Tutti i post'))),
        ],
      ),
      for (final post in blogPosts.take(2)) _PostCard(post: post),
      const _Section('Peppe'),
      Text(
        tr('Sono Peppe: faccio giochi, app e disegni a matita. '
            'Li trovi qui e su Instagram.'),
        style: TextStyle(height: 1.5),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton(
            onPressed: () => go(5), child: Text(tr("Hai un'idea per me?"))),
        OutlinedButton(
          onPressed: () =>
              _open(context, 'https://www.instagram.com/fox_store_new/'),
          child: Text(tr('Instagram dei progetti')),
        ),
      ]),
      const SizedBox(height: 22),
      const Divider(),
      Wrap(spacing: 14, children: [
        TextButton(
          onPressed: () =>
              _open(context, 'https://www.instagram.com/fox_store_new/'),
          child: const Text('@fox_store_new'),
        ),
        TextButton(
          onPressed: () =>
              _open(context, 'https://www.instagram.com/peppefoxx_drawings/'),
          child: const Text('@peppefoxx_drawings'),
        ),
        TextButton(
          onPressed: () => go(5),
          child: Text(tr("Proponi un'idea")),
        ),
      ]),
    ]);
  }
}

class _GamesPage extends StatelessWidget {
  const _GamesPage({required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return _Page(controller: controller, children: [
      _Title(
        tr('I miei giochi'),
        sub: tr(
            "Tre giochi di scacchi fatti da me, perché da lì sono partito. Per ognuno trovi scritto cos'è, come si gioca e il pulsante per iniziare."),
      ),
      _InfoCard(
        icon: Icons.key_outlined,
        title: tr('Un solo account per SCACCHIO e Scacchi Multigiocatore'),
        body: tr(
            'Non servono due registrazioni. I due giochi online usano lo stesso account: stessa email e stessa password. Ti registri una volta sola e poi accedi a entrambi.'),
      ),
      _InfoCard(
        icon: Icons.grid_on_outlined,
        title: tr('Scacchi classici'),
        status: tr('Giocabile qui'),
        subtitle: tr('Il gioco di sempre, senza uscire da questa pagina'),
        body: tr(
            'Gli scacchi classici con tutte le regole: arrocco, en passant, promozione, scacco e scacco matto. Si gioca in due sullo stesso schermo oppure contro il computer, con tre livelli di difficoltà.'),
        details: [
          tr('Come si gioca: tocca un pezzo, poi la casa di destinazione'),
          tr('Giocatori: 1–2'),
          tr('Account: non serve'),
        ],
        footer: const InGameNowLine(game: PresenceGame.classic),
        button: tr('Vai alla scacchiera'),
        onButton: () => Navigator.pushNamed(context, '/classici'),
      ),
      _InfoCard(
        icon: Icons.groups_outlined,
        title: tr('Scacchi Multigiocatore'),
        status: tr('Online'),
        subtitle: tr('La mia idea: gli scacchi da 3 a 6 giocatori'),
        body: tr(
            'La partita di scacchi come non l\'hai mai giocata: da 3 a 6 giocatori insieme su una scacchiera 12×12, ognuno con il suo esercito, il suo nome e il suo colore.\n\n'
            'Si gioca sullo stesso dispositivo oppure online, con account, stanze a codice e mosse in diretta su tutti gli schermi. Ci sono anche il Bot con 4 livelli di difficoltà, il salvataggio della partita, l\'Istruttore e l\'Analisi.'),
        details: [
          tr('Come si gioca: crea una stanza e condividi il codice con gli amici'),
          tr('Giocatori: 3–6, anche contro il Bot'),
          tr('Account: sì, lo stesso di SCACCHIO'),
        ],
        footer: const InGameNowLine(game: PresenceGame.multi),
        button: tr('Gioca ora'),
        onButton: () => Navigator.pushNamed(context, '/multi'),
      ),
      _InfoCard(
        icon: Icons.swap_horiz,
        title: 'SCACCHIO',
        status: tr('Online'),
        subtitle: tr('La mia variante degli scacchi'),
        body: tr(
            'SCACCHIO è la variante che ho progettato io: gioco, sito, dinamiche e regole sono nati dal lavoro con la community e dalla mia immaginazione.\n\n'
            'Si gioca online con account oppure in allenamento contro il Bot, con abbandona partita e pre-move: imposti la mossa mentre tocca all\'avversario e parte da sola al tuo turno.\n\n'
            'Idea originale di @andrea_antognetti_.'),
        details: [
          tr('Come si gioca: accedi, crea una stanza o entra con un codice'),
          tr('Giocatori: 2, o allenamento contro il Bot a 4 livelli'),
          tr('Account: sì, lo stesso del Multigiocatore'),
        ],
        footer: const InGameNowLine(game: PresenceGame.scacchio),
        button: tr('Gioca ora'),
        onButton: () => Navigator.pushNamed(context, '/scacchio'),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.palette_outlined, color: _gold),
          title: Text(tr('Temi scacchiera')),
          subtitle:
              Text(tr('Scegli i colori. Alcuni temi si sbloccano giocando.')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.pushNamed(context, '/temi'),
        ),
      ),
    ]);
  }
}

class _ProjectsPage extends StatelessWidget {
  const _ProjectsPage({required this.go, required this.controller});
  final ValueChanged<int> go;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return _Page(controller: controller, children: [
      _Title(
        tr('Gli altri progetti'),
        sub: tr(
            'Non solo giochi. Qui trovi il sito dei miei progetti, i miei disegni e le pagine Instagram dove racconto tutto.'),
      ),
      _Section(tr('Siti web')),
      Text(
        tr("Siti fatti da me, dal primo all'ultimo pixel. Se hai un'attività e ti serve un sito, scrivimi dalla pagina delle idee."),
        style: TextStyle(height: 1.45),
      ),
      const SizedBox(height: 12),
      _InfoCard(
        icon: Icons.web_outlined,
        title: tr('Fox\'n Games — il sito'),
        status: tr("Sei nell'app"),
        subtitle: tr('La vetrina da cui scaricare le app'),
        body: tr(
            'Tu sei già nell\'app. Il sito è la vetrina Fox\'n Games: da lì si scarica questa app e, in futuro, anche le prossime.'),
        details: [
          tr('Cosa trovi: le app da scaricare'),
          tr("Extra: si apre fuori dall'app, nel browser"),
        ],
        button: tr('Apri il sito'),
        onButton: () => _open(
            context, 'https://peppemvolpe-oss.github.io/I-miei-progetti/'),
      ),
      OutlinedButton(
          onPressed: () => go(5), child: Text(tr("Proponi un'idea"))),
      _Section(tr('Radio')),
      _InfoCard(
        icon: Icons.radio_outlined,
        title: 'Titoli di Coda',
        status: tr('In onda H24'),
        subtitle: tr('Storie, musica e gente vera'),
        body: tr(
            'La mia radio online da Grotte: musica per lo più strumentale in cinque fasce orarie, podcast La Tana e ascolto anche in auto.'),
        button: tr('Scopri il progetto radio'),
        onButton: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RadioProjectScreen()),
        ),
      ),
      _Section(tr('Disegni')),
      Text(
        tr('Matita, grafite e tanta pazienza. Disegno da sempre, soprattutto personaggi anime e fantasy.\n'
            "L'album tipo: volpe, sphynx e personaggi fantasy. I disegni veri sono sulla pagina Instagram."),
        style: TextStyle(height: 1.45),
      ),
      const SizedBox(height: 12),
      _InfoCard(
        icon: Icons.draw_outlined,
        title: '@peppefoxx_drawings',
        status: tr('Aggiornata'),
        subtitle: tr('Solo io e la mia matita'),
        body: tr(
            'Sulla pagina pubblico i miei disegni a matita e grafite: linee espressive, tratteggio e ombreggiature, soggetti anime e fantasy e personaggi originali.\n\n'
            'Tra gli ultimi c\'è un gatto sphynx che mi è venuto particolarmente bene.\n\n'
            'Ogni disegno è firmato a mano, come si faceva una volta.'),
        details: [
          tr('Cosa trovi: disegni finiti e lavori in corso'),
          tr('Tecnica: matita e grafite su carta'),
        ],
        button: tr('Guarda i disegni'),
        onButton: () =>
            _open(context, 'https://www.instagram.com/peppefoxx_drawings/'),
      ),
      const _Section('Instagram'),
      Text(tr('La pagina dove racconto i progetti giorno per giorno.')),
      const SizedBox(height: 12),
      _InfoCard(
        icon: Icons.photo_camera_outlined,
        title: '@fox_store_new',
        status: tr('Aggiornata'),
        subtitle: tr('La pagina Instagram dei progetti'),
        body: tr(
            'Qui racconto i progetti in video e foto: un reel o un post al giorno, con le interfacce vere dei giochi e dei siti, così si capisce subito come funzionano.\n\n'
            'Niente voce parlante, solo testo e immagini, con una musichetta di sottofondo.'),
        details: [
          tr('Cosa trovi: novità sui giochi, i siti e i disegni'),
          tr('Ritmo: un contenuto al giorno'),
        ],
        button: tr('Segui la pagina'),
        onButton: () =>
            _open(context, 'https://www.instagram.com/fox_store_new/'),
      ),
    ]);
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});
  final BlogPost post;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => _ArticlePage(post: post)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 8, children: [
                Chip(
                    label: Text(tr(post.category)),
                    visualDensity: VisualDensity.compact),
                Chip(
                    label: Text(_fmtDate(post.date)),
                    visualDensity: VisualDensity.compact),
              ]),
              const SizedBox(height: 10),
              Text(tr(post.title),
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(tr(post.excerpt), style: const TextStyle(height: 1.45)),
              const SizedBox(height: 8),
              Text(tr('Leggi il post'),
                  style: TextStyle(color: _fox, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlogPage extends StatefulWidget {
  const _BlogPage({required this.controller});
  final ScrollController controller;

  @override
  State<_BlogPage> createState() => _BlogPageState();
}

class _BlogPageState extends State<_BlogPage> {
  String _filter = 'Tutti';

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final cats = <String>['Tutti'];
    for (final p in blogPosts) {
      if (!cats.contains(p.category)) cats.add(p.category);
    }
    final posts = _filter == 'Tutti'
        ? blogPosts
        : blogPosts.where((p) => p.category == _filter).toList();
    return _Page(controller: widget.controller, children: [
      _Title(
        tr('Il mio blog'),
        sub: tr(
            'Qui scrivo cosa sto facendo, quando succede davvero: una funzione nuova in un gioco, un progetto che parte, un disegno finito. Niente post di riempimento.'),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final c in cats)
            ChoiceChip(
              label: Text(tr(c)),
              selected: _filter == c,
              onSelected: (_) => setState(() => _filter = c),
            ),
        ],
      ),
      const SizedBox(height: 16),
      for (final post in posts) _PostCard(post: post),
    ]);
  }
}

class _ArticlePage extends StatelessWidget {
  const _ArticlePage({required this.post});
  final BlogPost post;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Blog'))),
      body: _Page(children: [
        Wrap(spacing: 8, children: [
          Chip(label: Text(tr(post.category))),
          Chip(label: Text(_fmtDate(post.date))),
        ]),
        const SizedBox(height: 14),
        Text(tr(post.title),
            style: const TextStyle(
                fontSize: 28, fontWeight: FontWeight.bold, height: 1.15)),
        const SizedBox(height: 16),
        for (final p in post.body) ...[
          Text(tr(p), style: const TextStyle(fontSize: 16, height: 1.55)),
          const SizedBox(height: 14),
        ],
      ]),
    );
  }
}

class _IdeaPage extends StatefulWidget {
  const _IdeaPage({required this.controller});
  final ScrollController controller;

  @override
  State<_IdeaPage> createState() => _IdeaPageState();
}

class _IdeaPageState extends State<_IdeaPage> {
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _titolo = TextEditingController();
  final _descrizione = TextEditingController();
  String _tipo = tr('App');
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    _titolo.dispose();
    _descrizione.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final nome = _nome.text.trim();
    final titolo = _titolo.text.trim();
    final descrizione = _descrizione.text.trim();
    if (nome.isEmpty || titolo.isEmpty || descrizione.isEmpty) {
      setState(
          () => _message = 'Compila nome, titolo e descrizione, poi riprova.');
      return;
    }
    if (!AppFirebaseOptions.configured) {
      setState(() => _message =
          'Connessione non disponibile: riprova tra poco, oppure scrivimi su Instagram.');
      return;
    }
    setState(() {
      _busy = true;
      _message = 'Invio in corso…';
    });
    try {
      await FirebaseDatabase.instance.ref('idee-hub').push().set({
        'nome': nome,
        'email': _email.text.trim(),
        'tipo': _tipo,
        'titolo': titolo,
        'descrizione': descrizione,
        'quando': DateTime.now().toUtc().toIso8601String(),
        'ts': ServerValue.timestamp,
        'uid': FirebaseAuth.instance.currentUser?.uid ?? '',
      });
      // Copia via mail a Peppe, best-effort: l'idea è già salvata.
      unawaited(IdeaEmailService.sendCopy(
        nome: nome,
        email: _email.text.trim(),
        tipo: _tipo,
        titolo: titolo,
        descrizione: descrizione,
      ));
      _nome.clear();
      _email.clear();
      _titolo.clear();
      _descrizione.clear();
      if (mounted) {
        setState(() =>
            _message = 'Idea inviata, grazie $nome! La leggo appena posso.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message =
            "Non sono riuscito a inviare l'idea: controlla la connessione e riprova, oppure scrivimi su Instagram.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    return _Page(controller: widget.controller, children: [
      _Title(
        tr("Hai un'idea da propormi?"),
        sub: tr(
            "Un'app, un gioco o un sito web che vorresti vedere realizzato? Raccontamelo qui sotto: l'idea mi arriva subito e la leggo appena posso."),
      ),
      _Section(tr("Scrivimi la tua idea")),
      Text(tr(
          'Compila il modulo e premi Invia. Se lasci la tua email, ti rispondo.')),
      const SizedBox(height: 16),
      TextField(
        controller: _nome,
        maxLength: 80,
        decoration: InputDecoration(
            labelText: tr('Il tuo nome'), border: OutlineInputBorder()),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _email,
        maxLength: 120,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
            labelText: tr('La tua email (se vuoi una risposta)'),
            border: OutlineInputBorder()),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _tipo,
        decoration: InputDecoration(
            labelText: tr("Che tipo di idea è?"), border: OutlineInputBorder()),
        items: [
          DropdownMenuItem(value: 'App', child: Text(tr('App'))),
          DropdownMenuItem(value: 'Gioco', child: Text(tr('Gioco'))),
          DropdownMenuItem(value: 'Sito web', child: Text(tr('Sito web'))),
          DropdownMenuItem(value: 'Altro', child: Text(tr('Altro'))),
        ],
        onChanged: (v) => setState(() => _tipo = v ?? tr('App')),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _titolo,
        maxLength: 120,
        decoration: InputDecoration(
            labelText: tr("Titolo dell'idea"), border: OutlineInputBorder()),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _descrizione,
        maxLength: 2000,
        minLines: 5,
        maxLines: 9,
        decoration: InputDecoration(
            labelText: tr("Raccontami l'idea"),
            alignLabelWithHint: true,
            border: OutlineInputBorder()),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _busy ? null : _send,
        child: Text(_busy ? tr('Invio in corso…') : tr('Invia la mia idea')),
      ),
      if (_message != null) ...[
        const SizedBox(height: 12),
        Text(tr(_message!), style: const TextStyle(height: 1.4)),
      ],
      const SizedBox(height: 12),
      Text(
        tr("Nome, titolo e descrizione sono obbligatori. L'email serve solo se vuoi che ti risponda. L'idea resta privata: la leggo solo io, non viene pubblicata. Dettagli in Impostazioni, Informativa privacy."),
        style: TextStyle(height: 1.45),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        OutlinedButton(
          onPressed: () =>
              _open(context, 'https://www.instagram.com/fox_store_new/'),
          child: Text(tr('Scrivimi su Instagram')),
        ),
      ]),
      _Section(tr('Accesso amministratore — solo peppe')),
      if (auth.isAdmin)
        const _AdminIdeas()
      else ...[
        Text(tr('Solo peppe può entrare qui e vedere le idee ricevute.')),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.pushNamed(context, '/accedi')
              .then((_) => setState(() {})),
          child: Text(tr('Accedi')),
        ),
      ],
    ]);
  }
}

class _AdminIdeas extends StatelessWidget {
  const _AdminIdeas();

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('idee-hub').onValue,
      builder: (context, snap) {
        if (snap.hasError) {
          return FoxWorkerAnimation(
            error: true,
            message: tr(
                'Non riesco a leggere le idee. La volpe è già al lavoro: riprova tra poco.'),
          );
        }
        if (!snap.hasData) {
          return FoxWorkerAnimation(
            message: tr(
                'Carico le idee: la volpe sta aprendo la cassetta degli attrezzi.'),
          );
        }
        final value = snap.data!.snapshot.value;
        if (value is! Map || value.isEmpty) {
          return Text(tr('Nessuna idea ricevuta per ora.'));
        }
        final entries = value.entries.toList()
          ..sort((a, b) {
            final ta = (a.value as Map?)?['ts'] as num? ?? 0;
            final tb = (b.value as Map?)?['ts'] as num? ?? 0;
            return tb.compareTo(ta);
          });
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Idee ricevute'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            for (final e in entries)
              Builder(builder: (context) {
                final it = Map<String, dynamic>.from(e.value as Map);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${tr((it['tipo'] ?? 'Idea').toString())} · ${it['nome'] ?? ''}${(it['email'] ?? '').toString().isEmpty ? '' : ' · ${it['email']}'}'),
                        const SizedBox(height: 6),
                        Text('${it['titolo'] ?? ''}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text('${it['descrizione'] ?? ''}'),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => FirebaseDatabase.instance
                                .ref('idee-hub')
                                .child('${e.key}')
                                .remove(),
                            child: Text(tr('Elimina')),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage();

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  PublicProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (!AuthService.instance.isSignedIn) return;
    final profile = await PublicProfileService.instance.loadMine();
    if (!mounted) return;
    setState(() => _profile = profile);
    PresenceService.instance.setMyProfile(profile);
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    final progress = ProgressService.instance;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Profilo'))),
      body: _Page(children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  ProfileAvatar(profile: _profile, radius: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      auth.isSignedIn ? auth.displayName : tr('Ospite'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (auth.isAdmin) Chip(label: Text(tr('Amministratore'))),
                ]),
                if (auth.isSignedIn && auth.email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(auth.email),
                ],
                if ((_profile?.status ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(_profile!.status,
                      style: const TextStyle(fontStyle: FontStyle.italic)),
                ],
                if (_profile != null &&
                    _profile!.favoriteGame != FavoriteGame.none) ...[
                  const SizedBox(height: 6),
                  Text(tr('Gioco preferito: ${_profile!.favoriteGame.label}')),
                ],
                const SizedBox(height: 12),
                Text(tr('Partite giocate: ${progress.gamesPlayed}')),
                Text(tr('Partite vinte: ${progress.gamesWon}')),
                Text(tr('Minuti di gioco: ${progress.playMinutes}')),
                Text(tr('Scacchi classici: ${progress.classicGames}')),
                Text(tr('SCACCHIO: ${progress.scacchioGames}')),
                Text(tr('Multigiocatore: ${progress.multiGames}')),
              ],
            ),
          ),
        ),
        if (auth.isSignedIn) ...[
          const SizedBox(height: 12),
          _NicknameEditor(onSaved: () {
            setState(() {});
            _loadProfile();
          }),
          const SizedBox(height: 12),
          if (_profile == null)
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(tr('Sto caricando il profilo…')),
              ),
            )
          else
            _ProfileCustomizer(
              profile: _profile!,
              onSaved: (saved) {
                setState(() => _profile = saved);
                PresenceService.instance.setMyProfile(saved);
              },
            ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => Navigator.pushNamed(context, '/accedi')
              .then((_) => setState(() {})),
          child: Text(auth.isSignedIn
              ? tr('Gestisci account: password ed eliminazione')
              : tr('Accedi')),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(tr('Temi scacchiera')),
            subtitle:
                Text(tr('Scegli i colori. Alcuni temi si sbloccano giocando.')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/temi'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: Text(tr('Impostazioni')),
            subtitle: Text(tr('Tema chiaro/scuro, statistiche, cloud.')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/impostazioni'),
          ),
        ),
      ]),
    );
  }
}

class _NicknameEditor extends StatefulWidget {
  const _NicknameEditor({required this.onSaved});
  final VoidCallback onSaved;

  @override
  State<_NicknameEditor> createState() => _NicknameEditorState();
}

class _NicknameEditorState extends State<_NicknameEditor> {
  late final TextEditingController _controller;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: AuthService.instance.displayName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await AuthService.instance.updateNickname(_controller.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error ?? 'Nickname aggiornato.';
    });
    if (error == null) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Il tuo nickname'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                  labelText: tr('Nickname'), border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? tr('Attendi...') : tr('Salva nickname')),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(tr(_message!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Personalizzazione profilo: foto da galleria o avatar
/// predefinito, colore, stato breve e gioco preferito.
/// Foto, stato e gioco preferito li vedono gli utenti loggati;
/// l'email mai.
class _ProfileCustomizer extends StatefulWidget {
  const _ProfileCustomizer({required this.profile, required this.onSaved});
  final PublicProfile profile;
  final ValueChanged<PublicProfile> onSaved;

  @override
  State<_ProfileCustomizer> createState() => _ProfileCustomizerState();
}

class _ProfileCustomizerState extends State<_ProfileCustomizer> {
  late PublicProfile _draft;
  late final TextEditingController _statusController;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.profile;
    _statusController = TextEditingController(text: _draft.status);
  }

  @override
  void dispose() {
    _statusController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 70,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final encoded = base64Encode(bytes);
      if (!mounted) return;
      if (!ProfileLimits.avatarFits(encoded)) {
        setState(
            () => _message = 'Foto troppo grande anche dopo la compressione: '
                'provane una più semplice o ritagliata.');
        return;
      }
      setState(() {
        _draft = _draft.copyWith(avatarBase64: encoded);
        _message = 'Foto pronta: tocca Salva profilo per pubblicarla.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _message =
          'Non riesco ad aprire la galleria: controlla i permessi foto.');
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final toSave = _draft.copyWith(
      nickname: AuthService.instance.displayName,
      status: ProfileLimits.cleanStatus(_statusController.text),
    );
    final ok = await PublicProfileService.instance.saveMine(toSave);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = ok
          ? 'Profilo salvato: gli altri utenti loggati lo vedono così.'
          : 'Profilo non salvato: servizio non disponibile, riprova tra poco.';
      if (ok) _draft = toSave;
    });
    if (ok) widget.onSaved(toSave);
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Personalizza il profilo'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              tr('Foto, stato e gioco preferito li vedono gli altri '
                  'utenti loggati. La tua email non viene mai mostrata.'),
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(children: [
              ProfileAvatar(profile: _draft, radius: 34),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(tr('Foto da galleria')),
                  ),
                  if (_draft.hasPhoto)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _draft = _draft.copyWith(clearPhoto: true);
                                _message = 'Foto rimossa: tocca Salva profilo.';
                              }),
                      child: Text(tr('Rimuovi foto')),
                    ),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            Text(tr('Oppure un avatar predefinito')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in profileAvatarPresets)
                  ChoiceChip(
                    avatar: Icon(preset.icon, size: 18),
                    label: Text(tr(preset.label)),
                    selected: !_draft.hasPhoto && _draft.avatarId == preset.id,
                    onSelected: (_) => setState(() {
                      _draft = _draft.copyWith(
                          avatarId: preset.id, clearPhoto: true);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(tr('Colore profilo')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final option in profileColors)
                  Tooltip(
                    message: tr(option.label),
                    child: InkWell(
                      onTap: () => setState(
                          () => _draft = _draft.copyWith(colorId: option.id)),
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: option.color,
                        child: _draft.colorId == option.id
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _statusController,
              maxLength: ProfileLimits.maxStatusLength,
              decoration: InputDecoration(
                labelText: tr('Stato / bio breve'),
                hintText: tr('Es. Cerco sfidanti a SCACCHIO'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<FavoriteGame>(
              initialValue: _draft.favoriteGame,
              decoration: InputDecoration(
                labelText: tr('Gioco preferito'),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final game in FavoriteGame.values)
                  DropdownMenuItem(value: game, child: Text(tr(game.label))),
              ],
              onChanged: (game) {
                if (game == null) return;
                setState(() => _draft = _draft.copyWith(favoriteGame: game));
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? tr('Attendi...') : tr('Salva profilo')),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(tr(_message!), style: const TextStyle(height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}
