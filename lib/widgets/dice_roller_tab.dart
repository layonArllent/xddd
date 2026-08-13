import 'dart:math';
import 'package:flutter/material.dart';
import '../services/dice_roller.dart';
import '../services/settings_service.dart';
import 'roulette_wheel.dart';

class DiceSkin {
  final String id;
  final String name;
  final Color color;
  final Color glow;
  final IconData icon;

  const DiceSkin({
    required this.id,
    required this.name,
    required this.color,
    required this.glow,
    required this.icon,
  });
}

const List<DiceSkin> kDiceSkins = [
  DiceSkin(id: 'classic', name: 'Clásico', color: Color(0xFFC9A24B), glow: Color(0xFFE8CE87), icon: Icons.casino),
  DiceSkin(id: 'runes', name: 'Runas', color: Color(0xFF4D7F8C), glow: Color(0xFF8FC9D9), icon: Icons.auto_awesome),
  DiceSkin(id: 'crystal', name: 'Cristal', color: Color(0xFF8A6FD1), glow: Color(0xFFC3AEFF), icon: Icons.diamond),
  DiceSkin(id: 'bone', name: 'Hueso', color: Color(0xFFA4394A), glow: Color(0xFFE29AA6), icon: Icons.pets),
];

class DiceRollerTab extends StatefulWidget {
  const DiceRollerTab({super.key});

  @override
  State<DiceRollerTab> createState() => _DiceRollerTabState();
}

class _DiceRollerTabState extends State<DiceRollerTab> with SingleTickerProviderStateMixin {
  final List<DiceRoll> _history = [];
  final _settings = SettingsService();
  int _customSides = 20;
  int _customCount = 1;
  int _customModifier = 0;
  DiceRoll? _lastRoll;
  DiceSkin _skin = kDiceSkins.first;
  bool _showRoulette = false;

  late final AnimationController _rollController;
  final Random _rand = Random();
  double _rotX = 0, _rotY = 0;

  // Controladores de la tirada personalizada, creados una sola vez (no en
  // build) para no perder el cursor/foco cada vez que tirar un dado u otra
  // acción de esta pantalla dispara un setState.
  late final TextEditingController _customCountCtrl;
  late final TextEditingController _customSidesCtrl;
  late final TextEditingController _customModifierCtrl;

  @override
  void initState() {
    super.initState();
    _rollController = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _customCountCtrl = TextEditingController(text: _customCount.toString());
    _customSidesCtrl = TextEditingController(text: _customSides.toString());
    _customModifierCtrl = TextEditingController(text: _customModifier.toString());
    _loadSkin();
  }

  Future<void> _loadSkin() async {
    final s = await _settings.loadSettings();
    final id = s['diceSkin'] as String?;
    if (id != null) {
      final found = kDiceSkins.where((k) => k.id == id);
      if (found.isNotEmpty) setState(() => _skin = found.first);
    }
  }

  Future<void> _setSkin(DiceSkin skin) async {
    setState(() => _skin = skin);
    final s = await _settings.loadSettings();
    s['diceSkin'] = skin.id;
    await _settings.saveSettings(s);
  }

