/// Domain models for an Americano tournament. Plain immutable-ish data with
/// JSON round-tripping so the active tournament can be auto-saved.
library;

enum TournamentFormat {
  /// Partners rotate so everyone plays with and against everyone.
  americano('Americano'),

  /// After a random first round, players are paired by leaderboard position.
  mexicano('Mexicano');

  const TournamentFormat(this.label);

  final String label;
}

class Player {
  Player({required this.id, required this.name});

  final int id;
  String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Player.fromJson(Map<String, dynamic> json) =>
      Player(id: json['id'] as int, name: json['name'] as String);
}

class Match {
  Match({
    required this.court,
    required this.teamA,
    required this.teamB,
    this.scoreA,
    this.scoreB,
    this.label,
  });

  /// 1-based court number.
  final int court;

  /// Player ids, two per team.
  final List<int> teamA;
  final List<int> teamB;

  int? scoreA;
  int? scoreB;

  /// What a finals match decides, e.g. "Final for 1st place". Null in
  /// normal rounds.
  final String? label;

  /// Winning / losing team, or null when unscored or drawn.
  List<int>? get winner =>
      _decided ? (scoreA! > scoreB! ? teamA : teamB) : null;
  List<int>? get loser => _decided ? (scoreA! > scoreB! ? teamB : teamA) : null;
  bool get _decided => isScored && scoreA != scoreB;

  bool get isScored => scoreA != null && scoreB != null;

  Iterable<int> get playerIds => [...teamA, ...teamB];

  Map<String, dynamic> toJson() => {
    'court': court,
    'teamA': teamA,
    'teamB': teamB,
    'scoreA': scoreA,
    'scoreB': scoreB,
    if (label != null) 'label': label,
  };

  factory Match.fromJson(Map<String, dynamic> json) => Match(
    court: json['court'] as int,
    teamA: (json['teamA'] as List).cast<int>(),
    teamB: (json['teamB'] as List).cast<int>(),
    scoreA: json['scoreA'] as int?,
    scoreB: json['scoreB'] as int?,
    label: json['label'] as String?,
  );
}

class Round {
  Round({
    required this.number,
    required this.pointsTotal,
    required this.matches,
    required this.resting,
    this.title,
  });

  /// Heading for finals rounds ("Semifinals", "Finals"). Null in normal
  /// rounds, which are titled by their number.
  final String? title;

  /// 1-based round number.
  final int number;

  /// Points played per match in this round (scoreA + scoreB).
  int pointsTotal;

  final List<Match> matches;

  /// Ids of players sitting out this round.
  final List<int> resting;

  bool get isComplete => matches.every((m) => m.isScored);
  bool get hasAnyScore => matches.any((m) => m.isScored);

  Map<String, dynamic> toJson() => {
    'number': number,
    'pointsTotal': pointsTotal,
    'matches': matches.map((m) => m.toJson()).toList(),
    'resting': resting,
    if (title != null) 'title': title,
  };

  factory Round.fromJson(Map<String, dynamic> json) => Round(
    number: json['number'] as int,
    pointsTotal: json['pointsTotal'] as int,
    matches: (json['matches'] as List)
        .map((m) => Match.fromJson(m as Map<String, dynamic>))
        .toList(),
    resting: (json['resting'] as List).cast<int>(),
    title: json['title'] as String?,
  );
}

/// Finals played after the normal rounds. Kept apart from
/// [Tournament.rounds] so finals points never affect the leaderboard.
class Playoffs {
  Playoffs({required this.seeds, List<Round>? rounds}) : rounds = rounds ?? [];

  /// All player ids in leaderboard order at the moment the finals started.
  final List<int> seeds;

  /// First the semifinals round, then (with 8+ players) the finals round.
  final List<Round> rounds;

  Map<String, dynamic> toJson() => {
    'seeds': seeds,
    'rounds': rounds.map((r) => r.toJson()).toList(),
  };

  factory Playoffs.fromJson(Map<String, dynamic> json) => Playoffs(
    seeds: (json['seeds'] as List).cast<int>(),
    rounds: (json['rounds'] as List)
        .map((r) => Round.fromJson(r as Map<String, dynamic>))
        .toList(),
  );
}

class Tournament {
  Tournament({
    required this.players,
    required this.pointsPerRound,
    required this.seed,
    List<Round>? rounds,
    this.finished = false,
    this.playoffs,
    this.format = TournamentFormat.americano,
  }) : rounds = rounds ?? [];

  static const int minPlayers = 4;
  static const int maxPlayers = 24;
  static const int minPoints = 4;
  static const int maxPoints = 99;

  final List<Player> players;

  final TournamentFormat format;

  /// Points per match for rounds generated from now on.
  int pointsPerRound;

  /// Seed for the scheduler so a restored tournament continues deterministically.
  final int seed;

  final List<Round> rounds;
  bool finished;

  /// Null until the finals have been started.
  Playoffs? playoffs;

  /// Normal rounds followed by any finals rounds, in playing order.
  List<Round> get allRounds => [...rounds, ...?playoffs?.rounds];

  int get courtCount => players.length ~/ 4;

  Player playerById(int id) => players.firstWhere((p) => p.id == id);

  Map<String, dynamic> toJson() => {
    'version': 1,
    'format': format.name,
    'players': players.map((p) => p.toJson()).toList(),
    'pointsPerRound': pointsPerRound,
    'seed': seed,
    'rounds': rounds.map((r) => r.toJson()).toList(),
    'finished': finished,
    if (playoffs != null) 'playoffs': playoffs!.toJson(),
  };

  factory Tournament.fromJson(Map<String, dynamic> json) => Tournament(
    players: (json['players'] as List)
        .map((p) => Player.fromJson(p as Map<String, dynamic>))
        .toList(),
    pointsPerRound: json['pointsPerRound'] as int,
    seed: json['seed'] as int,
    rounds: (json['rounds'] as List)
        .map((r) => Round.fromJson(r as Map<String, dynamic>))
        .toList(),
    finished: json['finished'] as bool? ?? false,
    // Tournaments saved before formats existed are Americano.
    format: TournamentFormat.values.firstWhere(
      (f) => f.name == json['format'],
      orElse: () => TournamentFormat.americano,
    ),
    playoffs: json['playoffs'] == null
        ? null
        : Playoffs.fromJson(json['playoffs'] as Map<String, dynamic>),
  );
}
