import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pdf_viewer_plus/src/pdf_semantic_labels.dart';
import 'package:pdf_viewer_plus/src/pdf_thumbnail_viewer.dart';
import 'package:pdf_viewer_plus/src/pdf_utils.dart';
import 'package:pdf_viewer_plus/src/zoom_hint_overlay.dart';
import 'package:pdfx/pdfx.dart';

const double _kDoubleTapZoomScale = 2.5;

/// A widget that displays a PDF with a thumbnail sidebar for navigation.
///
/// This widget combines a PDF viewer with a sidebar that shows thumbnails
/// of all pages. Users can navigate through the PDF by swiping or
/// by tapping on thumbnails in the sidebar.
class PdfViewer extends StatefulWidget {
  /// Path to a PDF file. Can be a URL (starting with http:// or https://) or an asset path
  final String pdfPath;

  /// Whether the sidebar should be initially open
  final bool initialSidebarOpen;

  /// Width of the sidebar containing thumbnails
  final double sidebarWidth;

  /// Height of each thumbnail in the sidebar
  final double thumbnailHeight;

  /// Background color of the sidebar
  final Color sidebarBackgroundColor;

  /// Optional decoration for the selected page thumbnail
  final BoxDecoration? selectedPageDecoration;

  /// Whether to show the zoom hint animation on first load
  final bool showZoomHint;

  /// The page to show when first opening the document (1-indexed). Defaults to 1.
  final int initialPage;

  /// Whether to show a page indicator overlay (e.g. "3 / 12") on the viewer.
  final bool showPageIndicator;

  /// Called whenever the current page changes.
  final void Function(int page)? onPageChanged;

  /// Semantic labels used for accessibility (screen readers).
  final PdfSemanticLabels semanticLabels;

  /// Creates a PdfViewer widget.
  ///
  /// The [pdfPath] parameter is required and should point to a valid PDF file.
  /// It can be either a URL (starting with http:// or https://) or an asset path.
  ///
  /// The [initialSidebarOpen] parameter determines whether the thumbnail sidebar
  /// is initially visible.
  ///
  /// The [sidebarWidth] parameter sets the width of the thumbnail sidebar.
  ///
  /// The [thumbnailHeight] parameter sets the height of each thumbnail in the sidebar.
  ///
  /// The [sidebarBackgroundColor] parameter sets the background color of the sidebar.
  ///
  /// The [selectedPageDecoration] parameter sets the decoration for the selected page thumbnail.
  ///
  /// The [showZoomHint] parameter determines whether to show an animated hint
  /// indicating that the user can pinch to zoom. Defaults to true.
  ///
  /// The [initialPage] parameter sets the page shown on first open. Defaults to 1.
  ///
  /// The [showPageIndicator] parameter shows a "current / total" overlay. Defaults to true.
  ///
  /// The [onPageChanged] callback is called whenever the user navigates to a new page.
  ///
  /// The [semanticLabels] parameter allows customising the labels announced by
  /// screen readers (VoiceOver / TalkBack). Defaults to English labels.
  const PdfViewer({
    super.key,
    required this.pdfPath,
    this.initialSidebarOpen = false,
    this.sidebarWidth = 160,
    this.thumbnailHeight = 150,
    this.sidebarBackgroundColor = Colors.grey,
    this.selectedPageDecoration,
    this.showZoomHint = true,
    this.initialPage = 1,
    this.showPageIndicator = true,
    this.onPageChanged,
    this.semanticLabels = const PdfSemanticLabels(),
  });

  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> with SingleTickerProviderStateMixin {
  late bool isSidebarOpen;
  late PdfControllerPinch pdfController;
  late int currentPage;
  late bool isPdfLoading;
  late bool showZoomHint;
  int pageCount = 0;
  bool _hasError = false;
  Uint8List? pdfBytes;
  final FocusNode _sidebarFocusNode = FocusNode();
  final FocusNode _toggleButtonFocusNode = FocusNode();

  // Double-tap zoom
  late AnimationController _zoomAnimationController;
  Animation<Matrix4>? _zoomAnimation;
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    currentPage = widget.initialPage;
    isPdfLoading = true;
    showZoomHint = widget.showZoomHint;
    isSidebarOpen = widget.initialSidebarOpen;
    _zoomAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _loadPdfData();
  }

  @override
  void dispose() {
    _sidebarFocusNode.dispose();
    _toggleButtonFocusNode.dispose();
    _zoomAnimationController.dispose();
    super.dispose();
  }

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  void _onDoubleTap() {
    final position = _doubleTapDetails?.localPosition ?? Offset.zero;
    final currentScale = pdfController.value.getMaxScaleOnAxis();
    final isZoomedIn = currentScale > 1.05;

    final Matrix4 begin = pdfController.value.clone();
    final Matrix4 end;

    if (isZoomedIn) {
      end = Matrix4.identity();
    } else {
      end = Matrix4.identity()
        ..translateByDouble(-position.dx * (_kDoubleTapZoomScale - 1), -position.dy * (_kDoubleTapZoomScale - 1), 0, 1)
        ..scaleByDouble(_kDoubleTapZoomScale, _kDoubleTapZoomScale, 1, 1);
    }

    _zoomAnimation = Matrix4Tween(begin: begin, end: end).animate(
      CurvedAnimation(parent: _zoomAnimationController, curve: Curves.easeInOut),
    )..addListener(() {
        pdfController.value = _zoomAnimation!.value;
      });

    _zoomAnimationController.forward(from: 0);
  }

