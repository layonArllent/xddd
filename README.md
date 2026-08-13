# Soporte de Rol — Progreso actual

La app ya funciona como base jugable e instalable, con:

- **Creación de personaje con clases**: elige una clase predefinida (Guerrero, Mago, Pícaro, Clérigo, Bárbaro, Bardo) o crea tus propias clases con sus propios bonos de atributo.
- **Ficha de personaje**: foto, nivel/XP con subida automática, puntos de atributo para repartir manualmente, HP/Maná derivados de Constitución/Inteligencia (norma estándar de rol), sinergias entre atributos.
- **Sistema de Sinergias** (icono 🔗 en Personajes): además de las sinergias fijas de atributos, ahora puedes **definir tus propias sinergias** combinando dos tipos elementales (entre las habilidades desbloqueadas de un personaje) o dos clases (principal + secundaria). Cada una otorga un bono configurable — % de daño elemental, bono a un atributo, o HP/Maná máximo extra — que se activa solo, se muestra en la Ficha, y en el caso del daño elemental se aplica de verdad en Combate.
- **Árbol de habilidades** con zona de Talentos separada, prerrequisitos y coste en puntos.
- **Inventario completo**: categorías con icono (Arma, Armadura, Poción, Pergamino, Comida, Material, Objeto de misión, Objeto clave, Misceláneo), apilado automático de consumibles + ajuste manual de cantidad (+/-), consumibles que se usan de verdad (eligiendo cuántos usar a la vez), objetos que otorgan habilidades directamente al árbol.
- **Equipamiento real**: armas y armaduras se equipan/desequipan (una de cada a la vez); sus bonos de atributo y daño/defensa se reflejan al instante en las estadísticas efectivas del personaje. Tienen durabilidad = usos múltiples (a diferencia de los consumibles, no se gastan por unidad): cada uso baja 1 punto de durabilidad y al llegar a 0 el objeto se rompe y se desequipa solo.
- **Dados**: tirada animada en pseudo-3D, 4 skins intercambiables en cualquier momento, tiradas rápidas y personalizadas (XdY+Z), historial.
- **Ruleta personalizable**: segmentos y colores editables, animación de giro.
- **Estado corporal**: esqueleto completo (10 regiones), efectos de estado visibles arriba, todo editable a mano.
- **Diario** del personaje.
- **Bestiario (modo edición de monstruos)**: accesible desde el icono 🐾 en Personajes. Crea monstruos con categoría (Bestia, No-muerto, Humanoide, Dragón, Elemental, Demonio, Constructo, Otro), foto, nivel de dificultad, HP/daño/defensa, atributos con modificador, descripción, habilidades propias, **rareza** (Común a Legendario, cada una da más "slots" para potenciar atributos por encima de 10 — Común solo permite 1), y **drops posibles** que puede soltar al ser derrotado.
- **Combate por turnos**: botón ⚔️ en la ficha para elegir un rival del Bestiario. Tirada de acierto (d20 + modificador vs Clase de Armadura), daño real usando el arma equipada, críticos con probabilidad creciente (empieza en 20 natural y baja hasta 15 con cada golpe consecutivo sin crítico), uso de habilidades desbloqueadas (gastan Maná), uso de objetos en combate, huir con tirada de Destreza, eventos aleatorios tipo D&D, y al ganar: XP + tirada de loot de los drops configurados del monstruo.
- Todo se guarda automáticamente en el dispositivo (sin internet ni servidor)

## Opción A: Compilar el APK sin instalar nada (recomendado si no tienes Flutter)

Este proyecto ya trae un archivo (`.github/workflows/build-apk.yml`) que hace que **GitHub compile el APK por ti, gratis, en la nube**.

1. Crea una cuenta en https://github.com si no tienes una.
2. Crea un repositorio nuevo (puede ser privado).
3. Sube el **contenido** de esta carpeta a la raíz de ese repositorio (⚠️ ver aviso abajo — es el error más común y hace que la pestaña Actions se quede vacía):
   - Entra al repositorio en la web de GitHub → botón "Add file" → "Upload files".
   - Abre esta carpeta en tu computadora, **entra en ella**, selecciona TODO lo que hay dentro (`.github`, `lib`, `pubspec.yaml`, `README.md`, etc.) y arrástralo al navegador.
   - **No arrastres la carpeta `rpg_companion` en sí** — si lo haces, GitHub crea `rpg_companion/.github/...` en vez de `.github/...` en la raíz, y entonces la pestaña Actions nunca detecta el workflow porque no está donde GitHub lo busca.
4. Confirma que en la raíz del repositorio (no dentro de una subcarpeta) veas la carpeta `.github` — entra a ella en la web de GitHub y verifica que exista `workflows/build-apk.yml`. Si en vez de eso ves `rpg_companion/.github/...`, sube de nuevo siguiendo el paso 3.
5. Ve a la pestaña **Actions** de tu repositorio. Debería aparecer un proceso llamado "Build APK" corriendo automáticamente (tarda unos 3-5 minutos). Si la pestaña sigue vacía después de confirmar el paso 4, revisa en **Settings → Actions → General** que "Actions permissions" no esté puesto en "Disable actions".
6. Cuando termine (ícono verde ✔️), entra a ese resultado y baja hasta la sección **Artifacts**. Ahí vas a ver "rpg-companion-apk" — descárgalo.
7. Ese archivo descargado es un `.zip` que contiene el `app-release.apk`. Descomprímelo, pásalo a tu teléfono e instálalo.

Nota técnica: el repositorio solo trae el código Dart (`lib/`) y `pubspec.yaml`, sin las carpetas de plataforma (`android/`, `ios/`...). El workflow las genera solo con `flutter create .` antes de compilar, así que no hace falta subirlas ni generarlas a mano.

## Opción B: Compilarlo en tu propia PC

1. Abre esta carpeta en VS Code.
2. En una terminal dentro de esa carpeta, genera primero las carpetas de plataforma (el proyecto no las trae, igual que en la Opción A):
   ```
   flutter create . --platforms=android
   ```
3. Instala las dependencias:
   ```
   flutter pub get
   ```
4. Para probarlo en un emulador o celular conectado por USB:
   ```
   flutter run
   ```
5. Para generar el APK instalable:
   ```
   flutter build apk --release
   ```
   El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`. Cópialo a tu teléfono e instálalo (activando "orígenes desconocidos" si te lo pide).

## Proyecto funcionalmente completo

Con esto ya están las piezas principales: ficha de personaje con clases, sistema de niveles/estadísticas con equipo real, árbol de habilidades con talentos, inventario con categorías y objetos que se usan de verdad, bestiario con rareza y drops, y combate por turnos con dados, críticos y eventos. A partir de aquí, dime qué quieres ajustar, pulir, o qué función nueva agregar.
