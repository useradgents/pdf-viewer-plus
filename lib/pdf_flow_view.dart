import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf_viewer_plus/src/pdf_utils.dart';
import 'package:pdfrx/pdfrx.dart' hide PdfViewer;

/// A "reading flow" PDF widget that lays out every page as a vertical column
/// of images, sized to the height of its content and **without any internal
/// scrolling of its own**.
///
/// Unlike [PdfViewer] — which is an interactive viewer that owns its own
/// scroll and pinch-to-zoom — [PdfFlowView] is a static, content-sized block
/// meant to be dropped inside a scrolling parent (e.g. a [CustomScrollView]
/// via a [SliverToBoxAdapter], or a [ListView]/[SingleChildScrollView]). The
/// parent handles all scrolling; this widget never steals the gesture. This is
/// the PDF counterpart of a content-sized WebView with internal scrolling
/// disabled.
///
/// Pages are rendered lazily: each page slot decodes its image only when it
/// becomes (close to) visible in the parent viewport, showing a placeholder
/// until then, and releases the decoded image again once it scrolls far
/// enough off screen. Visibility is derived from the nearest ancestor
/// [Scrollable]; if there is none, every page is rendered.
class PdfFlowView extends StatefulWidget {
  /// Raw bytes of a PDF document, displayed directly without any path or URL.
  ///
  /// Provide either [pdfData] or [pdfPath], but not both.
  final Uint8List? pdfData;

  /// Path to a PDF file. Can be a URL (starting with http:// or https://) or an
  /// asset path.
  ///
  /// Provide either [pdfData] or [pdfPath], but not both.
  final String? pdfPath;

  /// Vertical space inserted between consecutive pages.
  final double pageSpacing;

  /// Padding around the whole column of pages.
  final EdgeInsets padding;

  /// Background color used behind pages and by the default placeholder.
  final Color? backgroundColor;

  /// Called when a page is tapped. The page number is 1-indexed.
  ///
  /// An app typically uses this to open the interactive [PdfViewer] (zoom).
  final void Function(int page)? onPageTap;

  /// Builds the placeholder shown for a page (1-indexed) while it is not yet
  /// rendered. Defaults to a plain grey skeleton.
  final Widget Function(BuildContext context, int page)? pagePlaceholderBuilder;

  /// How far outside the visible viewport (in logical pixels) a page is still
  /// considered "visible" and kept rendered. Larger values pre-render more
  /// pages ahead of scrolling at the cost of memory.
  final double cacheExtent;

  /// Called when the document fails to load or parse (network/asset error or a
  /// corrupt/encrypted PDF). Use it to log the error or surface an app-level
  /// message. The widget still shows its own error state (see [errorBuilder]).
  final void Function(Object error)? onError;

  /// Builds the widget shown when the document fails to load or parse.
  ///
  /// Receives the [error] that caused the failure. When null, a default error
  /// state is shown (a centred error icon).
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  /// Creates a [PdfFlowView].
  ///
  /// Provide exactly one PDF source:
  /// - [pdfData]: the raw bytes of the PDF document.
  /// - [pdfPath]: a URL (starting with http:// or https://) or an asset path.
  const PdfFlowView({
    super.key,
    this.pdfData,
    this.pdfPath,
    this.pageSpacing = 8,
    this.padding = EdgeInsets.zero,
    this.backgroundColor,
    this.onPageTap,
    this.pagePlaceholderBuilder,
    this.cacheExtent = 600,
    this.onError,
    this.errorBuilder,
  }) : assert(
         pdfPath != null || pdfData != null,
         'Either pdfPath or pdfData must be provided.',
       ),
       assert(
         pdfPath == null || pdfData == null,
         'Provide only one of pdfPath or pdfData, not both.',
       );

  @override
  State<PdfFlowView> createState() => _PdfFlowViewState();
}

class _PdfFlowViewState extends State<PdfFlowView> {
  PdfDocument? _document;
  List<Size> _pageSizes = const [];

