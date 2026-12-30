import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beadsmith/infrastructure/bead_bridge.dart' show GeneratorKind;
import 'package:beadsmith/presentation/platform_segment.dart';
import 'package:beadsmith/presentation/theme.dart';

/// Visual regression for dark-mode selection contrast (segment + chips).
void main() {
  testWidgets('dark selection controls golden', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.binding.setSurfaceSize(const Size(400, 220));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: darkTheme.colorScheme.surface,
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  platformSegment<GeneratorKind>(
                    context: context,
                    value: GeneratorKind.staged,
                    options: const [
                      (GeneratorKind.staged, 'Staged'),
                      (GeneratorKind.gerstner, 'Photo'),
                    ],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('50×50'),
                        selected: false,
                        onSelected: (_) {},
                      ),
                      ChoiceChip(
                        label: const Text('80×80'),
                        selected: true,
                        onSelected: (_) {},
                      ),
                      ChoiceChip(
                        label: const Text('100×100'),
                        selected: false,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/dark_selection_controls.png'),
    );
  });
}