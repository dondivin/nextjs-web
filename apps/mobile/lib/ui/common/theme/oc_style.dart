/// The 6 surface styles of the design (picker on F5, `data-st`; docs/MOBILE-APP-DESIGN.md §4.3).
/// A style changes only how surfaces are drawn, never the layout or the colours themselves.
enum OcStyle {
  flat('flat', 'Flat', 'Clean, quiet surfaces'),
  glass('glass', 'Glass', 'Frosted layers over colour'),
  clay('clay', 'Clay', 'Soft, puffy, touchable'),
  soft('soft', 'Soft UI', 'Shapes pressed from the surface'),
  bold('brutal', 'Bold', 'Hard edges, solid shadows'),
  aurora('aurora', 'Aurora', 'Moving colour behind glass');

  const OcStyle(this.id, this.label, this.subtitle);

  /// The design's id (`data-st`), also what is saved on the device.
  final String id;
  final String label;
  final String subtitle;

  bool get isGlassy => this == glass || this == aurora;

  static OcStyle fromId(String? id) => values.firstWhere((s) => s.id == id, orElse: () => flat);
}
