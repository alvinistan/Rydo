import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A test of a screen that also checks the page where it ends: buttons that are large enough and have a name for screen
/// readers, and text that can be read on its background.
void testScreen(String description, WidgetTesterCallback callback) {
  testWidgets(description, (tester) async {
    // A phone on which the camera is not allowed. Without this the camera plugin fails as soon as real time passes.
    const camera = 'dev.steenbakker.mobile_scanner/scanner';
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('$camera/method'), (call) async => call.method == 'state' ? 2 : null)
      ..setMockMethodCallHandler(const MethodChannel('$camera/event'), (call) async => null)
      ..setMockMethodCallHandler(const MethodChannel('$camera/deviceOrientation'), (call) async => null);
    final semantics = tester.ensureSemantics();
    try {
      await callback(tester);
      await checkAccessibility(tester);
    } finally {
      semantics.dispose();
    }
  });
}

/// Nothing may be cut off or stick out, and the page must be accessible.
Future<void> checkScreen(WidgetTester tester, String page) async {
  expect(tester.takeException(), isNull, reason: page);
  await checkAccessibility(tester, page);
}

Future<void> checkAccessibility(WidgetTester tester, [String page = '']) async {
  final problems = <String>[];
  for (final guideline in [const _LargeEnough(), labeledTapTargetGuideline, textContrastGuideline]) {
    final result = await guideline.evaluate(tester);
    if (!result.passed) problems.add('${guideline.description}: ${result.reason}');
  }
  expect(problems, isEmpty, reason: page);
}

/// Android asks for 48 by 48. Left out are buttons that are partly scrolled out of sight, because only the part in sight
/// is measured, and text that can only be selected to copy it.
class _LargeEnough extends MinimumTapTargetGuideline {
  const _LargeEnough() : super(size: const Size(48, 48), link: 'https://support.google.com/accessibility/android/answer/7101858');

  @override
  bool shouldSkipNode(SemanticsNode node) {
    final data = node.getSemanticsData();
    final clip = node.parentPaintClipRect;
    return super.shouldSkipNode(node) ||
        (clip != null && (node.rect.top <= clip.top || node.rect.bottom >= clip.bottom)) ||
        (data.flagsCollection.isReadOnly && !data.hasAction(SemanticsAction.tap));
  }
}
