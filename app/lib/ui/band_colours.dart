import 'package:flutter/widgets.dart';

import '../bands.dart';
import '../theme.dart';

/// The one band colour scale: every place a band is shown (Grades, the goal
/// sheet, the Welcome swatches, the band editor) takes its colour from here,
/// so a band never reads two ways on two screens.
///
/// Below the pass mark is red. The four passing bands each get their own hue
/// family, so no two of them read as shades of one colour:
///
///  * Pass: slate, the palette's muted grey.
///  * Credit: steel teal, a greyed blue-green between slate and green.
///  * Distinction: leaf green, the palette's green turned towards yellow.
///  * High Distinction: the palette's green itself, a blue jade.
///
/// They also climb in brightness, the same way in both themes: Pass is the
/// quietest, High Distinction the brightest. By day that means Pass is a
/// dark slate and each step is lighter; after dark Pass is a dim slate and
/// each step lifts towards the light ink. Every stop stays dark enough to
/// read as text on the white card by day and light enough on the navy card
/// after dark, so a band's name can always be written in its colour.
///
/// Every stop is a palette token moved to a set brightness (and, for Credit
/// and Distinction, turned a little round the colour wheel), so each theme's
/// stops follow its own tokens.
///
/// With more than four passing bands, the extra bands fall evenly between the
/// stops; with fewer, they take stops spread from Pass to High Distinction.
///
/// Without bands there are no steps to show, so this keeps [gradeColour]'s
/// three: red, ink, green.
Color bandColour(double percent, List<GradeBand> bands) {
  if (bands.length < 2) return gradeColour(percent, bands);
  if (percent + 1e-9 < bands[1].min) return C.red;
  final passing = bands.length - 1;
  if (passing <= 1) return C.green;
  final band = bandFor(percent, bands);
  final rank = band == null ? 0 : bands.indexOf(band) - 1;
  final stops = _stops;
  final at = rank / (passing - 1) * (stops.length - 1);
  final lo = at.floor().clamp(0, stops.length - 1);
  final hi = at.ceil().clamp(0, stops.length - 1);
  return Color.lerp(stops[lo], stops[hi], at - lo)!;
}

/// The colour of one band, by its own lower bound.
Color colourOfBand(GradeBand band, List<GradeBand> bands) =>
    bandColour(band.min, bands);

/// The four passing stops, lowest first. See [bandColour]. The numbers are
/// relative luminance: by day they rise from 0.055 to the green's own 0.25,
/// after dark from 0.18 to the green's 0.40.
List<Color> get _stops {
  final palette = C.palette;
  if (identical(palette, _stopsFor)) return _cached;
  final night = palette.dark;
  _stopsFor = palette;
  return _cached = [
    _atLuminance(C.muted, night ? .18 : .055),
    _atLuminance(
      Color.lerp(C.muted, C.green, .5)!,
      night ? .24 : .10,
      turn: 30,
      saturation: .3,
    ),
    _atLuminance(C.green, night ? .30 : .14, turn: -38, saturation: .6),
    C.green,
  ];
}

Palette? _stopsFor;
List<Color> _cached = const [];

/// [colour] turned [turn] degrees round the wheel, optionally re-saturated,
/// with its lightness set so its relative luminance is [target].
Color _atLuminance(
  Color colour,
  double target, {
  double turn = 0,
  double? saturation,
}) {
  var hsl = HSLColor.fromColor(colour);
  hsl = hsl.withHue((hsl.hue + turn) % 360);
  if (saturation != null) hsl = hsl.withSaturation(saturation);
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 30; i++) {
    final mid = (lo + hi) / 2;
    if (hsl.withLightness(mid).toColor().computeLuminance() < target) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return hsl.withLightness(lo).toColor();
}

/// A band's lower bound, written the one way the app writes it everywhere:
/// "75%+". Bands are stored as floors, so the floor is what is shown.
String bandFloor(GradeBand band) => '${trimBound(band.min)}%+';

/// The small block that stands for a band wherever one is listed.
class BandSwatch extends StatelessWidget {
  const BandSwatch(
    this.colour, {
    super.key,
    this.width = 14,
    this.height = 8,
  });

  final Color colour;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, height: height, child: ColoredBox(color: colour));
}
