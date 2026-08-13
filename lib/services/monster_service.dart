import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/monster.dart';

class MonsterService {
  static const _fileName = 'monsters.json';

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<Monster>> loadMonsters() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> data = jsonDecode(content);
      return data.map((e) => Monster.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveMonsters(List<Monster> monsters) async {
    final file = await _getFile();
    await file.writeAsString(jsonEncode(monsters.map((m) => m.toJson()).toList()));
  }
}
