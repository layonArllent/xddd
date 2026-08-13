import 'package:flutter/material.dart';
import '../models/item.dart';
import '../models/monster.dart';
import '../data/predefined_materials.dart';
import '../data/predefined_weapons.dart';
import '../data/predefined_monsters.dart';
import '../data/currency.dart';
import '../services/monster_service.dart';

// Compendio de referencia del sistema principal: materiales, armas/objetos
// y el bestiario de Mazmorra 1. Es de solo lectura salvo por el botón
// "Importar bestiario", que copia los monstruos predefinidos al listado de
// monstruos guardados del jugador (ver MonsterListScreen), sin duplicar los
// que ya hayan sido importados antes.
class CompendiumScreen extends StatefulWidget {
  const CompendiumScreen({super.key});

  @override
  State<CompendiumScreen> createState() => _CompendiumScreenState();
}

class _CompendiumScreenState extends State<CompendiumScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _monsterService = MonsterService();
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _importBestiary() async {
    setState(() => _importing = true);
    final existing = await _monsterService.loadMonsters();
    final existingIds = existing.map((m) => m.id).toSet();
    final toAdd = kPredefinedMonstersMazmorra1.where((m) => !existingIds.contains(m.id));
    final merged = [...existing, ...toAdd.map((m) => Monster.fromJson(m.toJson()))];
    await _monsterService.saveMonsters(merged);
    setState(() => _importing = false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bestiario de Mazmorra 1 importado a "Mis monstruos".')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compendio'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Materiales'),
            Tab(text: 'Armas'),
            Tab(text: 'Bestiario'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _materialsTab(),
          _weaponsTab(),
          _bestiaryTab(),
        ],
      ),
    );
  }

  Widget _materialsTab() => ListView(
        padding: const EdgeInsets.all(8),
        children: kPredefinedMaterials.map(_materialTile).toList(),
      );

  Widget _materialTile(GameItem item) => Card(
        child: ExpansionTile(
          leading: Icon(item.category.icon),
          title: Text(item.name),
          subtitle: Text('Rango ${item.rank}  ·  ${item.marketPriceCI} CI'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Usos: ${item.description}'),
              ),
            ),
          ],
        ),
      );

  Widget _weaponsTab() => ListView(
        padding: const EdgeInsets.all(8),
        children: kPredefinedWeapons.map(_weaponTile).toList(),
      );

  Widget _weaponTile(GameItem item) {
    final bonuses = item.statBonuses.entries.map((e) => '${_shortStat(e.key)} ${e.value >= 0 ? "+" : ""}${e.value}').join(' · ');
    final vidaUtil = item.maxDurability > 0 ? '${item.durability}/${item.maxDurability}' : 'Indestructible';
    return Card(
      child: ExpansionTile(
        leading: Icon(item.category.icon),
        title: Text(item.name),
        subtitle: Text('${item.weaponType ?? item.category.label}  ·  ${item.marketPriceCI} CI'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.description),
                const SizedBox(height: 6),
                if (item.damagePercentBonus > 0) Text('Daño Base: +${item.damagePercentBonus}%'),
                if (bonuses.isNotEmpty) Text('Bonos: $bonuses'),
                if (item.defense > 0) Text('Defensa: +${item.defense}%'),
                Text('Vida Útil: $vidaUtil'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _shortStat(String key) {
    const labels = {
      'strength': 'FUE', 'dexterity': 'DES', 'constitution': 'RES',
      'intelligence': 'INT', 'wisdom': 'SAB', 'charisma': 'CAR', 'speed': 'VEL',
    };
    return labels[key] ?? key;
  }

  Widget _bestiaryTab() {
    // Agrupa los monstruos predefinidos por especie (mismo nombre base sin
    // el sufijo "(Nv. N)") para mostrarlos como un único grupo expandible
    // con sus 2-3 niveles adentro.
    final Map<String, List<Monster>> bySpecies = {};
    for (final m in kPredefinedMonstersMazmorra1) {
      final species = m.name.split(' (Nv.').first;
      bySpecies.putIfAbsent(species, () => []).add(m);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _importing ? null : _importBestiary,
            icon: _importing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download),
            label: const Text('Importar bestiario a "Mis monstruos"'),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: bySpecies.entries.map((e) => _speciesTile(e.key, e.value)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _speciesTile(String species, List<Monster> levels) {
    final first = levels.first;
    return Card(
      child: ExpansionTile(
        leading: Icon(first.category.icon),
        title: Text(species),
        subtitle: Text('${first.category.label}  ·  Rango ${first.rank}  ·  ${levels.length} nivel(es)'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(alignment: Alignment.centerLeft, child: Text(first.description, style: const TextStyle(fontSize: 12.5))),
          ),
          ...levels.map((m) => ListTile(
                dense: true,
                title: Text('Nivel ${m.level}  ·  Vida ${m.maxHp}  ·  Daño ${m.damage}'),
                subtitle: Text(
                  'FUE ${m.stats.strength} · RES ${m.stats.constitution} · DES ${m.stats.dexterity} · '
                  'VEL ${m.stats.speed} · INT ${m.stats.intelligence} · SAB ${m.stats.wisdom} · '
                  'Ref ${m.stats.customStats['reflejos'] ?? 0}'
                  '${m.abilities.isNotEmpty ? "\n${m.abilities.first.name}: ${m.abilities.first.baseDamage} dmg" : ""}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                isThreeLine: m.abilities.isNotEmpty,
              )),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

// Extensión chica solo para mostrar la equivalencia de monedas en algún
// tooltip futuro sin tener que importar Currency en cada pantalla.
extension CurrencyLabel on int {
  String get asCI => '$this CI (${Currency.ciToCopper(this)} MC)';
}
