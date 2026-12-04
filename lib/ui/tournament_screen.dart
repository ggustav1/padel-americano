import 'package:material_ui/material_ui.dart';

import '../tournament_controller.dart';
import 'common.dart';
import 'leaderboard_view.dart';
import 'round_view.dart';

enum _MenuAction {
  points,
  rename,
  startFinals,
  cancelFinals,
  finish,
  resume,
  newTournament,
}

class TournamentScreen extends StatefulWidget {
  const TournamentScreen({super.key, required this.controller});

  final TournamentController controller;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  int _tab = 0;

  /// Round being viewed; null follows the latest round.
  int? _viewedRound;

  TournamentController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (_c.tournament!.finished) _tab = 1;
  }

  Future<void> _onMenu(_MenuAction action) async {
    switch (action) {
      case _MenuAction.points:
        await _changePoints();
      case _MenuAction.rename:
        await _renamePlayers();
      case _MenuAction.startFinals:
        await _startFinals();
      case _MenuAction.cancelFinals:
        final ok = await confirm(
          context,
          title: 'Cancel the finals?',
          message:
              'This deletes the finals matches and their scores and returns '
              'to the normal rounds. The leaderboard is not affected.',
          action: 'Cancel finals',
          destructive: true,
        );
        if (ok) {
          _c.cancelPlayoffs();
          setState(() => _viewedRound = null);
        }
      case _MenuAction.finish:
        await _finish();
      case _MenuAction.resume:
        _c.setFinished(false);
        setState(() {
          _tab = 0;
          _viewedRound = null;
        });
      case _MenuAction.newTournament:
        await _newTournament();
    }
  }

  Future<void> _newTournament() async {
    final ok = await confirm(
      context,
      title: 'Start a new tournament?',
      message:
          'This deletes the current tournament and all its scores. '
          'The player names are kept for the next setup.',
      action: 'Delete and start new',
      destructive: true,
    );
    if (ok) _c.reset();
  }

  Future<void> _startFinals() async {
    final t = _c.tournament!;
    final n = t.players.length;
    final sitOut = n % 4;
    final dropsRound = !t.rounds.last.isComplete;
    final ok = await confirm(
      context,
      title: 'Start the finals?',
      message:
          'Teams are made from the current leaderboard: 1st + 2nd, '
          '3rd + 4th and so on. '
          '${n >= 8 ? 'Semifinals are played first, then finals. ' : ''}'
          '${sitOut > 0 ? 'The bottom $sitOut on the leaderboard '
                    '${sitOut == 1 ? 'sits' : 'sit'} out. ' : ''}'
          '${dropsRound ? 'The current round has no scores and will be '
                    'removed. ' : ''}'
          'No more normal rounds can be played unless you cancel the finals.',
      action: 'Start finals',
    );
    if (ok) {
      _c.startPlayoffs();
      setState(() => _viewedRound = null);
    }
  }

  Future<void> _finish() async {
    final t = _c.tournament!;
    if (_c.playoffsComplete) {
      _c.setFinished(true);
      setState(() => _tab = 1);
      return;
    }
    final String detail;
    if (t.playoffs != null) {
      detail =
          ' The finals are not completed, so there will be no final '
          'placement.';
    } else if (!t.rounds.last.isComplete) {
      detail = ' Matches without a score in the current round will not count.';
    } else {
      detail = '';
    }
    final ok = await confirm(
      context,
      title: 'Finish tournament?',
      message:
          'The leaderboard becomes final. You can resume later if you '
          'want to keep playing.$detail',
      action: 'Finish',
    );
    if (ok) {
      _c.setFinished(true);
      setState(() => _tab = 1);
    }
  }

  Future<void> _changePoints() async {
    final t = _c.tournament!;
    var value = t.pointsPerRound;
    final currentUntouched = !t.allRounds.last.hasAnyScore;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Points per round'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PointsSelector(
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
              const SizedBox(height: 16),
              Text(
                currentUntouched
                    ? 'Applies from the current round (no scores entered yet).'
                    : 'Applies from the next round. Rounds already being '
                          'scored keep their total.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('points-save'),
              onPressed: () => Navigator.pop(context, value),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (picked != null && picked != t.pointsPerRound) {
      _c.setPointsPerRound(picked);
    }
  }

  Future<void> _renamePlayers() async {
    final t = _c.tournament!;
    final fields = {
      for (final p in t.players) p.id: TextEditingController(text: p.name),
    };
    String? error;
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Rename players'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final p in t.players)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        key: Key('rename-${p.id}'),
                        controller: fields[p.id],
                        maxLength: 24,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(counterText: ''),
                      ),
                    ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('rename-save'),
              onPressed: () {
                final names = [
                  for (final c in fields.values) c.text.trim().toLowerCase(),
                ];
                if (names.any((n) => n.isEmpty)) {
                  setState(() => error = 'Names cannot be empty');
                } else if (names.toSet().length != names.length) {
                  setState(() => error = 'Names must be unique');
                } else {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (save == true) {
      for (final p in [...t.players]) {
        final name = fields[p.id]!.text.trim();
        if (name != p.name) _c.renamePlayer(p.id, name);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _c.tournament!;
    final latest = t.allRounds.length - 1;
    final viewed = (_viewedRound ?? latest).clamp(0, latest);

    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? t.format.label : 'Leaderboard'),
        actions: [
          PopupMenuButton<_MenuAction>(
            key: const Key('menu'),
            onSelected: _onMenu,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _MenuAction.points,
                child: ListTile(
                  leading: Icon(Icons.scoreboard_outlined),
                  title: Text('Points per round'),
                ),
              ),
              const PopupMenuItem(
                value: _MenuAction.rename,
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Rename players'),
                ),
              ),
              if (t.finished)
                const PopupMenuItem(
                  value: _MenuAction.resume,
                  child: ListTile(
                    leading: Icon(Icons.play_arrow_outlined),
                    title: Text('Resume tournament'),
                  ),
                )
              else ...[
                if (_c.canStartPlayoffs)
                  const PopupMenuItem(
                    value: _MenuAction.startFinals,
                    child: ListTile(
                      leading: Icon(Icons.emoji_events_outlined),
                      title: Text('Start finals'),
                    ),
                  ),
                if (t.playoffs != null)
                  const PopupMenuItem(
                    value: _MenuAction.cancelFinals,
                    child: ListTile(
                      leading: Icon(Icons.undo),
                      title: Text('Cancel finals'),
                    ),
                  ),
                const PopupMenuItem(
                  value: _MenuAction.finish,
                  child: ListTile(
                    leading: Icon(Icons.flag_outlined),
                    title: Text('Finish tournament'),
                  ),
                ),
              ],
              const PopupMenuItem(
                value: _MenuAction.newTournament,
                child: ListTile(
                  leading: Icon(Icons.restart_alt),
                  title: Text('New tournament'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: CenteredBody(
          child: _tab == 0
              ? RoundView(
                  controller: _c,
                  roundIndex: viewed,
                  onSelectRound: (i) => setState(
                    () => _viewedRound =
                        i == _c.tournament!.allRounds.length - 1 ? null : i,
                  ),
                  onNextRound: () {
                    _c.startNextRound();
                    setState(() => _viewedRound = null);
                  },
                  onStartFinals: _startFinals,
                  onAdvanceFinals: () {
                    _c.advancePlayoffs();
                    setState(() => _viewedRound = null);
                  },
                  onFinish: _finish,
                )
              : LeaderboardView(
                  controller: _c,
                  onNewTournament: _newTournament,
                ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            key: Key('tab-rounds'),
            icon: Icon(Icons.sports_tennis),
            label: 'Rounds',
          ),
          NavigationDestination(
            key: Key('tab-leaderboard'),
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: 'Leaderboard',
          ),
        ],
      ),
    );
  }
}
