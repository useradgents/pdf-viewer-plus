import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdfrx/pdfrx.dart';

/// A utility class for PDF-related operations
///
/// This is an internal utility class used by the PDF viewer components.
class PdfUtils {
  /// Loads PDF data from a URL or an asset path
  ///
  /// This method detects if the path is a URL (starting with http:// or https://)
  /// or an asset path, and loads the PDF data accordingly.
  ///
  /// Parameters:
  ///   - path: A string representing either a URL or an asset path to a PDF file
  ///
  /// Returns a [Uint8List] containing the PDF data
  ///
  /// Throws an exception if the PDF cannot be loaded
  static Future<Uint8List> loadPDF(String path) async {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      // It's a URL
      final response = await http.get(Uri.parse(path));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
      throw Exception('Failed to load PDF from URL');
    } else {
      // It's an asset
      final byteData = await rootBundle.load(path);
      return byteData.buffer.asUint8List();
    }
  }

  /// Opens a PDF document from raw bytes or from a URL / asset path.
  ///
  /// Exactly one of [pdfData] or [pdfPath] must be provided. The returned
  /// [PdfDocument] is owned by the caller, which is responsible for disposing
  /// it.
  static Future<PdfDocument> openDocument({
    Uint8List? pdfData,
    String? pdfPath,
  }) async {
    assert(
      pdfData != null || pdfPath != null,
      'Either pdfData or pdfPath must be provided.',
    );
    final bytes = pdfData ?? await loadPDF(pdfPath!);
    return PdfDocument.openData(bytes, sourceName: pdfPath ?? 'pdf-data');
  }

  /// Returns the intrinsic size (in PDF points) of every page in [document].
  ///
  /// Page dimensions are available synchronously on pdfrx documents, without
  /// rendering an image, which lets callers lay out page slots before decoding
  /// anything.
  static List<Size> getPageSizes(PdfDocument document) => [
    for (final page in document.pages) Size(page.width, page.height),
  ];

  /// Renders a single page of [document] to a [ui.Image] at the given pixel
  /// size (white background).
  ///
  /// [pageNumber] is 1-indexed. Returns `null` if the page cannot be rendered.
  /// The returned image is owned by the caller, which must dispose it.
  static Future<ui.Image?> renderPage(
    PdfDocument document,
    int pageNumber, {
    required double width,
    required double height,
  }) async {
    final page = document.pages[pageNumber - 1];
    final rendered = await page.render(
      fullWidth: width,
      fullHeight: height,
      backgroundColor: 0xFFFFFFFF,
    );
    if (rendered == null) return null;
    try {
      return await rendered.createImage();
    } finally {
      rendered.dispose();
    }
  }
}
