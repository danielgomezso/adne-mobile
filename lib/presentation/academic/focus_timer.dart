import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/local_audio.dart';
import '../../core/localization.dart';
import '../../data/app_state.dart';
import '../common.dart';

typedef FocusPlan = ({int focus, int rest, int rounds});

class FocusTimer extends StatefulWidget {
  const FocusTimer(this.state, {super.key});
  final AppState state;

  @override
  State<FocusTimer> createState() => _FocusTimerState();
}

class _FocusTimerState extends State<FocusTimer>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin<FocusTimer> {
  static const presets = <FocusPlan>[
    (focus: 25, rest: 5, rounds: 4),
    (focus: 50, rest: 10, rounds: 3),
    (focus: 90, rest: 15, rounds: 2),
  ];

  late final audio = LocalAudio(widget.state);
  FocusPlan custom = (focus: 30, rest: 5, rounds: 2);
  int mode = 0;
  int round = 1;
  bool resting = false;
  bool complete = false;
  Duration? interruptedFocus;
  DateTime? deadline;
  Timer? clock;
  Duration remaining = const Duration(minutes: 25);
  Duration block = const Duration(minutes: 25);

  FocusPlan get plan => mode == presets.length ? custom : presets[mode];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && deadline != null) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    audio.dispose();
    super.dispose();
  }

  void _loadBlock(Duration duration) {
    block = duration;
    remaining = duration;
  }

  void _reset() {
    clock?.cancel();
    deadline = null;
    round = 1;
    resting = false;
    complete = false;
    interruptedFocus = null;
    _loadBlock(Duration(minutes: plan.focus));
  }

  void _start() {
    if (complete) _reset();
    deadline = DateTime.now().add(remaining);
    clock?.cancel();
    clock = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  void _pause() {
    _tick();
    clock?.cancel();
    setState(() => deadline = null);
  }

  void _tick() {
    final now = DateTime.now();
    var finishedBlock = false;
    setState(() {
      while (deadline != null) {
        final end = deadline!;
        remaining = end.difference(now);
        if (remaining > Duration.zero) break;
        finishedBlock = true;
        if (resting && interruptedFocus != null) {
          _loadBlock(interruptedFocus!);
          interruptedFocus = null;
          resting = false;
        } else if (!resting && round == plan.rounds) {
          remaining = Duration.zero;
          complete = true;
          deadline = null;
          clock?.cancel();
          break;
        } else {
          resting = !resting;
          if (!resting) round++;
          _loadBlock(Duration(minutes: resting ? plan.rest : plan.focus));
        }
        deadline = end.add(remaining);
      }
    });
    if (finishedBlock) audio.play(AudioCue.interval);
  }

  void _takeBreak() {
    if (deadline != null) _tick();
    if (complete) return;
    setState(() {
      if (resting) {
        const extra = Duration(minutes: 1);
        block += extra;
        remaining += extra;
      } else {
        interruptedFocus = remaining;
        resting = true;
        _loadBlock(Duration(minutes: plan.rest));
      }
      _start();
    });
  }

  void _configure(BuildContext context) {
    final focus = TextEditingController(text: custom.focus.toString());
    final rest = TextEditingController(text: custom.rest.toString());
    final rounds = TextEditingController(text: custom.rounds.toString());
    String? validate(String value) {
      final minutes = int.tryParse(value);
      return minutes != null && minutes >= 1 && minutes <= 180
          ? null
          : tr('Enter a whole number from 1 to 180.');
    }

    editForm(
      context,
      title: tr('Custom focus plan'),
      controllers: [focus, rest, rounds],
      fields: (_) => [
        for (final (controller, label) in [
          (focus, tr('Focus minutes')),
          (rest, tr('Break minutes')),
          (rounds, tr('Rounds')),
        ])
          FormFieldText(
            controller,
            label,
            required: true,
            keyboard: TextInputType.number,
            validator: validate,
          ),
      ],
      save: () async {
        setState(() {
          custom = (
            focus: int.parse(focus.text.trim()),
            rest: int.parse(rest.text.trim()),
            rounds: int.parse(rounds.text.trim()),
          );
          _reset();
        });
        return true;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    final digits =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final label = complete
        ? tr('Session complete')
        : resting
        ? tr('Break')
        : tr('Focus');
    final idle =
        deadline == null && remaining == block && round == 1 && !resting;
    return Section(
      title: tr('Focus timer'),
      children: [
        DropdownButtonFormField<int>(
          initialValue: mode,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('Focus plan')),
          items: [
            for (final (index, name) in [
              (0, tr('Classic Pomodoro')),
              (1, tr('University block')),
              (2, tr('Deep work')),
              (3, tr('Custom')),
            ])
              DropdownMenuItem(
                value: index,
                child: Text(name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: idle || complete
              ? (value) {
                  if (value == null) return;
                  setState(() {
                    mode = value;
                    _reset();
                  });
                }
              : null,
        ),
        if (mode == presets.length && (idle || complete))
          TextButton.icon(
            onPressed: () => _configure(context),
            icon: const Icon(Icons.tune),
            label: Text(tr('Configure custom plan')),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            tr('{0} min focus / {1} min break · {2} rounds', [
              plan.focus,
              plan.rest,
              plan.rounds,
            ]),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: deepTeal,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(label, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 12),
              SizedBox.square(
                dimension: 132,
                child: Stack(
                  alignment: Alignment.center,
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: remaining.inMilliseconds / block.inMilliseconds,
                      color: resting ? teal : cyan,
                      backgroundColor: Colors.white24,
                      strokeWidth: 6,
                    ),
                    Center(
                      child: Text(
                        digits,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr('Round {0} of {1}', [round, plan.rounds]),
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: deadline == null ? () => setState(_start) : _pause,
              icon: Icon(deadline == null ? Icons.play_arrow : Icons.pause),
              label: Text(deadline == null ? tr('Start') : tr('Pause')),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(_reset),
              icon: const Icon(Icons.replay),
              label: Text(tr('Reset timer')),
            ),
            OutlinedButton.icon(
              onPressed: complete ? null : _takeBreak,
              icon: const Icon(Icons.coffee_outlined),
              label: Text(
                resting ? tr('Add 1 min to break') : tr('Take a break'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
