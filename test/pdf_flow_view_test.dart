import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_viewer_plus/pdf_viewer_plus.dart';

void main() {
  group('PdfFlowView source assertions', () {
    test('throws when neither pdfPath nor pdfData is provided', () {
      expect(() => PdfFlowView(), throwsAssertionError);
    });

    test('throws when both pdfPath and pdfData are provided', () {
      expect(
        () => PdfFlowView(pdfPath: 'a.pdf', pdfData: Uint8List(0)),
        throwsAssertionError,
      );
    });

    test('constructs with a single source', () {
      expect(PdfFlowView(pdfPath: 'a.pdf'), isA<PdfFlowView>());
      expect(PdfFlowView(pdfData: Uint8List(0)), isA<PdfFlowView>());
    });
  });

  group('PdfViewer error handling', () {
    testWidgets('onError fires and errorBuilder shows when loading fails', (
      tester,
    ) async {
      Object? reported;

      await tester.pumpWidget(
        MaterialApp(
          home: PdfViewer(
            // Missing asset → load fails before any native rendering.
            pdfPath: 'assets/does-not-exist.pdf',
            onError: (error) => reported = error,
            errorBuilder: (context, error) => const Text('load failed'),
          ),
        ),
      );

      // Let the async load throw, the error state rebuild, and the
      // post-frame onError notification fire.
      await tester.pumpAndSettle();

      expect(reported, isNotNull);
      expect(find.text('load failed'), findsOneWidget);
    });
  });
}
