import '../models.dart';

/// A shared final place for a team (or a single player who sat the finals out).
class Placement {
  Placement(this.place, this.playerIds);

  final int place;
  final List<int> playerIds;
}

/// Finals bracket built from the leaderboard order ([Playoffs.seeds]).
///
/// The top `n - n % 4` players take part; the rest sit out and keep their
/// order. Participants are split by rank into blocks of 8. In a block the
/// teams are ranks 1+2, 3+4, 5+6 and 7+8: 1+2 play 3+4 and 5+6 play 7+8
/// (semifinals), then the winners meet for the block's top place and the
/// losers for the place below. A trailing block of 4 plays a single match,
/// ranks 1+2 against 3+4.
class PlayoffBracket {
  PlayoffBracket(this.seeds) : participants = seeds.length - seeds.length % 4;

  final List<int> seeds;

  /// Number of seeded players that take part.
  final int participants;

  int get fullBlocks => participants ~/ 8;
  bool get hasHalfBlock => participants % 8 == 4;

  /// Whether a second (finals) round follows the first.
  bool get hasFinalsRound => fullBlocks > 0;

  List<int> get sittingOut => seeds.sublist(participants);

  /// Team place (1-based) of the best team in the block starting at [seed].
  int _basePlace(int seed) => seed ~/ 2 + 1;

  Round buildFirstRound({required int number, required int pointsTotal}) {
    final matches = <Match>[];
    Match match(int seed, String label) => Match(
      court: matches.length + 1,
      teamA: [seeds[seed], seeds[seed + 1]],
      teamB: [seeds[seed + 2], seeds[seed + 3]],
      label: label,
    );

    for (var b = 0; b < fullBlocks; b++) {
      final seed = b * 8;
      final place = _basePlace(seed);
      final label = 'Semifinal · places $place–${place + 3}';
      matches.add(match(seed, label));
      matches.add(match(seed + 4, label));
    }
    if (hasHalfBlock) {
      final seed = fullBlocks * 8;
      matches.add(match(seed, 'Match for ${ordinal(_basePlace(seed))} place'));
    }
    return Round(
      number: number,
      pointsTotal: pointsTotal,
      matches: matches,
      resting: [...sittingOut]..sort(),
      title: hasFinalsRound ? 'Semifinals' : 'Final',
    );
  }

  /// Requires every match of [first] to have a winner.
  Round buildFinalsRound(
    Round first, {
    required int number,
    required int pointsTotal,
  }) {
    final matches = <Match>[];
    for (var b = 0; b < fullBlocks; b++) {
      final a = first.matches[2 * b], c = first.matches[2 * b + 1];
      final place = _basePlace(b * 8);
      matches.add(
        Match(
          court: matches.length + 1,
          teamA: a.winner!,
          teamB: c.winner!,
          label: 'Final for ${ordinal(place)} place',
        ),
      );
      matches.add(
        Match(
          court: matches.length + 1,
          teamA: a.loser!,
          teamB: c.loser!,
          label: 'Match for ${ordinal(place + 2)} place',
        ),
      );
    }
    final halfBlock = hasHalfBlock
        ? seeds.sublist(fullBlocks * 8, participants)
        : const <int>[];
    return Round(
      number: number,
      pointsTotal: pointsTotal,
      matches: matches,
      resting: [...halfBlock, ...sittingOut]..sort(),
      title: 'Finals',
    );
  }

  bool isComplete(List<Round> rounds) =>
      rounds.length == (hasFinalsRound ? 2 : 1) &&
      rounds.every((r) => r.isComplete);

  /// Final places, best first, or null while the finals are still running.
  List<Placement>? placements(List<Round> rounds) {
    if (!isComplete(rounds)) return null;
    final result = <Placement>[];
    var place = 1;
    void add(List<int> ids) => result.add(Placement(place++, ids));

    if (hasFinalsRound) {
      for (final m in rounds[1].matches) {
        add(m.winner!);
        add(m.loser!);
      }
    }
    if (hasHalfBlock) {
      final m = rounds[0].matches.last;
      add(m.winner!);
      add(m.loser!);
    }
    for (final id in sittingOut) {
      add([id]);
    }
    return result;
  }
}

String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}
