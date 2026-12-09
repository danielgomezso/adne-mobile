import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../core/localization.dart';
import '../data/app_state.dart';
import 'games/games.dart';
import 'settings.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen(this.state, {super.key});
  final AppState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        IconButton(
          tooltip: tr('Settings'),
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => openSettings(context, state),
        ),
      ],
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, constraints.maxHeight - 40),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox.shrink(),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Image.asset(
                              imagotype,
                              height: 108,
                              fit: BoxFit.contain,
                              semanticLabel: 'ADNE',
                            ),
                            const SizedBox(height: 22),
                            Text(
                              tr('Organize your academic term'),
                              style: Theme.of(context).textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              tr(
                                'Track grades, check upcoming evaluations and build your schedule. Your data stays on this device.',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 26),
                            FilledButton.icon(
                              onPressed: state.busy
                                  ? null
                                  : () => state.run(
                                      () => state.store.enter(tr('Student')),
                                    ),
                              icon: const Icon(Icons.arrow_forward),
                              label: Text(tr("Let's get started!")),
                            ),
                            if (state.busy) const LinearProgressIndicator(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const _DinosaurWalk(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DinosaurWalk extends StatefulWidget {
  const _DinosaurWalk();

  @override
  State<_DinosaurWalk> createState() => _DinosaurWalkState();
}

class _DinosaurWalkState extends State<_DinosaurWalk>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
    } else if (!controller.isAnimating) {
      controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: CustomPaint(
      size: const Size(double.infinity, 62),
      painter: _WalkPainter(controller, Theme.of(context).colorScheme.outline),
    ),
  );
}

class _WalkPainter extends CustomPainter {
  _WalkPainter(this.animation, this.ground) : super(repaint: animation);
  final AnimationController animation;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    const floor = 56.0;
    canvas.drawLine(
      Offset(0, floor),
      Offset(size.width, floor),
      Paint()..color = ground,
    );
    final center = 26 + animation.value * math.max(0, size.width - 52);
    canvas.save();
    canvas.translate(center, floor);
    if (animation.status == AnimationStatus.reverse) canvas.scale(-1, 1);
    canvas.translate(-65, -34);
    drawDinosaur(
      canvas,
      top: 0,
      stride: math.sin(animation.value * 48 * math.pi) * 3,
      accent: teal,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WalkPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.ground != ground;
}
