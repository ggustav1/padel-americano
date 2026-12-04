import 'package:material_ui/material_ui.dart';

import '../logic/playoffs.dart';
import '../logic/standings.dart';
import 'common.dart';
import '../tournament_controller.dart';

class LeaderboardView extends StatelessWidget {
  const LeaderboardView({
    super.key,
    required this.controller,
    required this.onNewTournament,
  });

  final TournamentController controller;

  /// Shown as a button once the tournament is finished.
  final VoidCallback onNewTournament;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = controller.tournament!;
    final standings = controller.standings;
    final anyPlayed = standings.any((s) => s.played > 0);
    final placements = controller.placements;
    String names(List<int> ids) =>
        ids.map((id) => t.playerById(id).name).join(' & ');
    // With finals the winner comes from the finals; without, from the
    // leaderboard. Unfinished finals have no winner yet.
    final List<String> winners;
    if (placements != null) {
      winners = [names(placements.first.playerIds)];
    } else if (t.playoffs == null && anyPlayed) {
      winners = [
        for (final s in standings)
          if (s.rank == 1) s.player.name,
      ];
    } else {
      winners = const [];
    }
    final headerStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      letterSpacing: 0.8,
    );

    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (t.finished && winners.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _WinnerCard(winners: winners),
          ),
        if (placements != null) ...[
          const SectionLabel('Final placement'),
          for (final p in placements)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _PlacementRow(
                key: Key('placement-${p.place}'),
                placement: p,
                names: names(p.playerIds),
              ),
            ),
          const SectionLabel('Leaderboard before the finals'),
        ] else if (t.playoffs != null)
          const SectionLabel('Leaderboard before the finals'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
          child: Row(
            children: [
              SizedBox(width: 36, child: Text('#', style: headerStyle)),
              Expanded(child: Text('PLAYER', style: headerStyle)),
              _Cell('PLAYED', style: headerStyle, width: 56),
              _Cell('WON', style: headerStyle),
              _Cell('PTS', style: headerStyle),
              _Cell('AVG', style: headerStyle, width: 52),
            ],
          ),
        ),
        for (final s in standings)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _StandingRow(
              key: Key('standing-${s.player.id}'),
              standing: s,
              highlight: anyPlayed && s.played > 0,
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Ranked by average points per match, so sitting out a round '
          'does not cost you. Ties are split on total points, then wins.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    if (!t.finished) return list;
    return Column(
      children: [
        Expanded(child: list),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: FilledButton.icon(
            key: const Key('new-tournament'),
            onPressed: onNewTournament,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Start new tournament'),
          ),
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.style, this.width = 44});

  final String text;
  final TextStyle? style;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(text, textAlign: TextAlign.right, style: style),
  );
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({
    super.key,
    required this.standing,
    required this.highlight,
  });

  final Standing standing;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = standing;
    final medal = highlight && s.rank <= 3 ? _medalColors[s.rank - 1] : null;
    final numbers = theme.textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: medal ?? scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${s.rank}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: medal != null
                          ? Colors.black87
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Text(
                s.player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            _Cell('${s.played}', style: numbers, width: 56),
            _Cell('${s.wins}', style: numbers),
            _Cell('${s.points}', style: numbers),
            _Cell(
              s.played == 0 ? '–' : s.average.toStringAsFixed(1),
              width: 52,
              style: numbers?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

const List<Color> _medalColors = [
  Color(0xFFE6B422), // gold
  Color(0xFFA8B0B8), // silver
  Color(0xFFC0813F), // bronze
];

class _PlacementRow extends StatelessWidget {
  const _PlacementRow({
    super.key,
    required this.placement,
    required this.names,
  });

  final Placement placement;
  final String names;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final place = placement.place;
    final medal = place <= 3 ? _medalColors[place - 1] : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: medal ?? scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$place',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: medal != null
                      ? Colors.black87
                      : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                names,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WinnerCard extends StatelessWidget {
  const _WinnerCard({required this.winners});

  final List<String> winners;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(
              Icons.emoji_events,
              size: 40,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    winners.length > 1
                        ? 'Shared win'
                        : winners.single.contains(' & ')
                        ? 'Winners'
                        : 'Winner',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    winners.join(' & '),
                    key: const Key('winner-name'),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
