import 'package:flutter/material.dart';
import '../models/synergy.dart';
import '../models/character_class.dart';
import '../models/item.dart' show kElementTypes;
import '../services/synergy_service.dart';
import '../services/class_service.dart';

// Pantalla de gestión del sistema de sinergias: el usuario puede crear,
// editar y borrar sus propias reglas de sinergia (combinación de dos
// elementos o dos clases que, al cumplirse a la vez en un personaje,
// otorgan un bono). Se usa tanto desde la Ficha como desde Combate para
// calcular qué está activo.
class SynergyScreen extends StatefulWidget {
  const SynergyScreen({super.key});

  @override
  State<SynergyScreen> createState() => _SynergyScreenState();
}

class _SynergyScreenState extends State<SynergyScreen> {
  final _synergyService = SynergyService();
  final _classService = ClassService();
  List<Synergy> _custom = [];
  List<CharacterClass> _classes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final custom = await _synergyService.loadCustomSynergies();
    final customClasses = await _classService.loadCustomClasses();
    setState(() {
      _custom = custom;
      _classes = [...kPredefinedClasses, ...customClasses];
      _loading = false;
    });
  }

  Future<void> _save() async {
    await _synergyService.saveCustomSynergies(_custom);
    setState(() {});
  }

  List<String> get _classNames => _classes.map((c) => c.name).toList();

  Future<void> _openEditor({Synergy? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final valueCtrl = TextEditingController(text: '${existing?.value ?? 10}');
    SynergyTriggerType triggerType = existing?.triggerType ?? SynergyTriggerType.elemental;
    SynergyEffectType effectType = existing?.effectType ?? SynergyEffectType.danioPorcentaje;
    final optionsFor = () => triggerType == SynergyTriggerType.elemental ? kElementTypes : _classNames;
    String triggerA = existing?.triggerA ?? optionsFor().first;
    String triggerB = existing?.triggerB ?? optionsFor().elementAt(optionsFor().length > 1 ? 1 : 0);
    String effectStat = existing?.effectStat ?? kSynergyStatKeys.first;

    final result = await showDialog<Synergy>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void fixTriggersForType() {
            final opts = optionsFor();
            if (!opts.contains(triggerA)) triggerA = opts.first;
            if (!opts.contains(triggerB) || triggerB == triggerA) {
              triggerB = opts.firstWhere((o) => o != triggerA, orElse: () => opts.first);
            }
          }

          return AlertDialog(
            title: Text(existing == null ? 'Nueva sinergia' : 'Editar sinergia'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                  TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción (opcional)')),
                  const SizedBox(height: 12),
                  const Text('Se activa combinando:', style: TextStyle(fontWeight: FontWeight.bold)),
                  DropdownButton<SynergyTriggerType>(
                    isExpanded: true,
                    value: triggerType,
                    items: SynergyTriggerType.values
                        .map((t) => DropdownMenuItem(value: t, child: Text(synergyTriggerTypeLabel(t))))
                        .toList(),
                    onChanged: (v) => setDialogState(() {
                      triggerType = v ?? SynergyTriggerType.elemental;
                      fixTriggersForType();
                    }),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: triggerA,
                          items: optionsFor()
                              .map((o) => DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) => setDialogState(() => triggerA = v ?? triggerA),
                        ),
                      ),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('+')),
                      Expanded(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: triggerB,
                          items: optionsFor()
                              .map((o) => DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) => setDialogState(() => triggerB = v ?? triggerB),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Otorga:', style: TextStyle(fontWeight: FontWeight.bold)),
                  DropdownButton<SynergyEffectType>(
                    isExpanded: true,
                    value: effectType,
                    items: SynergyEffectType.values
                        .map((t) => DropdownMenuItem(value: t, child: Text(synergyEffectTypeLabel(t))))
                        .toList(),
                    onChanged: (v) => setDialogState(() => effectType = v ?? effectType),
                  ),
                  if (effectType == SynergyEffectType.atributo)
                    DropdownButton<String>(
                      isExpanded: true,
                      value: effectStat,
                      items: kSynergyStatKeys
                          .map((k) => DropdownMenuItem(value: k, child: Text(kSynergyStatLabels[k] ?? k)))
                          .toList(),
                      onChanged: (v) => setDialogState(() => effectStat = v ?? effectStat),
                    ),
                  TextField(
                    controller: valueCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: effectType == SynergyEffectType.danioPorcentaje ? 'Porcentaje de daño (%)' : 'Cantidad del bono',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty || triggerA == triggerB) return;
                  Navigator.pop(
                    ctx,
                    Synergy(
                      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      triggerType: triggerType,
                      triggerA: triggerA,
                      triggerB: triggerB,
                      effectType: effectType,
                      effectStat: effectType == SynergyEffectType.atributo ? effectStat : null,
                      value: int.tryParse(valueCtrl.text) ?? 1,
                      isCustom: true,
                    ),
                  );
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );

    if (result == null) return;
    setState(() {
      _custom.removeWhere((s) => s.id == result.id);
      _custom.add(result);
    });
    await _save();
  }

  Future<void> _delete(Synergy s) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar sinergia'),
        content: Text('¿Seguro que quieres eliminar "${s.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _custom.removeWhere((x) => x.id == s.id));
    await _save();
  }

  Widget _synergyCard(Synergy s) {
    final icon = s.triggerType == SynergyTriggerType.elemental ? Icons.local_fire_department : Icons.groups;
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(s.name),
        subtitle: Text(
          '${s.triggerA} + ${s.triggerB}\n${s.effectSummary}${s.description.isNotEmpty ? "\n${s.description}" : ""}',
        ),
        isThreeLine: true,
        trailing: s.isCustom
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () => _openEditor(existing: s)),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(s)),
                ],
              )
            : const Chip(label: Text('Ejemplo')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sistema de Sinergias')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Una sinergia se activa cuando un personaje cumple sus dos '
                      'condiciones a la vez (dos tipos elementales entre sus habilidades '
                      'desbloqueadas, o su clase principal + secundaria) y otorga el bono '
                      'configurado automáticamente en la Ficha y en Combate.',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Personalizadas (${_custom.length})', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                if (_custom.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('Aún no has creado ninguna. Toca + para definir la primera.'),
                  )
                else
                  ..._custom.map(_synergyCard),
                const SizedBox(height: 16),
                Text('Ejemplos', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                ...kExampleSynergies.map(_synergyCard),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
