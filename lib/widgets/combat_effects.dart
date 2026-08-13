import 'dart:math';
import 'package:flutter/material.dart';

// Estilos de animación que el intérprete de lenguaje puede asignar a una
// habilidad u objeto según lo que el jugador describa. Cada uno se dibuja en
// tiempo real con Canvas/CustomPainter: son animaciones reales (no imágenes
// ni videos pre-hechos), generadas por parámetros (color, forma, partículas).
enum EffectStyle { slash, burst, beam, heal, shield, buff, debuff, projectile, none }

EffectStyle effectStyleFromString(String s) {
  return EffectStyle.values.firstWhere((e) => e.name == s, orElse: () => EffectStyle.slash);
}

// Color base sugerido para cada tipo elemental, usado por todas las animaciones.
Color colorForElement(String element) {
  switch (element) {
    case 'Fuego': return const Color(0xFFE85C33);
    case 'Agua': return const Color(0xFF3DA9E8);
    case 'Planta': return const Color(0xFF5FB85C);
    case 'Tierra': return const Color(0xFF9C7A4A);
    case 'Aire': return const Color(0xFFB9E8E0);
    case 'Luz': return const Color(0xFFF0DE7A);
    case 'Oscuridad': return const Color(0xFF7A4FE0);
    default: return const Color(0xFFC9A24B); // Neutral
  }
}

// Widget reutilizable: reproduce una animación de combate una sola vez y
// llama a onDone al terminar. Se coloca superpuesto sobre el combatiente
// objetivo (atacante u objetivo, según el efecto).
class CombatEffectView extends StatefulWidget {
  final EffectStyle style;
  final String elementType;
  final VoidCallback? onDone;
  final double size;

  const CombatEffectView({
    super.key,
    required this.style,
    this.elementType = 'Neutral',
    this.onDone,
    this.size = 160,
  });

  @override
  State<CombatEffectView> createState() => _CombatEffectViewState();
}

class _CombatEffectViewState extends State<CombatEffectView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final duration = switch (widget.style) {
      EffectStyle.slash => const Duration(milliseconds: 320),
      EffectStyle.burst => const Duration(milliseconds: 650),
      EffectStyle.beam => const Duration(milliseconds: 450),
      EffectStyle.heal => const Duration(milliseconds: 700),
      EffectStyle.shield => const Duration(milliseconds: 500),
      EffectStyle.buff => const Duration(milliseconds: 550),
      EffectStyle.debuff => const Duration(milliseconds: 550),
      EffectStyle.projectile => const Duration(milliseconds: 400),
      EffectStyle.none => const Duration(milliseconds: 1),
    };
    _controller = AnimationController(vsync: this, duration: duration);
    final rand = Random();
    _particles = List.generate(18, (i) {
      final angle = rand.nextDouble() * 2 * pi;
      return _Particle(
        angle: angle,
        speed: 0.5 + rand.nextDouble() * 0.5,
        size: 3 + rand.nextDouble() * 5,
        phase: rand.nextDouble(),
      );
    });
    _controller.forward().whenComplete(() => widget.onDone?.call());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = colorForElement(widget.elementType);
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _EffectPainter(
              style: widget.style,
              color: color,
              t: _controller.value,
              particles: _particles,
            ),
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double angle;
  final double speed;
  final double size;
  final double phase;
  _Particle({required this.angle, required this.speed, required this.size, required this.phase});
}

class _EffectPainter extends CustomPainter {
  final EffectStyle style;
  final Color color;
  final double t; // 0..1
  final List<_Particle> particles;

