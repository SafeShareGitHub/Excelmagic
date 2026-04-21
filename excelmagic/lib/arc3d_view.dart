import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'excel_doc_state.dart';
import 'traceability_engine.dart';

// ─── Colour palette ────────────────────────────────────────────────────────
const _bg = Color(0xFF060D17);
const _cSrcLinked = Color(0xFF00E676);
const _cSrcOrphan = Color(0xFFFF5252);
const _cSnkLinked = Color(0xFF40C4FF);
const _cSnkBroken = Color(0xFFFF6D00);
const _cArc = Color(0xFF00BCD4);
const _cArcHl = Color(0xFFFFD740);

// ─── Public widget ──────────────────────────────────────────────────────────
class Arc3DView extends StatefulWidget {
  final ExcelDocState leftDoc;
  final ExcelDocState rightDoc;
  final TraceResult result;
  final int sourceCol;
  final int sinkCol;

  const Arc3DView({
    super.key,
    required this.leftDoc,
    required this.rightDoc,
    required this.result,
    required this.sourceCol,
    required this.sinkCol,
  });

  @override
  State<Arc3DView> createState() => _Arc3DViewState();
}

class _Arc3DViewState extends State<Arc3DView> {
  double _rotY = 0.38;
  double _rotX = 0.18;
  Offset? _dragStart;
  double _startRotY = 0.38, _startRotX = 0.18;
  bool _dragging = false;
  Offset? _hoverPos;

  List<_D3Node> _buildNodes(
    List<List<dynamic>> rows,
    int col, {
    required bool isSource,
  }) {
    // Connection counts for sizing
    final Map<int, int> connCount = {};
    if (isSource) {
      for (final link in widget.result.links) {
        connCount[link.sourceRowIndex] = link.sinkRowIndices.length;
      }
    } else {
      for (final link in widget.result.links) {
        for (final sr in link.sinkRowIndices) {
          connCount[sr] = (connCount[sr] ?? 0) + 1;
        }
      }
    }

    final nodes = <_D3Node>[];
    int idx = 0;
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].length > col) {
        final id = rows[i][col].toString().trim();
        if (id.isNotEmpty) {
          nodes.add(_D3Node(
            id: id,
            rowIndex: i,
            listIndex: idx++,
            isOrphaned: isSource && widget.result.orphanedSourceRows.contains(i),
            isBroken: !isSource && widget.result.brokenSinkRows.contains(i),
            connections: connCount[i] ?? 0,
          ));
        }
      }
    }
    return nodes;
  }

  @override
  Widget build(BuildContext context) {
    final srcNodes = _buildNodes(
        widget.leftDoc.sheets[widget.leftDoc.activeSheetName]!,
        widget.sourceCol,
        isSource: true);
    final snkNodes = _buildNodes(
        widget.rightDoc.sheets[widget.rightDoc.activeSheetName]!,
        widget.sinkCol,
        isSource: false);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        children: [
          // ── 3-D canvas ──────────────────────────────────────────────────
          Positioned.fill(
            child: MouseRegion(
              cursor: _dragging
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.grab,
              onHover: (e) {
                if (_hoverPos != e.localPosition) {
                  setState(() => _hoverPos = e.localPosition);
                }
              },
              onExit: (_) => setState(() => _hoverPos = null),
              child: GestureDetector(
                onPanStart: (d) {
                  _dragStart = d.localPosition;
                  _startRotY = _rotY;
                  _startRotX = _rotX;
                  setState(() => _dragging = true);
                },
                onPanUpdate: (d) {
                  final delta = d.localPosition - _dragStart!;
                  setState(() {
                    _rotY = _startRotY + delta.dx * 0.006;
                    _rotX =
                        (_startRotX - delta.dy * 0.006).clamp(-0.65, 0.65);
                  });
                },
                onPanEnd: (_) => setState(() => _dragging = false),
                child: LayoutBuilder(
                  builder: (ctx, c) => CustomPaint(
                    size: Size(c.maxWidth, c.maxHeight),
                    painter: _Arc3DPainter(
                      sourceNodes: srcNodes,
                      sinkNodes: snkNodes,
                      result: widget.result,
                      rotY: _rotY,
                      rotX: _rotX,
                      hoverPos: _hoverPos,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Rainbow accent line at top ───────────────────────────────────
          Positioned(
            top: 0, left: 0, right: 0,
            child: Container(
              height: 2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    colors: [_cSrcLinked, _cArc, _cSnkLinked]),
              ),
            ),
          ),

          // ── Legend ───────────────────────────────────────────────────────
          Positioned(
            right: 14,
            bottom: 14,
            child: _Legend(),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xCC060D17),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(_cSrcLinked, 'Source — linked'),
          _row(_cSrcOrphan, 'Source — orphaned'),
          _row(_cSnkLinked, 'Sink — linked'),
          _row(_cSnkBroken, 'Sink — broken ref'),
          const Divider(color: Colors.white12, height: 12),
          const Text('Drag  ·  orbit',
              style: TextStyle(color: Colors.white24, fontSize: 9)),
          const Text('Hover  ·  inspect',
              style: TextStyle(color: Colors.white24, fontSize: 9)),
        ],
      ),
    );
  }

  Widget _row(Color c, String label) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 9.5)),
        ]),
      );
}

