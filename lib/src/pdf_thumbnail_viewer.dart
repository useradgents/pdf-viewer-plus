import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf_viewer_plus/src/pdf_semantic_labels.dart';
import 'package:pdf_viewer_plus/src/pdf_utils.dart';
import 'package:pdfrx/pdfrx.dart' hide PdfViewer;

/// A widget that displays thumbnails of PDF pages in a sidebar.
///
/// This is an internal widget used by PdfViewer.
class PDFThumbnailViewer extends StatefulWidget {
  /// Path to the PDF file. Only used if pdfBytes is null.
  final String? pdfPath;

  /// Pre-loaded PDF bytes. If provided, pdfPath will be ignored.
  final Uint8List? pdfBytes;

  /// The current page being displayed in the main PDF viewer.
  final int currentPage;

  /// Height of each thumbnail in the sidebar.
  final double thumbnailHeight;

  /// Optional decoration for the selected page thumbnail.
  final BoxDecoration? selectedPageDecoration;

  /// Background color of the sidebar.
  final Color backgroundColor;

  /// Callback that is called when a thumbnail is tapped to change the page.
  final Function(int) onPageChanged;

  /// Semantic labels used for accessibility (screen readers).
  final PdfSemanticLabels semanticLabels;

  /// Creates a _PDFThumbnailViewer widget.
  ///
  /// Either [pdfPath] or [pdfBytes] must be provided.
  /// The [currentPage] is the page currently displayed in the main PDF viewer.
  /// The [onPageChanged] callback is called when a thumbnail is tapped.
  const PDFThumbnailViewer({
    super.key,
    this.pdfPath,
    this.pdfBytes,
    required this.currentPage,
    required this.onPageChanged,
    this.thumbnailHeight = 150,
    this.backgroundColor = Colors.grey,
    this.selectedPageDecoration,
    this.semanticLabels = const PdfSemanticLabels(),
  }) : assert(
         pdfPath != null || pdfBytes != null,
         'Either pdfPath or pdfBytes must be provided',
       );

  @override
  State<PDFThumbnailViewer> createState() => _PDFThumbnailViewerState();
}

class _PDFThumbnailViewerState extends State<PDFThumbnailViewer> {
  late final ScrollController _scrollController;
  late Future<Map<int, ui.Image>> thumbnailsFuture;

  /// Last generated thumbnails, kept so their [ui.Image]s can be disposed.
  Map<int, ui.Image>? _thumbnails;
  bool isUserScroll = false;
  bool isSidebarOpen = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    thumbnailsFuture = _generateThumbnails();
  }

  @override
  void didUpdateWidget(PDFThumbnailViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage && !isUserScroll) {
      _onPageChanged();
    }

    // Regenerate thumbnails if the PDF source changes
    if ((oldWidget.pdfPath != widget.pdfPath) ||
        (oldWidget.pdfBytes != widget.pdfBytes)) {
      thumbnailsFuture = _generateThumbnails();
    }
  }

  void _disposeThumbnails() {
    final thumbnails = _thumbnails;
    _thumbnails = null;
    if (thumbnails != null) {
      for (final image in thumbnails.values) {
        image.dispose();
      }
    }
  }

  Future<Map<int, ui.Image>> _generateThumbnails() async {
    final Map<int, ui.Image> thumbnails = {};
    try {
      // Use pre-loaded bytes if available, otherwise load from path
      final bytes = widget.pdfBytes ?? await PdfUtils.loadPDF(widget.pdfPath!);
      final document = await PdfDocument.openData(
        bytes,
        sourceName: widget.pdfPath ?? 'pdf-thumbnails',
      );

      for (final page in document.pages) {
        final pageImage = await page.render(
          fullWidth: page.width * 0.4,
          fullHeight: page.height * 0.4,
          backgroundColor: 0xFFFFFFFF,
        );
        if (pageImage != null) {
          try {
            thumbnails[page.pageNumber] = await pageImage.createImage();
          } finally {
            pageImage.dispose();
          }
        }
      }
      await document.dispose();
    } catch (e) {
      debugPrint('Error generating thumbnails: $e');
    }
    // The widget may have been disposed during the async generation above; in
    // that case dispose() already ran, so store nothing (it would never be
    // released) and free the images we just created.
    if (!mounted) {
      for (final image in thumbnails.values) {
        image.dispose();
      }
      return thumbnails;
    }
    _disposeThumbnails();
    _thumbnails = thumbnails;
    return thumbnails;
  }

  Future<void> _onPageChanged() async {
    // No scroll position while the sidebar is closed/off-screen — animateTo
    // would assert.
    if (!_scrollController.hasClients) return;

    final targetPosition =
        (widget.currentPage - 1) * (widget.thumbnailHeight + 16);

    await _scrollController.animateTo(
      targetPosition,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: ColoredBox(
      color: widget.backgroundColor,
      child: FutureBuilder<Map<int, ui.Image>>(
        future: thumbnailsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: Semantics(
                label: widget.semanticLabels.loadingThumbnails,
                child: const CircularProgressIndicator(),
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Semantics(
                liveRegion: true,
                label: widget.semanticLabels.loadingThumbnailsError,
                child: const Text('Erreur de chargement des miniatures'),
              ),
            );
          }

          return Semantics(
            label: widget.semanticLabels.thumbnailList,
            child: ListView.builder(
              controller: _scrollController,
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) {
                final pageNumber = index + 1;
                final isCurrentPage = pageNumber == widget.currentPage;

                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Semantics(
                    button: true,
                    label: widget.semanticLabels.pageLabel(
                      pageNumber,
                      snapshot.data!.length,
                    ),
                    selected: isCurrentPage,
                    child: GestureDetector(
                      onTap: () async {
                        isUserScroll = true;
                        await widget.onPageChanged(pageNumber);
                        Future.delayed(const Duration(milliseconds: 100), () {
                          if (mounted) {
                            isUserScroll = false;
                          }
                        });
                      },
                      child: Center(
                        child: Container(
                          decoration: isCurrentPage
                              ? (widget.selectedPageDecoration ??
                                    BoxDecoration(
                                      border: Border.all(
                                        color: Colors.blue,
                                        width: 2,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ))
                              : null,
                          child: ExcludeSemantics(
                            child: RawImage(
                              image: snapshot.data![pageNumber],
                              fit: BoxFit.contain,
                              height: widget.thumbnailHeight,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  );

  @override
  void dispose() {
    _scrollController.dispose();
    _disposeThumbnails();
    super.dispose();
  }
}