  _EffectPainter({required this.style, required this.color, required this.t, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;

    switch (style) {
      case EffectStyle.slash:
        _paintSlash(canvas, center, maxR);
        break;
      case EffectStyle.burst:
        _paintBurst(canvas, center, maxR);
        break;
      case EffectStyle.beam:
        _paintBeam(canvas, center, maxR);
        break;
      case EffectStyle.heal:
        _paintHeal(canvas, center, maxR);
        break;
      case EffectStyle.shield:
        _paintShield(canvas, center, maxR);
        break;
      case EffectStyle.buff:
        _paintRisingParticles(canvas, center, maxR, upward: true);
        break;
      case EffectStyle.debuff:
        _paintRisingParticles(canvas, center, maxR, upward: false);
        break;
      case EffectStyle.projectile:
        _paintProjectile(canvas, center, maxR);
        break;
      case EffectStyle.none:
        break;
    }
  }

  void _paintSlash(Canvas canvas, Offset center, double r) {
    final progress = Curves.easeOutQuad.transform(t);
    final paint = Paint()
      ..color = color.withValues(alpha: (1 - t) * 0.9)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final sweep = pi * 0.6 * progress;
    final rect = Rect.fromCircle(center: center, radius: r * 0.7);
    canvas.drawArc(rect, -pi / 4, sweep, false, paint);
  }

  void _paintBurst(Canvas canvas, Offset center, double r) {
    final progress = Curves.easeOut.transform(t);
    // Onda expansiva central
    final ringPaint = Paint()
      ..color = color.withValues(alpha: (1 - progress) * 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(center, r * progress, ringPaint);
    // Partículas disparadas hacia afuera
    for (final p in particles) {
      final dist = r * progress * p.speed;
      final pos = center + Offset(cos(p.angle), sin(p.angle)) * dist;
      final alpha = (1 - progress).clamp(0.0, 1.0);
      canvas.drawCircle(pos, p.size * (1 - progress * 0.4), Paint()..color = color.withValues(alpha: alpha));
    }
  }

  void _paintBeam(Canvas canvas, Offset center, double r) {
    final progress = Curves.easeIn.transform(t);
    final paint = Paint()
      ..shader = LinearGradient(colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: center, radius: r));
    final width = 10 + 6 * sin(t * pi);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: r * 2 * progress, height: width),
      paint,
    );
  }

  void _paintHeal(Canvas canvas, Offset center, double r) {
    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      final rise = (t + p.phase) % 1.0;
      final pos = center + Offset((p.angle - pi).clamp(-1, 1) * 20, r * 0.6 - rise * r * 1.2);
      final alpha = (1 - rise).clamp(0.0, 1.0) * 0.9;
      final sparklePaint = Paint()..color = const Color(0xFF7CE87C).withValues(alpha: alpha);
      canvas.drawCircle(pos, 3 + 2 * sin(rise * pi), sparklePaint);
    }
  }

  void _paintShield(Canvas canvas, Offset center, double r) {
    final progress = Curves.easeOutBack.transform(t.clamp(0, 1));
    final paint = Paint()
      ..color = color.withValues(alpha: (1 - t * 0.6) * 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(center, r * 0.75 * progress.clamp(0.0, 1.0), paint);
  }

  void _paintRisingParticles(Canvas canvas, Offset center, double r, {required bool upward}) {
    for (final p in particles) {
      final progress = (t + p.phase) % 1.0;
      final dy = upward ? -progress * r : progress * r;
      final pos = center + Offset((p.angle - pi) * 15, dy * 0.8);
      final alpha = (1 - progress).clamp(0.0, 1.0);
      canvas.drawCircle(pos, p.size * 0.6, Paint()..color = color.withValues(alpha: alpha));
    }
  }

  void _paintProjectile(Canvas canvas, Offset center, double r) {
    final progress = Curves.easeIn.transform(t);
    final pos = Offset(center.dx - r + (r * 2 * progress), center.dy);
    canvas.drawCircle(pos, 8, Paint()..color = color);
    // estela
    for (int i = 1; i <= 5; i++) {
      final trailProgress = (progress - i * 0.06).clamp(0.0, 1.0);
      final trailPos = Offset(center.dx - r + (r * 2 * trailProgress), center.dy);
      canvas.drawCircle(trailPos, 8 - i, Paint()..color = color.withValues(alpha: (1 - i / 5) * 0.4));
    }
  }

  @override
  bool shouldRepaint(covariant _EffectPainter oldDelegate) => oldDelegate.t != t;
}
