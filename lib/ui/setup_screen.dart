import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../tournament_controller.dart';
import 'common.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.controller});

  final TournamentController controller;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final List<TextEditingController> _fields = [];
  final List<FocusNode> _focus = [];
  late int _points;
  late TournamentFormat _format;

  @override
  void initState() {
    super.initState();
    _points = widget.controller.lastPoints;
    _format = widget.controller.lastFormat;
    final names = widget.controller.lastNames;
    if (names.isEmpty) {
      for (var i = 0; i < Tournament.minPlayers; i++) {
        _addField();
      }
    } else {
      for (final n in names) {
        _addField(n);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  void _addField([String text = '']) {
    _fields.add(TextEditingController(text: text));
    _focus.add(FocusNode());
  }

  void _addPlayer() {
    if (_fields.length >= Tournament.maxPlayers) return;
    setState(_addField);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.last.requestFocus();
    });
  }

  void _removePlayer(int index) {
    setState(() {
      _fields.removeAt(index).dispose();
      _focus.removeAt(index).dispose();
    });
  }

  List<String> get _names => [
    for (final c in _fields)
      if (c.text.trim().isNotEmpty) c.text.trim(),
  ];

  /// Null when the tournament can start, otherwise why it cannot.
  String? get _problem {
    final names = _names;
    if (names.length < Tournament.minPlayers) {
      final missing = Tournament.minPlayers - names.length;
      return 'Add $missing more player${missing == 1 ? '' : 's'} to start';
    }
    final unique = names.map((n) => n.toLowerCase()).toSet();
    if (unique.length != names.length) return 'Player names must be unique';
    return null;
  }

  String get _summary {
    final n = _names.length;
    final courts = n ~/ 4;
    final rest = n % 4;
    final parts = [
      '$n players',
      '$courts court${courts == 1 ? '' : 's'}',
      if (rest > 0) '$rest rest${rest == 1 ? 's' : ''} each round',
    ];
    return parts.join(' · ');
  }

  void _start() {
    if (_problem != null) return;
    widget.controller.startTournament(_names, _points, format: _format);
  }

  void _onSubmitted(int index) {
    if (index < _fields.length - 1) {
      _focus[index + 1].requestFocus();
    } else if (_fields[index].text.trim().isNotEmpty) {
      _addPlayer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final problem = _problem;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CenteredBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: scheme.tertiary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.sports_tennis,
                      color: scheme.onTertiary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Padel Americano',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Americano and Mexicano tournaments',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SectionLabel('Format'),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<TournamentFormat>(
                  showSelectedIcon: false,
                  segments: [
                    for (final f in TournamentFormat.values)
                      ButtonSegment(
                        value: f,
                        label: Text(f.label, key: Key('format-${f.name}')),
                      ),
                  ],
                  selected: {_format},
                  onSelectionChanged: (s) => setState(() => _format = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                switch (_format) {
                  TournamentFormat.americano =>
                    'Partners rotate so everyone plays with and against '
                        'everyone.',
                  TournamentFormat.mexicano =>
                    'After a random first round, players are matched by '
                        'leaderboard position, so matches get more even.',
                },
                key: const Key('format-description'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              SectionLabel(
                'Players',
                trailing: Text(
                  '${_names.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (var i = 0; i < _fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    key: Key('player-field-$i'),
                    controller: _fields[i],
                    focusNode: _focus[i],
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    maxLength: 24,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _onSubmitted(i),
                    decoration: InputDecoration(
                      hintText: 'Player ${i + 1}',
                      counterText: '',
                      prefixIcon: const Icon(Icons.person_outline),
                      suffixIcon: _fields.length > Tournament.minPlayers
                          ? IconButton(
                              tooltip: 'Remove player',
                              icon: const Icon(Icons.close),
                              onPressed: () => _removePlayer(i),
                            )
                          : null,
                    ),
                  ),
                ),
              if (_fields.length < Tournament.maxPlayers)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('add-player'),
                    onPressed: _addPlayer,
                    icon: const Icon(Icons.add),
                    label: const Text('Add player'),
                  ),
                ),
              const SectionLabel('Points per round'),
              PointsSelector(
                value: _points,
                onChanged: (v) => setState(() => _points = v),
              ),
              const SizedBox(height: 8),
              Text(
                'Each match is played until the two teams together have '
                'scored $_points points.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: CenteredBody(
          shrinkWrap: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  problem ?? _summary,
                  key: const Key('setup-summary'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  key: const Key('start-tournament'),
                  onPressed: problem == null ? _start : null,
                  child: const Text('Start tournament'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
