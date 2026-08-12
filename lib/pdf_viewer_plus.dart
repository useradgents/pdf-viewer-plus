// Created by UserAgents on 02/04/2025.
// Copyright © 2025 UserAgents. All rights reserved.
//
// This file is part of the pdf_viewer_plus package, developed by UserAgents.
//
// pdf_viewer_plus is an open-source Flutter package designed for seamless PDF reading
// with thumbnail navigation. For more details, visit: https://pub.dev/packages/pdf_viewer_plus
//
// Licensed under the MIT License. See LICENSE file for details.
//

/// A Flutter package for displaying PDF documents with enhanced features.
///
/// This package provides a comprehensive solution for viewing PDF files in Flutter
/// applications with an integrated sidebar showing thumbnails for easy navigation.
library;

export 'pdf_flow_view.dart';
export 'pdf_viewer.dart';
// Re-exported so callers can build a controller for [PdfViewer.controller]
// without taking a direct dependency on pdfrx. Narrowed with `show`: pdfrx has
// its own `PdfViewer`, which would collide with ours.
export 'package:pdfrx/pdfrx.dart' show PdfViewerController;
export 'src/pdf_semantic_labels.dart';
