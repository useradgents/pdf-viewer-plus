import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pdf_viewer_plus/src/pdf_semantic_labels.dart';
import 'package:pdf_viewer_plus/src/pdf_thumbnail_viewer.dart';
import 'package:pdf_viewer_plus/src/pdf_utils.dart';
import 'package:pdf_viewer_plus/src/zoom_hint_overlay.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

const double _kDoubleTapZoomScale = 2.5;

/// A widget that displays a PDF with a thumbnail sidebar for navigation.
///
/// This widget combines a PDF viewer with a sidebar that shows thumbnails
/// of all pages. Users can navigate through the PDF by swiping or
/// by tapping on thumbnails in the sidebar.
///
/// Rendering is backed by pdfrx (PDFium), with page preloading and
/// progressive rendering.
class PdfViewer extends StatefulWidget {
  /// Path to a PDF file. Can be a URL (starting with http:// or https://) or an asset path.
  ///
  /// Provide either [pdfPath] or [pdfData], but not both.
  final String? pdfPath;

  /// Raw bytes of a PDF document, displayed directly without any path or URL.
  ///
  /// Provide either [pdfPath] or [pdfData], but not both.
  final Uint8List? pdfData;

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

  /// How panning is constrained while dragging the document.
  ///
  /// Defaults to [PanAxis.free] (pan in any direction). Use [PanAxis.aligned]
  /// to lock each gesture to its dominant axis — vertical scrolling stays
  /// perfectly vertical, while horizontal panning remains available when
  /// zoomed in.
  final PanAxis panAxis;

  /// Background color shown behind and between the pages.
  ///
  /// Defaults to [Colors.grey].
  final Color backgroundColor;

  /// Called when the viewer's vertical scroll offset changes (in view pixels,
  /// 0 = top of the document). Useful to collapse/expand surrounding chrome
  /// (header, toolbar) while the user reads.
  final ValueChanged<double>? onScroll;

  /// Called when the document fails to load or parse.
  ///
  /// Fires for every failure path — a network/asset load error, or a corrupt
  /// or encrypted PDF that fails inside the renderer. Use it to log the error
  /// or surface an app-level message (e.g. a snackbar). The viewer still shows
  /// its own error state (see [errorBuilder]); this callback is purely a hook.
  final void Function(Object error)? onError;

  /// Builds the widget shown when the document fails to load or parse.
  ///
  /// Receives the [error] that caused the failure. When null, a default error
  /// state is shown: a centred icon above [PdfSemanticLabels.loadingDocumentError],
  /// so the message is visible on screen and announced by screen readers.
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  /// Semantic labels used for accessibility (screen readers).
  final PdfSemanticLabels semanticLabels;

  /// Controller driving the document's scroll and zoom.
  ///
  /// When null the viewer creates and owns its own. Supply one to read or
  /// change the reading position from outside the viewer — jumping to a page
  /// from a table of contents, restoring a saved position, or forwarding a
  /// drag that started on surrounding chrome (a collapsing header) into the
  /// document, which the viewer cannot receive itself because those gestures
  /// never reach its box.
  ///
  /// The controller attaches to whichever viewer mounts last, so never share
  /// a single instance between two simultaneously mounted [PdfViewer]s. It
  /// needs no disposal: it detaches itself when the viewer is disposed.
  ///
  /// Read once, when the viewer is first built: swapping it on a later rebuild
  /// has no effect (give the viewer a new [Key] instead).
  ///
  /// Its members throw until the document is ready — guard with
  /// [rx.PdfViewerController.isReady].
  final rx.PdfViewerController? controller;

  /// Whether the user can select text in the document (long-press / drag).
  ///
  /// Defaults to false: pdfrx's selection painting crashes with
  /// `Bad state: No element` on pages whose text layer has no fragments
  /// (`PdfPageText.getFragmentIndexForTextIndex`). Only enable it for
  /// documents you know carry a proper text layer.
  final bool enableTextSelection;