  /// The error that caused loading to fail, or null while healthy.
  Object? _loadError;

  ScrollableState? _scrollable;
  final Set<int> _visiblePages = <int>{};
  bool _visibilityUpdateScheduled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newScrollable = Scrollable.maybeOf(context);
    if (newScrollable != _scrollable) {
      _scrollable?.position.removeListener(_scheduleVisibilityUpdate);
      _scrollable = newScrollable;
      _scrollable?.position.addListener(_scheduleVisibilityUpdate);
      _scheduleVisibilityUpdate();
    }
  }

  @override
  void dispose() {
    _scrollable?.position.removeListener(_scheduleVisibilityUpdate);
    _document?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final document = await PdfUtils.openDocument(
        pdfData: widget.pdfData,
        pdfPath: widget.pdfPath,
      );
      final sizes = PdfUtils.getPageSizes(document);
      if (!mounted) {
        await document.dispose();
        return;
      }
      setState(() {
        _document = document;
        _pageSizes = sizes;
      });
      _scheduleVisibilityUpdate();
    } catch (e) {
      debugPrint('Error loading PDF: $e');
      widget.onError?.call(e);
      if (mounted) {
        setState(() => _loadError = e);
      }
    }
  }

  /// Available width for a page after removing horizontal padding.
  double _availableWidth(double totalWidth) =>
      (totalWidth - widget.padding.horizontal).clamp(0.0, double.infinity);

  /// Height of the slot for page [index] given the available width.
  double _slotHeight(int index, double availableWidth) {
    final size = _pageSizes[index];
    if (size.width <= 0) return availableWidth;
    return availableWidth * (size.height / size.width);
  }

  /// Coalesces visibility recomputation to at most once per frame so a burst of
  /// scroll notifications does not trigger repeated layout reads.
  void _scheduleVisibilityUpdate() {
    if (_visibilityUpdateScheduled || !mounted) return;
    _visibilityUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityUpdateScheduled = false;
      _updateVisibility();
    });
  }

  void _updateVisibility() {
    if (!mounted || _pageSizes.isEmpty) return;

    final newVisible = <int>{};
    final scrollable = _scrollable;
    final box = context.findRenderObject();

    if (scrollable == null || box is! RenderBox || !box.hasSize) {
      // No scrolling ancestor (or not laid out yet): render everything.
      for (var i = 1; i <= _pageSizes.length; i++) {
        newVisible.add(i);
      }
    } else {
      final viewport = scrollable.context.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;

      final availableWidth = _availableWidth(box.size.width);
      final myTop = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      final viewportHeight = viewport.size.height;

      var cursor = widget.padding.top;
      for (var i = 0; i < _pageSizes.length; i++) {
        final height = _slotHeight(i, availableWidth);
        final top = myTop + cursor;
        final bottom = top + height;
        final isVisible =
            bottom >= -widget.cacheExtent &&
            top <= viewportHeight + widget.cacheExtent;
        if (isVisible) newVisible.add(i + 1);
        cursor += height + widget.pageSpacing;
      }
    }

    if (!setEquals(newVisible, _visiblePages)) {
      setState(() {
        _visiblePages
          ..clear()
          ..addAll(newVisible);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color background = widget.backgroundColor ?? Colors.transparent;

    final error = _loadError;
    if (error != null) {
      final custom = widget.errorBuilder?.call(context, error);
      return ColoredBox(
        color: background,
        child: Padding(
          padding: widget.padding,
          child:
              custom ??
              const Center(child: Icon(Icons.error_outline, size: 48)),
        ),
      );
    }

    if (_document == null || _pageSizes.isEmpty) {
      // Content-sized loading state: a single-page-ish placeholder block.
      return ColoredBox(
        color: background,
        child: Padding(
          padding: widget.padding,
          child: const SizedBox(
            height: 240,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      );
    }

    return ColoredBox(
      color: background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = _availableWidth(constraints.maxWidth);
          final pixelRatio = MediaQuery.of(context).devicePixelRatio;

          final children = <Widget>[];
          for (var i = 0; i < _pageSizes.length; i++) {
            final pageNumber = i + 1;
            if (i > 0) {
              children.add(SizedBox(height: widget.pageSpacing));
            }
            children.add(
              _PdfFlowPage(
                document: _document!,
                pageNumber: pageNumber,
                width: availableWidth,
                height: _slotHeight(i, availableWidth),
                pixelRatio: pixelRatio,
                visible: _visiblePages.contains(pageNumber),
                backgroundColor: widget.backgroundColor,
                placeholderBuilder: widget.pagePlaceholderBuilder,
                onTap: widget.onPageTap == null
                    ? null
                    : () => widget.onPageTap!(pageNumber),
              ),
            );
          }

          return Padding(
            padding: widget.padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          );
        },
      ),
    );
  }
}

/// A single page slot in a [PdfFlowView].
///
/// Renders its page image only while [visible] is true, and drops the decoded
/// bytes when it becomes invisible again to keep memory bounded.
class _PdfFlowPage extends StatefulWidget {
  final PdfDocument document;
  final int pageNumber;
  final double width;
  final double height;
  final double pixelRatio;
  final bool visible;
  final Color? backgroundColor;
  final Widget Function(BuildContext context, int page)? placeholderBuilder;
  final VoidCallback? onTap;

  const _PdfFlowPage({
    required this.document,
    required this.pageNumber,
    required this.width,
    required this.height,
    required this.pixelRatio,
    required this.visible,
    required this.backgroundColor,
    required this.placeholderBuilder,
    required this.onTap,
  });

  @override
  State<_PdfFlowPage> createState() => _PdfFlowPageState();
}

class _PdfFlowPageState extends State<_PdfFlowPage> {
  ui.Image? _image;
  bool _rendering = false;

  @override
  void initState() {
    super.initState();
    if (widget.visible) _render();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _releaseImage() {
    _image?.dispose();
    _image = null;
  }

  @override
  void didUpdateWidget(_PdfFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final sizeChanged =
        oldWidget.width != widget.width ||
        oldWidget.height != widget.height ||
        oldWidget.pixelRatio != widget.pixelRatio;

    if (!widget.visible) {
      // Went off screen: release the decoded image.
      if (_image != null) {
        setState(_releaseImage);
      }
      return;
    }

    // Visible: (re)render if we have no image, or if the target size changed
    // (so the image stays sharp after a layout change).
    if (_image == null || sizeChanged) {
      if (sizeChanged) _releaseImage();
      _render();
    }
  }

  Future<void> _render() async {
    if (_rendering) return;
    if (widget.width <= 0 || widget.height <= 0) return;
    _rendering = true;
    try {
      final image = await PdfUtils.renderPage(
        widget.document,
        widget.pageNumber,
        width: widget.width * widget.pixelRatio,
        height: widget.height * widget.pixelRatio,
      );
      if (mounted && widget.visible && image != null) {
        setState(() {
          _releaseImage();
          _image = image;
        });
      } else {
        image?.dispose();
      }
    } catch (e) {
      debugPrint('Error rendering PDF page ${widget.pageNumber}: $e');
    } finally {
      _rendering = false;
    }
  }

  Widget _buildPlaceholder(BuildContext context) {
    final custom = widget.placeholderBuilder?.call(context, widget.pageNumber);
    if (custom != null) return custom;
    return ColoredBox(color: widget.backgroundColor ?? const Color(0xFFE0E0E0));
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final Widget content = image != null
        ? RawImage(
            image: image,
            width: widget.width,
            height: widget.height,
            fit: BoxFit.fill,
          )
        : _buildPlaceholder(context);

    return GestureDetector(
      onTap: widget.onTap,
      child: Semantics(
        button: widget.onTap != null,
        image: true,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: content,
        ),
      ),
    );
  }
}
