/// The groups the shapes are picked from, in order.
enum ShapeGroup {
  lines('Lines and arrows'),
  basic('Basic shapes'),
  solids('3D'),
  math('Graphs and math'),
  symbols('Symbols'),
  diagrams('Science and diagrams');

  const ShapeGroup(this.label);

  final String label;
}

/// The shapes the shapes tool draws. Stored by name, so values can be added
/// but never renamed.
enum ShapeKind {
  line('Line', ShapeGroup.lines),
  arrow('Arrow', ShapeGroup.lines),
  doubleArrow('Double arrow', ShapeGroup.lines),
  curvedArrow('Curved arrow', ShapeGroup.lines),
  elbowArrow('Elbow arrow', ShapeGroup.lines),
  wave('Wavy line', ShapeGroup.lines),
  zigzag('Zigzag', ShapeGroup.lines),

  rectangle('Rectangle', ShapeGroup.basic),
  roundedRectangle('Rounded rectangle', ShapeGroup.basic),
  ellipse('Ellipse', ShapeGroup.basic),
  triangle('Triangle', ShapeGroup.basic),
  rightTriangle('Right triangle', ShapeGroup.basic),
  diamond('Diamond', ShapeGroup.basic),
  parallelogram('Parallelogram', ShapeGroup.basic),
  trapezoid('Trapezoid', ShapeGroup.basic),
  pentagon('Pentagon', ShapeGroup.basic),
  hexagon('Hexagon', ShapeGroup.basic),
  octagon('Octagon', ShapeGroup.basic),
  semicircle('Half circle', ShapeGroup.basic),
  quarterCircle('Quarter circle', ShapeGroup.basic),

  cube('Box', ShapeGroup.solids),
  cylinder('Cylinder', ShapeGroup.solids),
  cone('Cone', ShapeGroup.solids),
  pyramid('Pyramid', ShapeGroup.solids),
  prism('Prism', ShapeGroup.solids),
  sphere('Sphere', ShapeGroup.solids),

  axes('Graph', ShapeGroup.math),
  crossAxes('Graph with four quadrants', ShapeGroup.math),
  spaceAxes('3D graph', ShapeGroup.math),
  numberLine('Number line', ShapeGroup.math),
  parabola('Parabola', ShapeGroup.math),
  sineCurve('Sine curve', ShapeGroup.math),
  bellCurve('Bell curve', ShapeGroup.math),
  bracket('Bracket', ShapeGroup.math),
  brace('Curly bracket', ShapeGroup.math),
  table('Table', ShapeGroup.math),
  venn('Venn diagram', ShapeGroup.math),

  star('Star', ShapeGroup.symbols),
  fourPointStar('Four-point star', ShapeGroup.symbols),
  sixPointStar('Six-point star', ShapeGroup.symbols),
  burst('Burst', ShapeGroup.symbols),
  heart('Heart', ShapeGroup.symbols),
  crescent('Crescent', ShapeGroup.symbols),
  cloud('Cloud', ShapeGroup.symbols),
  speechBubble('Speech bubble', ShapeGroup.symbols),
  lightning('Lightning', ShapeGroup.symbols),
  drop('Drop', ShapeGroup.symbols),
  plus('Plus', ShapeGroup.symbols),
  checkMark('Check mark', ShapeGroup.symbols),
  blockArrow('Block arrow', ShapeGroup.symbols),
  doubleBlockArrow('Double block arrow', ShapeGroup.symbols),
  chevron('Chevron', ShapeGroup.symbols),
  gear('Gear', ShapeGroup.symbols),
  infinity('Infinity', ShapeGroup.symbols),
  spiral('Spiral', ShapeGroup.symbols),

  pill('Start or end', ShapeGroup.diagrams),
  document('Document', ShapeGroup.diagrams),
  note('Note', ShapeGroup.diagrams),
  flask('Flask', ShapeGroup.diagrams),
  testTube('Test tube', ShapeGroup.diagrams),
  atom('Atom', ShapeGroup.diagrams),
  lens('Lens', ShapeGroup.diagrams),
  resistor('Resistor', ShapeGroup.diagrams),
  spring('Spring', ShapeGroup.diagrams);

  const ShapeKind(this.label, this.group);

  final String label;
  final ShapeGroup group;
}
