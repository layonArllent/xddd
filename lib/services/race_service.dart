import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/race.dart';

class RaceService {
  static const _fileName = 'races.json';

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<Race>> loadCustomRaces() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> data = jsonDecode(content);
      return data.map((e) => Race.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveCustomRaces(List<Race> races) async {
    final file = await _getFile();
    await file.writeAsString(jsonEncode(races.map((r) => r.toJson()).toList()));
  }
}
