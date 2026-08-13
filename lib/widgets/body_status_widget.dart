import 'package:flutter/material.dart';
import '../models/body_status.dart';
import '../models/character.dart';

class BodyStatusWidget extends StatefulWidget {
  final Character character;
  final VoidCallback onChanged;

  const BodyStatusWidget({super.key, required this.character, required this.onChanged});

  @override
  State<BodyStatusWidget> createState() => _BodyStatusWidgetState();
}

class _BodyStatusWidgetState extends State<BodyStatusWidget> {
  Character get c => widget.character;

  void _save() {
    widget.onChanged();
    setState(() {});
  }

  Color _colorFor(BodyDamage d) {
    switch (d) {
      case BodyDamage.healthy:
        return Colors.green.shade400;
      case BodyDamage.wounded:
        return Colors.orange.shade400;
      case BodyDamage.broken:
        return Colors.red.shade400;
      case BodyDamage.missing:
        return Colors.grey.shade700;
    }
  }

  // Toca una región del cuerpo para ciclar su estado: sano -> herido -> hueso roto -> perdida -> sano.
  void _cycleRegion(BodyRegion region) {
    final current = c.bodyStatus.regions[region] ?? BodyDamage.healthy;
    final next = BodyDamage.values[(current.index + 1) % BodyDamage.values.length];
    c.bodyStatus.regions[region] = next;
    _save();
  }

  // También permite elegir el estado directamente (más rápido que ciclar) con una pulsación larga.
  Future<void> _pickRegionStatus(BodyRegion region) async {
    final chosen = await showDialog<BodyDamage>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(region.label),
        children: BodyDamage.values
            .map((d) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, d),
                  child: Row(
                    children: [
                      Container(width: 12, height: 12, color: _colorFor(d)),
                      const SizedBox(width: 10),
                      Text(d.label),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
    if (chosen != null) {
      c.bodyStatus.regions[region] = chosen;
      _save();
    }
  }

  Widget _bone(BodyRegion region, {required double w, required double h, BorderRadius? radius}) {
    final damage = c.bodyStatus.regions[region] ?? BodyDamage.healthy;
    final color = _colorFor(damage);
    return GestureDetector(
      onTap: () => _cycleRegion(region),
      onLongPress: () => _pickRegionStatus(region),
      child: Tooltip(
        message: '${region.label}: ${damage.label}',
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.30),
            border: Border.all(color: color, width: 2),
            borderRadius: radius ?? BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: damage == BodyDamage.missing
              ? const Icon(Icons.close, size: 14, color: Colors.white70)
              : (damage == BodyDamage.broken
                  ? const Icon(Icons.bolt, size: 12, color: Colors.white70)
                  : null),
        ),
      ),
    );
  }

  Future<void> _addEffect() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final turnsCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo efecto de estado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre (ej. Envenenado)')),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
            TextField(
              controller: turnsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Turnos restantes (0 = indefinido)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Añadir')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      c.bodyStatus.effects.add(StatusEffect(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        remainingTurns: int.tryParse(turnsCtrl.text) ?? 0,
      ));
      _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Efectos de estado, arriba del esqueleto ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Efectos de estado', style: Theme.of(context).textTheme.titleMedium),
                TextButton.icon(
                  onPressed: _addEffect,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Añadir'),
                ),
              ],
            ),
            if (c.bodyStatus.effects.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('Sin efectos activos.', style: TextStyle(fontSize: 12.5)),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: c.bodyStatus.effects.map((e) {
                    return Chip(
                      avatar: const Icon(Icons.bolt, size: 16),
                      label: Text(e.remainingTurns > 0 ? '${e.name} (${e.remainingTurns}t)' : e.name),
                      onDeleted: () {
                        setState(() => c.bodyStatus.effects.remove(e));
                        _save();
                      },
                    );
                  }).toList(),
                ),
              ),
            const Divider(height: 24),
            Text('Estado del esqueleto', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Toca una parte para avanzar su estado · mantén pulsado para elegirlo directamente',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 14),
            // --- Diagrama del esqueleto humano completo ---
            Center(
              child: Column(
                children: [
                  _bone(BodyRegion.head, w: 40, h: 40, radius: BorderRadius.circular(20)),
                  const SizedBox(height: 3),
                  _bone(BodyRegion.torso, w: 64, h: 58, radius: BorderRadius.circular(10)),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(children: [
                        _bone(BodyRegion.leftUpperArm, w: 22, h: 40),
                        const SizedBox(height: 3),
                        _bone(BodyRegion.leftForearm, w: 20, h: 36),
                      ]),
                      const SizedBox(width: 68),
                      Column(children: [
                        _bone(BodyRegion.rightUpperArm, w: 22, h: 40),
                        const SizedBox(height: 3),
                        _bone(BodyRegion.rightForearm, w: 20, h: 36),
                      ]),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(children: [
                        _bone(BodyRegion.leftThigh, w: 24, h: 38),
                        const SizedBox(height: 3),
                        _bone(BodyRegion.leftShin, w: 20, h: 36),
                      ]),
                      const SizedBox(width: 8),
                      Column(children: [
                        _bone(BodyRegion.rightThigh, w: 24, h: 38),
                        const SizedBox(height: 3),
                        _bone(BodyRegion.rightShin, w: 20, h: 36),
                      ]),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: BodyDamage.values
                  .map((d) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 10, height: 10, color: _colorFor(d)),
                          const SizedBox(width: 4),
                          Text(d.label, style: const TextStyle(fontSize: 11)),
                        ],
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
