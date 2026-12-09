import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../data/app_state.dart';
import 'common.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen(this.state, {super.key});
  final AppState state;

  void _collaborators(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Colaboradores'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daniel Gómez Solano',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Dueño y principal desarrollador del sitio y la aplicación. Estudiante de Informática Empresarial en la Universidad de Costa Rica.',
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => openLink(
                context,
                'https://danielgomezso.github.io/portafolio/',
              ),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Portafolio'),
            ),
            TextButton.icon(
              onPressed: () => openLink(
                context,
                'https://github.com/danielgomezso/adne-mobile',
              ),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Repositorio en GitHub'),
            ),
            const Text(
              '¡Gracias por apoyar el proyecto con una estrella ⭐ en GitHub!',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 40).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Image.asset(
                              imagotype,
                              height: 108,
                              fit: BoxFit.contain,
                              semanticLabel:
                                  'ADNE, Administrador de Notas de Estudiantes',
                            ),
                            const SizedBox(height: 22),
                            Text(
                              'Organiza tu ciclo lectivo',
                              style: Theme.of(context).textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Controla tus notas, consulta tus próximas evaluaciones y arma tu horario. Tus datos viven en tu teléfono y puedes respaldarlos en Drive.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 26),
                            FilledButton.icon(
                              onPressed: state.busy ? null : state.connect,
                              icon: const Icon(Icons.cloud_outlined),
                              label: const Text('Continuar con Google'),
                            ),
                            const SizedBox(height: 9),
                            OutlinedButton.icon(
                              onPressed: state.busy
                                  ? null
                                  : () => state.run(
                                      state.store.enter,
                                      changed: false,
                                    ),
                              icon: const Icon(Icons.person_outline),
                              label: const Text('Entrar como invitado'),
                            ),
                            TextButton(
                              onPressed: state.busy
                                  ? null
                                  : () => state.run(
                                      () =>
                                          state.store.seedDemo(DateTime.now()),
                                      changed: false,
                                    ),
                              child: const Text('Cargar Datos Demo'),
                            ),
                            if (state.busy) const LinearProgressIndicator(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: () => _collaborators(context),
                      child: const Text('Colaboradores'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
