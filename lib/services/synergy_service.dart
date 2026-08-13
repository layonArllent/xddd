import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/synergy.dart';

class SynergyService {
  static const _fileName = 'synergies.json';

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<Synergy>> loadCustomSynergies() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> data = jsonDecode(content);
      return data.map((e) => Synergy.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveCustomSynergies(List<Synergy> synergies) async {
    final file = await _getFile();
    await file.writeAsString(jsonEncode(synergies.map((s) => s.toJson()).toList()));
  }
}