// ─── Data ───────────────────────────────────────────────────────────────────
class _D3Node {
  final String id;
  final int rowIndex;
  final int listIndex;
  final bool isOrphaned;
  final bool isBroken;
  final int connections;

  _D3Node({
    required this.id,
    required this.rowIndex,
    required this.listIndex,
    this.isOrphaned = false,
    this.isBroken = false,
    this.connections = 0,
  });
}

class _DrawableNode {
  final Offset pos;
  final String label;
  final Color color;
  final double depth;
  final int connections;
  final bool highlighted;
  final bool dimmed;
  final bool labelLeft;

  const _DrawableNode({
    required this.pos,
    required this.label,
    required this.color,
    required this.depth,
    required this.connections,
    required this.highlighted,
    required this.dimmed,
    required this.labelLeft,
  });
}

// ─── Painter ────────────────────────────────────────────────────────────────
class _Arc3DPainter extends CustomPainter {
  final List<_D3Node> sourceNodes;
  final List<_D3Node> sinkNodes;
  final TraceResult result;
  final double rotY;
  final double rotX;
  final Offset? hoverPos;

  static const double _px = 2.8;  // plane X offset
  static const double _camZ = 9.0;
  static const double _baseR = 5.5;

  // Deterministic starfield — generated once at class load time
  static final List<Offset> _starPos = _genStars(80, 2024);
  static final List<double> _starR = _genSizes(80, 999);

  static List<Offset> _genStars(int n, int seed) {
    final r = math.Random(seed);
    return List.generate(n, (_) => Offset(r.nextDouble(), r.nextDouble()));
  }

  static List<double> _genSizes(int n, int seed) {
    final r = math.Random(seed);
    return List.generate(n, (_) => r.nextDouble() * 1.3 + 0.3);
  }

  _Arc3DPainter({
    required this.sourceNodes,
    required this.sinkNodes,
    required this.result,
    required this.rotY,
    required this.rotX,
    this.hoverPos,
  });

  // ── Maths ─────────────────────────────────────────────────────────────────

  double _sp(int count) => math.max(0.25, 7.5 / math.max(count, 1));

  double _y3d(int idx, int count) =>
      (idx - (count - 1) / 2.0) * _sp(count);

  Offset _proj(double x, double y, double z, Size s) {
    final cy = math.cos(rotY), sy = math.sin(rotY);
    final x1 = x * cy - z * sy;
    final z1 = x * sy + z * cy;
    final cx = math.cos(rotX), sx = math.sin(rotX);
    final y1 = y * cx - z1 * sx;
    final z2 = y * sx + z1 * cx;
    final sc = math.min(s.width, s.height) * 0.32;
    final zd = _camZ + z2;
    if (zd < 0.1) return Offset(s.width / 2, s.height / 2);
    return Offset(s.width / 2 + sc * x1 / zd, s.height / 2 + sc * y1 / zd);
  }

