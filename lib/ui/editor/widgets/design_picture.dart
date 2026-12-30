import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_design.dart';
import '../view_models/page_ink.dart';
import '../view_models/page_pictures.dart';
import 'page_overview.dart';

/// A small, still picture of a saved page design: its paper, pictures, text
/// and ink, read with [load].
class DesignPicture extends StatefulWidget {
  const DesignPicture({super.key, required this.design, required this.load});

  final PageDesign design;
  final Future<PageDesignContent> Function(String id) load;

  @override
  State<DesignPicture> createState() => _DesignPictureState();
}

class _DesignPictureState extends State<DesignPicture> {
  PageInk? _page;
  PagePictures? _pictures;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void didUpdateWidget(DesignPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.design.id != widget.design.id) {
      _letGo();
      unawaited(_read());
    }
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  void _letGo() {
    _page?.dispose();
    _pictures?.dispose();
    _page = null;
    _pictures = null;
  }

  Future<void> _read() async {
    final design = widget.design;
    final content = await widget.load(design.id);
    if (!mounted || design.id != widget.design.id) return;
    setState(() {
      _pictures = PagePictures((fileId) async {
        final file = content.files[fileId];
        if (file == null) throw StateError('The design has no file $fileId');
        // Small, as the picture is.
        final codec = await ui.instantiateImageCodec(
          Uint8List.fromList(file.bytes),
          targetWidth: 400,
          allowUpscaling: false,
        );
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      });
      _page = PageInk(
        design.id,
        content.strokes,
        images: content.images,
        texts: content.texts,
        paper: design.paper,
        width: design.width,
        height: design.height,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final design = widget.design;
    return ExcludeSemantics(
      child: switch ((_page, _pictures)) {
        (final page?, final pictures?) => ListenableBuilder(
          // Pictures load after the rest.
          listenable: pictures,
          builder: (context, _) =>
              PageThumbnail(page: page, pictures: pictures),
        ),
        _ => AspectRatio(
          aspectRatio: design.width / design.height,
          child: Material(color: Color(design.paper.color), elevation: 1),
        ),
      },
    );
  }
}