  /// Creates a PdfViewer widget.
  ///
  /// Provide exactly one PDF source:
  /// - [pdfPath]: a URL (starting with http:// or https://) or an asset path.
  /// - [pdfData]: the raw bytes of the PDF document.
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
  /// The [panAxis] parameter constrains panning (e.g. [PanAxis.aligned] locks
  /// each gesture to its dominant axis). Defaults to [PanAxis.free].
  ///
  /// The [backgroundColor] parameter sets the color behind and between the
  /// pages. Defaults to [Colors.grey].
  ///
  /// The [onScroll] callback reports the vertical scroll offset (in view
  /// pixels, 0 = top), e.g. to collapse surrounding chrome while reading.
  ///
  /// The [onError] callback is invoked when the document fails to load or
  /// parse (network/asset error or corrupt/encrypted PDF).
  ///
  /// The [errorBuilder] parameter customises the widget shown on failure.
  /// Defaults to a centred icon with a visible, screen-reader-announced message.
  ///
  /// The [semanticLabels] parameter allows customising the labels announced by
  /// screen readers (VoiceOver / TalkBack). Defaults to English labels.
  ///
  /// The [controller] parameter lets the caller drive the scroll/zoom position
  /// (e.g. go to a page, or forward a drag from a surrounding header). When
  /// null, the viewer creates its own.
  ///
  /// The [enableTextSelection] parameter enables text selection. Defaults to
  /// false (see the field documentation for why).
  const PdfViewer({
    super.key,
    this.pdfPath,
    this.pdfData,
    this.initialSidebarOpen = false,
    this.sidebarWidth = 160,
    this.thumbnailHeight = 150,
    this.sidebarBackgroundColor = Colors.grey,
    this.selectedPageDecoration,
    this.showZoomHint = true,
    this.initialPage = 1,
    this.showPageIndicator = true,
    this.onPageChanged,
    this.panAxis = PanAxis.free,
    this.backgroundColor = Colors.grey,
    this.onScroll,
    this.onError,
    this.errorBuilder,
    this.semanticLabels = const PdfSemanticLabels(),
    this.controller,
    this.enableTextSelection = false,
  }) : assert(
         pdfPath != null || pdfData != null,
         'Either pdfPath or pdfData must be provided.',
       ),
       assert(
         pdfPath == null || pdfData == null,
         'Provide only one of pdfPath or pdfData, not both.',
       );

  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> {
  late bool isSidebarOpen;

  /// The caller's controller when one was supplied, otherwise our own.
  late final rx.PdfViewerController pdfController = widget.controller ?? rx.PdfViewerController();
  late int currentPage;
  late bool isPdfLoading;
  late bool showZoomHint;
  int pageCount = 0;

  /// The error that caused loading/parsing to fail, or null while healthy.
  Object? _loadError;

  /// Whether [PdfViewer.onError] has already fired for the current failure, so
  /// it is reported at most once.
  bool _errorNotified = false;

  Uint8List? pdfBytes;
  final FocusNode _sidebarFocusNode = FocusNode();
  final FocusNode _toggleButtonFocusNode = FocusNode();

  // Double-tap zoom
  TapDownDetails? _doubleTapDetails;

  /// Zoom that fits the page to the view, captured when the viewer is ready.
  /// Used as the double-tap toggle baseline.
  double _fitZoom = 1;

  /// Last scroll offset reported through [PdfViewer.onScroll].
  double _lastReportedScrollOffset = 0;

  @override
  void initState() {
    super.initState();
    currentPage = widget.initialPage;
    isPdfLoading = true;
    showZoomHint = widget.showZoomHint;
    isSidebarOpen = widget.initialSidebarOpen;
    pdfController.addListener(_notifyScroll);
    _loadPdfData();
  }

  @override
  void dispose() {
    pdfController.removeListener(_notifyScroll);
    _sidebarFocusNode.dispose();
    _toggleButtonFocusNode.dispose();
    super.dispose();
  }

  void _notifyScroll() {
    final onScroll = widget.onScroll;
    if (onScroll == null) return;
    // The controller's matrix translates the document within the view: as the
    // user scrolls down, the vertical translation goes negative.
    final offset = -pdfController.value.getTranslation().y;
    if ((offset - _lastReportedScrollOffset).abs() < 0.5) return;
    _lastReportedScrollOffset = offset;
    onScroll(offset);
  }

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  void _onDoubleTap() {
    if (isPdfLoading) return;
    final position = _doubleTapDetails?.localPosition;
    if (position == null) return;

    final isZoomedIn = pdfController.currentZoom > _fitZoom * 1.05;
    pdfController.zoomOnLocalPosition(
      localPosition: position,
      newZoom: isZoomedIn ? _fitZoom : _fitZoom * _kDoubleTapZoomScale,
    );
  }

  void _goToRelativePage(int delta) {
    // Ignore keyboard navigation until the document is ready (pageCount is 0
    // and the controller is not yet attached to a viewer).
    if (isPdfLoading || pageCount == 0) return;
    final target = currentPage + delta;
    if (target < 1 || target > pageCount) return;
    pdfController.goToPage(pageNumber: target);
  }

  /// Invokes [PdfViewer.onError] at most once for the current failure. Deferred
  /// to after the frame so it is safe to call from within [build] (e.g. from
  /// pdfrx's error banner builder).
  void _scheduleErrorNotification(Object error) {
    if (_errorNotified) return;
    _errorNotified = true;
    debugPrint('Error loading PDF: $error');
    final onError = widget.onError;
    if (onError == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => onError(error));
  }

  /// Records [error] as the current failure, notifies [PdfViewer.onError] once,
  /// and shows the error state. Used by the byte-loading path.
  void _reportError(Object error) {
    _scheduleErrorNotification(error);
    if (mounted && _loadError == null) {
      setState(() => _loadError = error);
    }
  }

  /// Loads the PDF bytes once, shared by the viewer and the thumbnail sidebar.
  Future<void> _loadPdfData() async {
    try {
      // Use the raw bytes directly when provided, otherwise load from path/URL.
      final bytes = widget.pdfData ?? await PdfUtils.loadPDF(widget.pdfPath!);
      if (mounted) {
        setState(() => pdfBytes = bytes);
      }
    } catch (e) {
      _reportError(e);
    }
  }

  /// The error state: a custom [PdfViewer.errorBuilder] when provided, otherwise
  /// a centred icon above the visible, screen-reader-announced error message.
  Widget _buildError(BuildContext context, Object error) {
    final custom = widget.errorBuilder?.call(context, error);
    if (custom != null) return custom;
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                widget.semanticLabels.loadingDocumentError,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _loadError;
    if (error != null) {
      return _buildError(context, error);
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
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            const _NextPageIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            const _PreviousPageIntent(),
      },
      child: Actions(
        actions: {
          _NextPageIntent: CallbackAction<_NextPageIntent>(
            onInvoke: (_) => _goToRelativePage(1),
          ),
          _PreviousPageIntent: CallbackAction<_PreviousPageIntent>(
            onInvoke: (_) => _goToRelativePage(-1),
          ),
        },
        child: Focus(
          autofocus: true,
          // Clip to the viewer's bounds so the closed sidebar (translated
          // off-screen to the left) is never painted outside the widget,
          // e.g. during a page pop transition.
          child: ClipRect(
            child: Stack(
              children: [
                const VerticalDivider(width: 1),
                Stack(
                  children: [
                    RepaintBoundary(
                      child: GestureDetector(
                      onDoubleTapDown: _onDoubleTapDown,
                      onDoubleTap: _onDoubleTap,
                      child: rx.PdfViewer.data(
                        pdfBytes!,
                        sourceName: widget.pdfPath ?? 'pdf-data',
                        controller: pdfController,
                        initialPageNumber: widget.initialPage,
                        params: rx.PdfViewerParams(
                          margin: 10,
                          panAxis: widget.panAxis,
                          backgroundColor: widget.backgroundColor,
                          // Preload pages up to 2 viewport-heights away.
                          verticalCacheExtent: 2,
                          textSelectionParams: rx.PdfTextSelectionParams(
                            enabled: widget.enableTextSelection,
                          ),
                          // Funnel parse/render failures (corrupt or encrypted PDFs)
                          // into the same error state and onError callback as load
                          // failures, so both look and behave identically.
                          errorBannerBuilder:
                              (context, error, stackTrace, documentRef) {
                                _scheduleErrorNotification(error);
                                return _buildError(context, error);
                              },
                          onViewerReady: (document, controller) {
                            _fitZoom = controller.currentZoom;
                            if (!mounted) return;
                            setState(() {
                              isPdfLoading = false;
                              pageCount = document.pages.length;
                            });
                            debugPrint(
                              'PDF loaded with ${document.pages.length} pages.',
                            );
                          },
                          onPageChanged: (page) {
                            if (page == null || !mounted) return;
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
                    ),
                    ),
                    if (isPdfLoading)
                      Center(
                        child: Semantics(
                          label: widget.semanticLabels.loadingDocument,
                          child: const CircularProgressIndicator(),
                        ),
                      ),
                    if (!isPdfLoading &&
                        showZoomHint &&
                        !MediaQuery.of(context).disableAnimations)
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
                    if (!isPdfLoading &&
                        widget.showPageIndicator &&
                        pageCount > 0)
                      Positioned(
                        bottom: 16,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: ExcludeSemantics(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$currentPage / $pageCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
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
                          await pdfController.goToPage(pageNumber: page);
                          if (!mounted) return;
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
                                  isSidebarOpen
                                      ? Icons.chevron_left
                                      : Icons.chevron_right,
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