  double _depth(double x, double y, double z) {
    final z1 = x * math.sin(rotY) + z * math.cos(rotY);
    return y * math.sin(rotX) + z1 * math.cos(rotX);
  }

  // ── Main paint ────────────────────────────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceNodes.isEmpty && sinkNodes.isEmpty) return;
    final srcN = sourceNodes.length;
    final snkN = sinkNodes.length;

    // 1 ─ Background
    _drawBg(canvas, size);

    // 2 ─ Stars
    _drawStars(canvas, size);

    // 3 ─ Screen positions
    final Map<int, Offset> sp = {};
    final Map<int, double> sy = {};
    for (final n in sourceNodes) {
      final y = _y3d(n.listIndex, srcN);
      sy[n.rowIndex] = y;
      sp[n.rowIndex] = _proj(-_px, y, 0, size);
    }
    final Map<int, Offset> dp = {};
    final Map<int, double> dy = {};
    for (final n in sinkNodes) {
      final y = _y3d(n.listIndex, snkN);
      dy[n.rowIndex] = y;
      dp[n.rowIndex] = _proj(_px, y, 0, size);
    }

    // 4 ─ Hover detection
    int? hovSrc, hovSnk;
    if (hoverPos != null) {
      double minD = 18.0;
      for (final e in sp.entries) {
        final d = (e.value - hoverPos!).distance;
        if (d < minD) {
          minD = d;
          hovSrc = e.key;
          hovSnk = null;
        }
      }
      for (final e in dp.entries) {
        final d = (e.value - hoverPos!).distance;
        if (d < minD) {
          minD = d;
          hovSnk = e.key;
          hovSrc = null;
        }
      }
    }

    final Set<int> hlSrc = {}, hlSnk = {};
    if (hovSrc != null) {
      hlSrc.add(hovSrc);
      for (final l in result.links) {
        if (l.sourceRowIndex == hovSrc) hlSnk.addAll(l.sinkRowIndices);
      }
    } else if (hovSnk != null) {
      hlSnk.add(hovSnk);
      for (final l in result.links) {
        if (l.sinkRowIndices.contains(hovSnk)) hlSrc.add(l.sourceRowIndex);
      }
    }
    final hasHover = hlSrc.isNotEmpty || hlSnk.isNotEmpty;

    // 5 ─ Grid floor
    _drawGrid(canvas, size, srcN, snkN);

    // 6 ─ Glass panels
    if (srcN > 0) {
      _drawPanel(canvas, size, -_px, srcN * _sp(srcN) / 2 + 0.55,
          const Color(0xFF00C853), 'SOURCE');
    }
    if (snkN > 0) {
      _drawPanel(canvas, size, _px, snkN * _sp(snkN) / 2 + 0.55,
          const Color(0xFF0091EA), 'SINK');
    }

    // 7 ─ Arcs
    for (final link in result.links) {
      final s = sp[link.sourceRowIndex];
      final sY = sy[link.sourceRowIndex];
      if (s == null || sY == null) continue;
      final arcHl = hlSrc.contains(link.sourceRowIndex);

      for (final sr in link.sinkRowIndices) {
        final d = dp[sr];
        final dY = dy[sr];
        if (d == null || dY == null) continue;

        final thisHl = arcHl || hlSnk.contains(sr);
        final dimmed = hasHover && !thisHl;
        final c1 = _proj(-_px * 0.35, sY, -1.7, size);
        final c2 = _proj(_px * 0.35, dY, -1.7, size);
        _drawArc(canvas, s, c1, c2, d, thisHl, dimmed);
      }
    }