  Future<void> _roll(int sides, {int count = 1, int modifier = 0}) async {
    // Protección de entrada: sin esto, un campo vacío o en 0/negativo en la
    // tirada personalizada (ej. "Caras" en 0) hace que Random.nextInt() o
    // List.generate() lancen una excepción y la app se caiga.
    sides = sides < 1 ? 1 : sides;
    count = count < 1 ? 1 : count;
    // Tirada de dado "3D": el cubo gira varias vueltas completas en X e Y
    // antes de asentarse, simulando un dado físico cayendo sobre la mesa.
    _rotX = (2 + _rand.nextInt(3)) * 2 * pi + _rand.nextDouble() * pi;
    _rotY = (2 + _rand.nextInt(3)) * 2 * pi + _rand.nextDouble() * pi;
    _rollController.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 750));
    final result = DiceRoller.roll(sides: sides, count: count, modifier: modifier);
    if (!mounted) return;
    setState(() {
      _lastRoll = result;
      _history.insert(0, result);
    });
  }

  Future<void> _pickSkin() async {
    final chosen = await showModalBottomSheet<DiceSkin>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: kDiceSkins
              .map((s) => ListTile(
                    leading: Icon(s.icon, color: s.color),
                    title: Text(s.name),
                    trailing: s.id == _skin.id ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(ctx, s),
                  ))
              .toList(),
        ),
      ),
    );
    if (chosen != null) _setSkin(chosen);
  }

  @override
  void dispose() {
    _rollController.dispose();
    _customCountCtrl.dispose();
    _customSidesCtrl.dispose();
    _customModifierCtrl.dispose();
    super.dispose();
  }

  Widget _die3D() {
    return AnimatedBuilder(
      animation: _rollController,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_rollController.value);
        final x = _rotX * t;
        final y = _rotY * t;
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0025)
          ..rotateX(x)
          ..rotateY(y);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: child,
        );
      },
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: RadialGradient(colors: [_skin.glow, _skin.color]),
          boxShadow: [
            BoxShadow(color: _skin.color.withValues(alpha: 0.55), blurRadius: 26, spreadRadius: 2),
            const BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 8)),
          ],
          border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          _lastRoll?.total.toString() ?? '?',
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const commonDice = [4, 6, 8, 10, 12, 20, 100];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Dados'), icon: Icon(Icons.casino)),
            ButtonSegment(value: true, label: Text('Ruleta'), icon: Icon(Icons.donut_large)),
          ],
          selected: {_showRoulette},
          onSelectionChanged: (s) => setState(() => _showRoulette = s.first),
        ),
        const SizedBox(height: 20),
        if (_showRoulette) ...[
          const RouletteWheel(),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Dados', style: Theme.of(context).textTheme.titleLarge),
              TextButton.icon(
                onPressed: _pickSkin,
                icon: Icon(_skin.icon, color: _skin.color),
                label: Text('Skin: ${_skin.name}'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(child: _die3D()),
          if (_lastRoll != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('${_lastRoll!.label} → [${_lastRoll!.individualRolls.join(", ")}]',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            )
          else
            const Center(child: Padding(padding: EdgeInsets.only(top: 10), child: Text('Toca un dado para tirar'))),
          const SizedBox(height: 20),
          Text('Dados rápidos', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: commonDice
                .map((sides) => FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _skin.color, foregroundColor: Colors.black87),
                      onPressed: () => _roll(sides),
                      child: Text('d$sides'),
                    ))
                .toList(),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tirada personalizada (XdY+Z)', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _numberField(_customCountCtrl, 'Cantidad', (v) => _customCount = v)),
                      const SizedBox(width: 8),
                      Expanded(child: _numberField(_customSidesCtrl, 'Caras', (v) => _customSides = v)),
                      const SizedBox(width: 8),
                      Expanded(child: _numberField(_customModifierCtrl, 'Modificador', (v) => _customModifier = v, allowNegative: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _skin.color, foregroundColor: Colors.black87),
                      onPressed: () => _roll(_customSides, count: _customCount, modifier: _customModifier),
                      icon: const Icon(Icons.casino),
                      label: const Text('Tirar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_history.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Historial', style: Theme.of(context).textTheme.titleMedium),
                TextButton(onPressed: () => setState(() => _history.clear()), child: const Text('Limpiar')),
              ],
            ),
            ..._history.map((r) => Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: _skin.color, child: Text('${r.total}', style: const TextStyle(color: Colors.black87))),
                    title: Text(r.label),
                    subtitle: Text('Tiradas individuales: ${r.individualRolls.join(", ")}'),
                  ),
                )),
          ],
        ],
      ],
    );
  }

  Widget _numberField(TextEditingController controller, String label, void Function(int) onSet, {bool allowNegative = false}) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(signed: allowNegative),
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: (v) => onSet(int.tryParse(v) ?? 0),
    );
  }
}
