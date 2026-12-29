import 'package:material_ui/material_ui.dart';

import '../../domain/models/picture_place.dart';

/// A picture filling the room it's given with the part of it that [place]
/// says, or showing whole in it.
class PlacedPicture extends StatelessWidget {
  const PlacedPicture({
    super.key,
    required this.image,
    this.place = PicturePlace.middle,
  });

  final ImageProvider image;
  final PicturePlace place;

  @override
  Widget build(BuildContext context) {
    final at = place.whole ? Alignment.center : Alignment(place.x, place.y);
    final picture = Image(
      image: image,
      fit: place.whole ? BoxFit.contain : BoxFit.cover,
      alignment: at,
      // One that's gone leaves what's behind it showing.
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
    if (place.whole || place.zoom == 1) return picture;
    // The point that stays put when it grows is where it's aligned, so its
    // sides are where PicturePlace.rectIn has them.
    return ClipRect(
      child: Transform.scale(scale: place.zoom, alignment: at, child: picture),
    );
  }
}