  /// Loads the PDF data once and initializes both the controller and bytes for thumbnails
  Future<void> _loadPdfData() async {
    try {
      // Load PDF data once
      pdfBytes = await PdfUtils.loadPDF(widget.pdfPath);

      // Initialize controller with the same data
      pdfController = PdfControllerPinch(
        document: PdfDocument.openData(pdfBytes!),
        initialPage: widget.initialPage,
      );

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('Error loading PDF: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Center(
        child: Semantics(
          liveRegion: true,
          label: widget.semanticLabels.loadingDocumentError,
          child: const Icon(Icons.error_outline, size: 48),
        ),
      );
    }

    if (pdfBytes == null) {
      return Center(
        child: Semantics(
          label: widget.semanticLabels.loadingDocument,
          child: const CircularProgressIndicator(),
        ),
      );
    }

    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): const _NextPageIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): const _PreviousPageIntent(),
      },
      child: Actions(
        actions: {
          _NextPageIntent: CallbackAction<_NextPageIntent>(
            onInvoke: (_) => pdfController.nextPage(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            ),
          ),
          _PreviousPageIntent: CallbackAction<_PreviousPageIntent>(
            onInvoke: (_) => pdfController.previousPage(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            ),
          ),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
      children: [
        const VerticalDivider(width: 1),
        Stack(
          children: [
            GestureDetector(
              onDoubleTapDown: _onDoubleTapDown,
              onDoubleTap: _onDoubleTap,
              child: PdfViewPinch(
                controller: pdfController,
                onDocumentLoaded: (document) {
                  setState(() {
                    isPdfLoading = false;
                    pageCount = document.pagesCount;
                  });
                  debugPrint('PDF loaded with ${document.pagesCount} pages.');
                },
                onPageChanged: (page) {
                  setState(() {
                    currentPage = page;
                  });
                  widget.onPageChanged?.call(page);
                  SemanticsService.sendAnnouncement(
                    View.of(context),
                    widget.semanticLabels.pageLabel(page, pageCount),
                    TextDirection.ltr,
                  );
                },
              ),
            ),
            if (isPdfLoading)
              Center(
                child: Semantics(
                  label: widget.semanticLabels.loadingDocument,
                  child: const CircularProgressIndicator(),
                ),
              ),
            if (!isPdfLoading && showZoomHint && !MediaQuery.of(context).disableAnimations)
              ZoomHintOverlay(
                semanticLabel: widget.semanticLabels.zoomHint,
                onDismissed: () {
                  if (mounted) {
                    setState(() {
                      showZoomHint = false;
                    });
                  }
                },
              ),
            if (!isPdfLoading && widget.showPageIndicator && pageCount > 0)
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$currentPage / $pageCount',
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          transform: Matrix4.translationValues(
            isSidebarOpen ? 0 : -widget.sidebarWidth,
            0,
            0,
          ),
          child: SizedBox(
            width: widget.sidebarWidth,
            child: Focus(
              focusNode: _sidebarFocusNode,
              child: PDFThumbnailViewer(
                pdfBytes: pdfBytes,
                currentPage: currentPage,
                thumbnailHeight: widget.thumbnailHeight,
                backgroundColor: widget.sidebarBackgroundColor,
                selectedPageDecoration: widget.selectedPageDecoration,
                semanticLabels: widget.semanticLabels,
                onPageChanged: (page) async {
                  await pdfController.animateToPage(pageNumber: page);
                  setState(() {
                    currentPage = page;
                  });
                },
              ),
            ),
          ),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          left: isSidebarOpen ? widget.sidebarWidth : 0,
          top: 20,
          child: Focus(
            focusNode: _toggleButtonFocusNode,
            child: Tooltip(
              message: widget.semanticLabels.toggleSidebar,
              child: Semantics(
                button: true,
                label: widget.semanticLabels.toggleSidebar,
                toggled: isSidebarOpen,
                child: GestureDetector(
                  onTap: () {
                    final opening = !isSidebarOpen;
                    setState(() {
                      isSidebarOpen = opening;
                    });
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (opening) {
                        _sidebarFocusNode.requestFocus();
                      } else {
                        _toggleButtonFocusNode.requestFocus();
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(top: 30),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(8),
                          bottomRight: Radius.circular(8),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(25),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ExcludeSemantics(
                        child: Icon(
                          isSidebarOpen ? Icons.chevron_left : Icons.chevron_right,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
          ],
        ),
      ),
      ),
    );
  }
}

class _NextPageIntent extends Intent {
  const _NextPageIntent();
}

class _PreviousPageIntent extends Intent {
  const _PreviousPageIntent();
}