    // 8 ─ Nodes (depth-sorted — painter's algorithm)
    final drawables = <_DrawableNode>[];
    for (final n in sourceNodes) {
      final p = sp[n.rowIndex];
      if (p == null) continue;
      final hl = hlSrc.contains(n.rowIndex);
      drawables.add(_DrawableNode(
        pos: p,
        label: n.id,
        color: n.isOrphaned ? _cSrcOrphan : _cSrcLinked,
        depth: _depth(-_px, sy[n.rowIndex]!, 0),
        connections: n.connections,
        highlighted: hl,
        dimmed: hasHover && !hl,
        labelLeft: true,
      ));
    }
    for (final n in sinkNodes) {
      final p = dp[n.rowIndex];
      if (p == null) continue;
      final hl = hlSnk.contains(n.rowIndex);
      drawables.add(_DrawableNode(
        pos: p,
        label: n.id,
        color: n.isBroken ? _cSnkBroken : _cSnkLinked,
        depth: _depth(_px, dy[n.rowIndex]!, 0),
        connections: n.connections,
        highlighted: hl,
        dimmed: hasHover && !hl,
        labelLeft: false,
      ));
    }
    drawables.sort((a, b) => b.depth.compareTo(a.depth));
    for (final nd in drawables) {
      _drawNode(canvas, nd);
    }

