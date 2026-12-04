import 'secure_random.dart';

/// Recovery phrase: 16 words picked from a 256-word Spanish list, so each
/// word encodes one random byte (128 bits of entropy in total).
///
/// The list is original to Cofre. Words have no accents and no "ñ" so the
/// phrase can be typed on any keyboard.
class RecoveryPhrase {
  RecoveryPhrase._(this.words);

  static const int wordCount = 16;

  final List<String> words;

  factory RecoveryPhrase.generate() {
    final bytes = randomBytes(wordCount);
    return RecoveryPhrase._([for (final b in bytes) wordlist[b]]);
  }

  /// Parses user input. Accepts mixed case, accents and extra spaces.
  /// Returns null if the input is not a valid phrase.
  static RecoveryPhrase? tryParse(String input) {
    final words = normalize(input)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length != wordCount) return null;
    if (!words.every(_index.containsKey)) return null;
    return RecoveryPhrase._(words);
  }

  static bool isValidWord(String word) =>
      _index.containsKey(normalize(word).trim());

  /// Canonical string used as KDF input.
  String get canonical => words.join(' ');

  @override
  String toString() => 'RecoveryPhrase(<redacted>)';

  static String normalize(String input) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final sb = StringBuffer();
    for (final ch in input.split('')) {
      final i = from.indexOf(ch);
      sb.write(i >= 0 ? to[i] : ch);
    }
    return sb
        .toString()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static final Map<String, int> _index = {
    for (var i = 0; i < wordlist.length; i++) wordlist[i]: i,
  };

  static const List<String> wordlist = [
    'abeja', 'abrigo', 'acero', 'agua', 'aguila', 'alba', 'alma', 'almendra', //
    'ancla', 'anillo', 'antena', 'arbol', 'arco', 'arena', 'arroz', 'astro',
    'atun', 'aula', 'avena', 'azucar', 'balsa', 'banco', 'barco', 'barro',
    'baston', 'bota', 'brazo', 'brisa', 'bronce', 'bruja', 'buey', 'burro',
    'caballo', 'cable', 'cabra', 'cacao', 'cactus', 'cadena', 'cafe', 'caja',
    'calle', 'cama', 'camino', 'campo', 'canal', 'canoa', 'caracol', 'carbon',
    'carta', 'casa', 'castillo', 'cebolla', 'cedro', 'cena', 'cereza', 'cielo',
    'cine', 'cinta', 'circo', 'ciudad', 'clavo', 'cobre', 'cofre', 'cohete',
    'colina', 'collar', 'color', 'cometa', 'conejo', 'copa', 'coral', 'corona',
    'corte', 'cuarzo', 'cubo', 'cuerda', 'cueva', 'cumbre', 'valle', 'vaca',
    'delfin',
    'desierto',
    'diamante',
    'dibujo',
    'disco',
    'dragon',
    'duna',
    'sal',
    'selva', 'elefante', 'enano', 'escoba', 'espejo', 'espiga', 'establo',
    'estrella', 'faro', 'feria', 'fiesta', 'flauta', 'flecha', 'flor', 'foca',
    'fogata', 'fresa', 'fruta', 'fuego', 'fuente', 'galleta', 'gallo', 'ganso',
    'gato', 'gema', 'gigante', 'globo', 'golfo', 'gorra', 'gota', 'grano',
    'granja', 'grillo', 'gruta', 'guante', 'guitarra', 'viento', 'hacha',
    'vela', 'harina', 'helado', 'hielo', 'hierro', 'higo', 'hilo', 'hoja',
    'hongo', 'horno', 'huerto', 'hueso', 'huevo', 'humo', 'iglesia', 'imagen',
    'isla', 'jabon', 'jaguar', 'jardin', 'jarra', 'jirafa', 'joya', 'juego',
    'jugo', 'lago', 'lamina', 'lampara', 'lana', 'lapiz', 'laurel', 'leche',
    'lechuza', 'lengua', 'leon', 'libro', 'lima', 'limon', 'lino', 'llama',
    'llave', 'lobo', 'loro', 'luna', 'lupa', 'madera', 'maiz', 'malla',
    'mango', 'manta', 'mapa', 'mar', 'marco', 'mesa', 'metal', 'miel', 'mina',
    'mirlo', 'molino', 'moneda', 'yate', 'montana', 'zorro', 'mosca', 'motor',
    'muela', 'mundo', 'museo', 'musica', 'volcan', 'nariz', 'nave', 'niebla',
    'nido', 'nieve', 'noche', 'norte', 'nube', 'nuez', 'oasis', 'ocaso',
    'oceano', 'oliva', 'olla', 'onda', 'tren', 'oruga', 'trigo', 'otono',
    'oveja', 'pala', 'paloma', 'taza', 'papel', 'parque', 'pasto', 'pato',
    'pavo', 'pera', 'perla', 'perro', 'silla', 'piano', 'piedra', 'pino',
    'pinza', 'pipa', 'pirata', 'planeta', 'plata', 'playa', 'pluma', 'polvo',
    'puente', 'puerta', 'pulpo', 'queso', 'radio', 'rama', 'rana', 'raton',
    'rayo', 'sol', 'reloj', 'rio', 'roble', 'roca', 'rosa', 'rueda', 'ruta',
  ];
}
