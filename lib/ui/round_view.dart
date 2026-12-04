import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../tournament_controller.dart';

/// One round: courts with score entry, who rests, and the next-round action.
class RoundView extends StatelessWidget {
  const RoundView({
    super.key,
    required this.controller,
    required this.roundIndex,
    required this.onSelectRound,
    required this.onNextRound,
    required this.onStartFinals,
    required this.onAdvanceFinals,
    required this.onFinish,
  });

  final TournamentController controller;

  /// Index into [Tournament.allRounds].
  final int roundIndex;
  final ValueChanged<int> onSelectRound;
  final VoidCallback onNextRound;
  final VoidCallback onStartFinals;
  final VoidCallback onAdvanceFinals;
  final VoidCallback onFinish;

  static const int _clear = -1;

  Future<void> _editScore(
    BuildContext context,
    Tournament t,
    int matchIndex,
    bool forTeamA,
  ) async {
    final round = t.allRounds[roundIndex];
    final match = round.matches[matchIndex];
    String names(List<int> ids) =>
        ids.map((id) => t.playerById(id).name).join(' & ');
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ScoreSheet(
        team: names(forTeamA ? match.teamA : match.teamB),
        otherTeam: names(forTeamA ? match.teamB : match.teamA),
        total: round.pointsTotal,
        current: forTeamA ? match.scoreA : match.scoreB,
        allowDraw: !controller.isPlayoffRound(roundIndex),
      ),
    );
    if (picked == null) return;
    if (picked == _clear) {
      controller.clearScore(roundIndex, matchIndex);
    } else {
      controller.setScore(
        roundIndex,
        matchIndex,
        forTeamA ? picked : round.pointsTotal - picked,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = controller.tournament!;
    final round = t.allRounds[roundIndex];
    final latest = t.allRounds.length - 1;
    final isLatest = roundIndex == latest;
    final isPlayoff = controller.isPlayoffRound(roundIndex);
    final stats = controller.pairStats!;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: Row(
            children: [
              IconButton(
                key: const Key('prev-round'),
                tooltip: 'Previous round',
                onPressed: roundIndex > 0
                    ? () => onSelectRound(roundIndex - 1)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      round.title ?? 'Round ${round.number}',
                      key: const Key('round-title'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Playing to ${round.pointsTotal} points',
                      key: const Key('round-subtitle'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('next-round-nav'),
                tooltip: 'Later round',
                onPressed: isLatest
                    ? null
                    : () => onSelectRound(roundIndex + 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              for (var i = 0; i < round.matches.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CourtCard(
                    tournament: t,
                    roundIndex: roundIndex,
                    matchIndex: i,
                    onEdit: (forTeamA) => _editScore(context, t, i, forTeamA),
                  ),
                ),
              if (round.resting.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        isPlayoff ? 'Not playing' : 'Resting',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      for (final id in round.resting)
                        Chip(
                          avatar: const Icon(Icons.chair_outlined, size: 18),
                          label: Text(t.playerById(id).name),
                        ),
                    ],
                  ),
                ),
              if (!isPlayoff && t.format == TournamentFormat.americano)
                _CoverageNote(
                  partnered: stats.partneredPairs,
                  total: stats.totalPairs,
                ),
              if (!isPlayoff && t.format == TournamentFormat.mexicano)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.leaderboard_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          round.number == 1
                              ? 'The first round is drawn at random. After '
                                    'that, courts follow the leaderboard.'
                              : 'Courts follow the leaderboard: on each '
                                    'court the highest and lowest ranked '
                                    'play the two in between.',
                          key: const Key('mexicano-note'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _BottomAction(
            controller: controller,
            isLatest: isLatest,
            onNextRound: onNextRound,
            onStartFinals: onStartFinals,
            onAdvanceFinals: onAdvanceFinals,
            onFinish: onFinish,
            onGoToLatest: () => onSelectRound(latest),
          ),
        ),
      ],
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.controller,
    required this.isLatest,
    required this.onNextRound,
    required this.onStartFinals,
    required this.onAdvanceFinals,
    required this.onFinish,
    required this.onGoToLatest,
  });

  final TournamentController controller;
  final bool isLatest;
  final VoidCallback onNextRound;
  final VoidCallback onStartFinals;
  final VoidCallback onAdvanceFinals;
  final VoidCallback onFinish;
  final VoidCallback onGoToLatest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = controller.tournament!;
    if (!isLatest) {
      return FilledButton.tonal(
        key: const Key('go-to-latest'),
        onPressed: onGoToLatest,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        child: const Text('Back to current round'),
      );
    }
    if (t.finished) {
      return Text(
        'Tournament finished. Resume it from the menu to keep playing.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    final playoffs = t.playoffs;
    if (playoffs != null) {
      final current = playoffs.rounds.last;
      final hasNextStage =
          playoffs.rounds.length == 1 && current.title == 'Semifinals';
      if (hasNextStage) {
        final ready = controller.canAdvancePlayoffs;
        return FilledButton.icon(
          key: const Key('advance-finals'),
          onPressed: ready ? onAdvanceFinals : null,
          icon: const Icon(Icons.arrow_forward),
          label: Text(ready ? 'Go to finals' : 'Enter all scores to continue'),
        );
      }
      final done = controller.playoffsComplete;
      return FilledButton.icon(
        key: const Key('finish-tournament'),
        onPressed: done ? onFinish : null,
        icon: const Icon(Icons.emoji_events_outlined),
        label: Text(done ? 'Finish tournament' : 'Enter all scores to finish'),
      );
    }

    final canStartNext = controller.canStartNextRound;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          key: const Key('next-round'),
          onPressed: canStartNext ? onNextRound : null,
          icon: const Icon(Icons.arrow_forward),
          label: Text(
            canStartNext ? 'Next round' : 'Enter all scores to continue',
          ),
        ),
        if (controller.canStartPlayoffs)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              key: const Key('start-finals'),
              onPressed: onStartFinals,
              icon: const Icon(Icons.emoji_events_outlined),
              label: const Text('Start finals instead'),
            ),
          ),
      ],
    );
  }
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({
    required this.tournament,
    required this.roundIndex,
    required this.matchIndex,
    required this.onEdit,
  });

  final Tournament tournament;
  final int roundIndex;
  final int matchIndex;
  final ValueChanged<bool> onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final match = tournament.allRounds[roundIndex].matches[matchIndex];
    final a = match.scoreA, b = match.scoreB;
    final aWins = a != null && b != null && a > b;
    final bWins = a != null && b != null && b > a;

    Widget team(List<int> ids, bool winner, CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        for (final id in ids)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              tournament.playerById(id).name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: winner ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: [
            Text(
              match.label == null
                  ? 'COURT ${match.court}'
                  : 'COURT ${match.court} · ${match.label!.toUpperCase()}',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: team(match.teamA, aWins, CrossAxisAlignment.start),
                ),
                const SizedBox(width: 8),
                _ScoreBox(
                  key: Key('score-r$roundIndex-m$matchIndex-A'),
                  score: a,
                  winner: aWins,
                  onTap: () => onEdit(true),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    ':',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                _ScoreBox(
                  key: Key('score-r$roundIndex-m$matchIndex-B'),
                  score: b,
                  winner: bWins,
                  onTap: () => onEdit(false),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: team(match.teamB, bWins, CrossAxisAlignment.end),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  const _ScoreBox({
    super.key,
    required this.score,
    required this.winner,
    required this.onTap,
  });

  final int? score;
  final bool winner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final Color background;
    final Color foreground;
    if (score == null) {
      background = scheme.surfaceContainerHighest;
      foreground = scheme.onSurfaceVariant;
    } else if (winner) {
      background = scheme.primary;
      foreground = scheme.onPrimary;
    } else {
      background = scheme.secondaryContainer;
      foreground = scheme.onSecondaryContainer;
    }
    return Semantics(
      button: true,
      label: score == null ? 'Enter score' : 'Score $score, tap to edit',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 60,
            height: 60,
            child: Center(
              child: Text(
                score?.toString() ?? '–',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverageNote extends StatelessWidget {
  const _CoverageNote({required this.partnered, required this.total});

  final int partnered;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = partnered >= total;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? Icons.check_circle : Icons.handshake_outlined,
                size: 18,
                color: done ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  done
                      ? 'Everyone has now played with everyone'
                      : 'Partner combinations played: $partnered of $total',
                  key: const Key('coverage'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (!done) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : partnered / total,
                minHeight: 6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScoreSheet extends StatelessWidget {
  const _ScoreSheet({
    required this.team,
    required this.otherTeam,
    required this.total,
    required this.current,
    required this.allowDraw,
  });

  /// Finals matches need a winner, so the drawn score is disabled there.
  final bool allowDraw;

  final String team;
  final String otherTeam;
  final int total;
  final int? current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          maxWidth: 600,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Points for $team', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '$otherTeam get the rest of the $total points.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var v = 0; v <= total; v++)
                    SizedBox(
                      width: 56,
                      height: 52,
                      child: v == current
                          ? FilledButton(
                              key: Key('pick-$v'),
                              style: _pickStyle,
                              onPressed: () => Navigator.pop(context, v),
                              child: Text('$v'),
                            )
                          : FilledButton.tonal(
                              key: Key('pick-$v'),
                              style: _pickStyle,
                              onPressed: !allowDraw && v * 2 == total
                                  ? null
                                  : () => Navigator.pop(context, v),
                              child: Text('$v'),
                            ),
                    ),
                ],
              ),
              if (!allowDraw && total.isEven) ...[
                const SizedBox(height: 12),
                Text(
                  'A finals match needs a winner, so ${total ~/ 2}–'
                  '${total ~/ 2} is not possible.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (current != null) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  key: const Key('clear-score'),
                  onPressed: () => Navigator.pop(context, RoundView._clear),
                  icon: const Icon(Icons.backspace_outlined),
                  label: const Text('Clear score'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static final ButtonStyle _pickStyle = FilledButton.styleFrom(
    minimumSize: Size.zero,
    padding: EdgeInsets.zero,
    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
}
