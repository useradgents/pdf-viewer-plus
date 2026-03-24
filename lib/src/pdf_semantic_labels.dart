/// Configurable semantic labels for accessibility in the PDF viewer.
///
/// All labels have English defaults. Pass a custom instance to [PdfViewer]
/// to localise or override the announcements made by screen readers.
class PdfSemanticLabels {
  final String toggleSidebar;
  final String Function(int page, int pageCount) pageLabel;
  final String zoomHint;
  final String loadingDocument;
  final String loadingThumbnails;
  final String thumbnailList;
  final String loadingThumbnailsError;
  final String loadingDocumentError;

  const PdfSemanticLabels({
    this.toggleSidebar = 'Toggle thumbnail sidebar',
    this.pageLabel = _defaultPageLabel,
    this.zoomHint = 'Pinch to zoom to enlarge the document',
    this.loadingDocument = 'Loading PDF document',
    this.loadingThumbnails = 'Loading thumbnails',
    this.thumbnailList = 'PDF page thumbnails',
    this.loadingThumbnailsError = 'Error loading thumbnails',
    this.loadingDocumentError = 'Error loading PDF document',
  });

  static String _defaultPageLabel(int page, int pageCount) => 'Page $page of $pageCount';
}
