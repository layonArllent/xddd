import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/character_class.dart';

class ClassService {
  static const _fileName = 'classes.json';

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<CharacterClass>> loadCustomClasses() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> data = jsonDecode(content);
      return data.map((e) => CharacterClass.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveCustomClasses(List<CharacterClass> classes) async {
    final file = await _getFile();
    await file.writeAsString(jsonEncode(classes.map((c) => c.toJson()).toList()));
  }
}