    // 9 ─ Tooltip
    if (hovSrc != null || hovSnk != null) {
      final isSource = hovSrc != null;
      final hovRow = hovSrc ?? hovSnk!;
      final nodeList = isSource ? sourceNodes : sinkNodes;
      final idx = nodeList.indexWhere((n) => n.rowIndex == hovRow);
      if (idx >= 0) {
        final node = nodeList[idx];
        final pos = isSource ? sp[hovRow]! : dp[hovRow]!;
        final String sub;
        if (isSource) {
          sub = node.isOrphaned
              ? 'No downstream links'
              : '${hlSnk.length} downstream';
        } else {
          sub = node.isBroken ? 'Broken reference' : '${hlSrc.length} upstream';
        }
        _drawTooltip(canvas, size, pos, node.id, sub,
            isSource ? _cSrcLinked : _cSnkLinked);
      }
    }
  }

  // ── Draw helpers ──────────────────────────────────────────────────────────

  void _drawBg(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.center,
          radius: 0.85,
          colors: [Color(0xFF0D1B2A), _bg],
        ).createShader(rect),
    );
  }

  void _drawStars(Canvas canvas, Size size) {
    for (int i = 0; i < _starPos.length; i++) {
      canvas.drawCircle(
        Offset(_starPos[i].dx * size.width, _starPos[i].dy * size.height),
        _starR[i],
        Paint()..color = Colors.white.withValues(alpha: 0.45 + _starR[i] * 0.15),
      );
    }
  }

  void _drawGrid(Canvas canvas, Size size, int srcN, int snkN) {
    final floorY = math.max(
          srcN * _sp(srcN) / 2.0,
          snkN * _sp(snkN) / 2.0,
        ) +
        1.3;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 0.5;
    const steps = 10;
    const xR = 4.5, zR = 2.2;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final fade = 0.14 * (1 - t * 0.5);
      paint.color = const Color(0xFF1565C0).withValues(alpha: fade);
      // X-parallel lines (vary Z)
      final z = -zR + t * zR * 2;
      canvas.drawLine(
          _proj(-xR, floorY, z, size), _proj(xR, floorY, z, size), paint);
      // Z-parallel lines (vary X)
      final x = -xR + t * xR * 2;
      canvas.drawLine(
          _proj(x, floorY, -zR, size), _proj(x, floorY, zR, size), paint);
    }
  }

  void _drawPanel(
      Canvas canvas, Size size, double px, double halfH, Color accent,
      String label) {
    const zH = 0.38; // panel half-depth in Z
    const padV = 0.25;

    final corners = [
      _proj(px, -halfH - padV, -zH, size),
      _proj(px, -halfH - padV, zH, size),
      _proj(px, halfH + padV, zH, size),
      _proj(px, halfH + padV, -zH, size),
    ];

    final path = Path()..moveTo(corners[0].dx, corners[0].dy);
    for (final c in corners.skip(1)) {
      path.lineTo(c.dx, c.dy);
    }
    path.close();

    // Fill
    canvas.drawPath(path, Paint()..color = accent.withValues(alpha: 0.06));
    // Border
    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Panel label at top-centre
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 9,
          color: accent.withValues(alpha: 0.6),
          fontWeight: FontWeight.bold,
          letterSpacing: 2.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final topCentre = _proj(px, -halfH - padV - 0.35, 0, size);
    tp.paint(canvas,
        Offset(topCentre.dx - tp.width / 2, topCentre.dy - tp.height / 2));
  }

  void _drawArc(Canvas canvas, Offset src, Offset c1, Offset c2, Offset dst,
      bool highlighted, bool dimmed) {
    final path = Path()
      ..moveTo(src.dx, src.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, dst.dx, dst.dy);

    final col = highlighted ? _cArcHl : _cArc;

    if (!dimmed) {
      // Wide soft glow
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = col.withValues(alpha: highlighted ? 0.18 : 0.10)
          ..strokeWidth = 5.0
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    // Core line
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = col.withValues(
            alpha: dimmed ? 0.04 : (highlighted ? 0.75 : 0.38))
        ..strokeWidth = highlighted ? 1.8 : 1.1,
    );
  }

  void _drawNode(Canvas canvas, _DrawableNode nd) {
    final r = _baseR + math.min(nd.connections, 6) * 0.65;
    final col = nd.color;
    final alpha = nd.dimmed ? 0.18 : 1.0;

    if (!nd.dimmed) {
      // Soft glow
      canvas.drawCircle(
        nd.pos,
        r + (nd.highlighted ? 9 : 5),
        Paint()
          ..color = col.withValues(alpha: nd.highlighted ? 0.28 : 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    // Body
    canvas.drawCircle(nd.pos, r, Paint()..color = col.withValues(alpha: alpha * 0.88));

    // Highlight rim
    if (nd.highlighted) {
      canvas.drawCircle(
        nd.pos,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    if (!nd.dimmed) {
      _drawLabel(canvas, nd);
    }
  }

  void _drawLabel(Canvas canvas, _DrawableNode nd) {
    final r = _baseR + math.min(nd.connections, 6) * 0.65;
    final tp = TextPainter(
      text: TextSpan(
        text: nd.label,
        style: TextStyle(
          fontSize: nd.highlighted ? 10.5 : 9,
          color: nd.color.withValues(alpha: 0.9),
          fontWeight: nd.highlighted ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 130);

    final lx = nd.labelLeft ? nd.pos.dx - tp.width - r - 4 : nd.pos.dx + r + 4;
    final ly = nd.pos.dy - tp.height / 2;

    if (nd.highlighted) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(lx - 3, ly - 2, tp.width + 6, tp.height + 4),
          const Radius.circular(3),
        ),
        Paint()..color = nd.color.withValues(alpha: 0.18),
      );
    }
    tp.paint(canvas, Offset(lx, ly));
  }

  void _drawTooltip(Canvas canvas, Size size, Offset anchor, String title,
      String sub, Color accent) {
    const pad = 10.0;
    final titleP = TextPainter(
      text: TextSpan(
          text: title,
          style: TextStyle(
              fontSize: 12, color: accent, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    final subP = TextPainter(
      text: TextSpan(
          text: sub,
          style: const TextStyle(fontSize: 10, color: Colors.white54)),
      textDirection: TextDirection.ltr,
    )..layout();

    final w = math.max(titleP.width, subP.width) + pad * 2;
    final h = titleP.height + subP.height + pad * 2 + 4;
    double tx = anchor.dx - w / 2;
    double ty = anchor.dy - h - 18;
    tx = tx.clamp(8, size.width - w - 8);
    ty = ty.clamp(8, size.height - h - 8);

    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(tx, ty, w, h), const Radius.circular(7));
    canvas.drawRRect(rr, Paint()..color = const Color(0xDD060D17));
    canvas.drawRRect(
      rr,
      Paint()
        ..color = accent.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    titleP.paint(canvas, Offset(tx + pad, ty + pad));
    subP.paint(canvas,
        Offset(tx + pad, ty + pad + titleP.height + 4));
  }

  @override
  bool shouldRepaint(_Arc3DPainter old) =>
      old.rotY != rotY ||
      old.rotX != rotX ||
      old.hoverPos != hoverPos ||
      old.result != result;
}
