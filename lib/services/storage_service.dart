import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/character.dart';

// Guarda y carga todo en un archivo JSON dentro del almacenamiento
// privado de la app. No requiere internet ni servidor.
class StorageService {
  static const _fileName = 'characters.json';

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<Character>> loadCharacters() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> data = jsonDecode(content);
      return data.map((e) => Character.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveCharacters(List<Character> characters) async {
    final file = await _getFile();
    final data = characters.map((c) => c.toJson()).toList();
    await file.writeAsString(jsonEncode(data));
  }
}
