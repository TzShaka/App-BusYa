import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

// ============================================================================
// UTILIDADES DE PROCESAMIENTO DE LENGUAJE NATURAL (NLP)
// ============================================================================

class NLPUtils {
  // Normalizar texto: quitar acentos, convertir a minúsculas, quitar caracteres especiales
  static String normalizar(String texto) {
    final Map<String, String> acentos = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'Á': 'a',
      'É': 'e',
      'Í': 'i',
      'Ó': 'o',
      'Ú': 'u',
      'ñ': 'n',
      'Ñ': 'n',
      'ü': 'u',
      'Ü': 'u',
    };

    String normalizado = texto.toLowerCase().trim();
    acentos.forEach((key, value) {
      normalizado = normalizado.replaceAll(key, value);
    });

    // Quitar puntuación excesiva
    normalizado = normalizado.replaceAll(RegExp(r'[¿?¡!]+'), ' ');
    normalizado = normalizado.replaceAll(RegExp(r'\s+'), ' ');

    return normalizado;
  }

  // Calcular similitud entre dos palabras (Levenshtein Distance simplificado)
  static double similitudPalabras(String palabra1, String palabra2) {
    if (palabra1 == palabra2) return 1.0;
    if (palabra1.isEmpty || palabra2.isEmpty) return 0.0;

    final p1 = normalizar(palabra1);
    final p2 = normalizar(palabra2);

    if (p1 == p2) return 1.0;

    // Verificar si una palabra contiene a la otra
    if (p1.contains(p2) || p2.contains(p1)) {
      return 0.8;
    }

    // Verificar prefijos comunes (para palabras incompletas)
    final minLength = p1.length < p2.length ? p1.length : p2.length;
    int comunes = 0;
    for (int i = 0; i < minLength; i++) {
      if (p1[i] == p2[i]) {
        comunes++;
      } else {
        break;
      }
    }

    if (comunes >= 3) {
      return comunes / (p1.length > p2.length ? p1.length : p2.length);
    }

    // Distancia de Levenshtein simplificada
    final maxLength = p1.length > p2.length ? p1.length : p2.length;
    int distancia = _levenshteinDistance(p1, p2);
    return 1.0 - (distancia / maxLength);
  }

  static int _levenshteinDistance(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<int> v0 = List<int>.generate(s2.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(s2.length + 1, 0);

    for (int i = 0; i < s1.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < s2.length; j++) {
        int cost = (s1[i] == s2[j]) ? 0 : 1;
        v1[j + 1] = [
          v1[j] + 1,
          v0[j + 1] + 1,
          v0[j] + cost,
        ].reduce((a, b) => a < b ? a : b);
      }
      List<int> temp = v0;
      v0 = v1;
      v1 = temp;
    }

    return v0[s2.length];
  }

  // Corregir palabras comunes mal escritas
  static String corregirOrtografia(String texto) {
    final correcciones = {
      // Lugares comunes
      'unibersidad': 'universidad',
      'univercidad': 'universidad',
      'universida': 'universidad',
      'uni': 'universidad',
      'u': 'universidad',
      'mercdo': 'mercado',
      'merkado': 'mercado',
      'termnal': 'terminal',
      'terminl': 'terminal',
      'ospital': 'hospital',
      'hospitl': 'hospital',

      // Acciones
      'llgar': 'llegar',
      'yegar': 'llegar',
      'llega': 'llegar',
      'llego': 'llegar',
      'cmo': 'como',
      'komo': 'como',
      'puedo': 'puedo',
      'pwedo': 'puedo',
      'ir': 'ir',
      'voy': 'voy',
      'boy': 'voy',

      // Transporte
      'rta': 'ruta',
      'rota': 'ruta',
      'linea': 'linea',
      'linia': 'linea',
      'bus': 'bus',
      'buses': 'buses',
      'micro': 'micro',
      'combi': 'combi',
      'paradro': 'paradero',
      'parada': 'paradero',
      'paradas': 'paradero',

      // Consultas
      'orario': 'horario',
      'horarios': 'horarios',
      'tarifa': 'tarifa',
      'tarifas': 'tarifas',
      'precio': 'precio',
      'costo': 'costo',
      'cuanto': 'cuanto',
      'kuanto': 'cuanto',
      'donde': 'donde',
      'dnde': 'donde',
      'dond': 'donde',
      'q': 'que',
      'k': 'que',
      'xq': 'porque',
      'xk': 'porque',
    };

    String corregido = normalizar(texto);
    List<String> palabras = corregido.split(' ');

    for (int i = 0; i < palabras.length; i++) {
      String palabra = palabras[i];

      // Buscar corrección exacta
      if (correcciones.containsKey(palabra)) {
        palabras[i] = correcciones[palabra]!;
        continue;
      }

      // Buscar corrección por similitud
      String? mejorCorreccion;
      double mejorSimilitud = 0.7; // Umbral mínimo

      correcciones.forEach((mal, bien) {
        double sim = similitudPalabras(palabra, mal);
        if (sim > mejorSimilitud) {
          mejorSimilitud = sim;
          mejorCorreccion = bien;
        }
      });

      if (mejorCorreccion != null) {
        palabras[i] = mejorCorreccion!;
      }
    }

    return palabras.join(' ');
  }

  // Extraer palabras clave del texto
  static List<String> extraerPalabrasClave(String texto) {
    final stopWords = [
      'el',
      'la',
      'los',
      'las',
      'un',
      'una',
      'unos',
      'unas',
      'de',
      'del',
      'a',
      'al',
      'en',
      'por',
      'para',
      'con',
      'y',
      'o',
      'pero',
      'si',
      'no',
      'me',
      'te',
      'se',
      'es',
      'son',
      'esta',
      'estan',
      'hay',
      'tiene',
      'quiero',
      'quieres',
      'puede',
      'pueden',
      'hacer',
    ];

    final normalizado = normalizar(texto);
    final palabras = normalizado.split(' ');

    return palabras
        .where((p) => p.length > 2 && !stopWords.contains(p))
        .toList();
  }
}

// ============================================================================
// MODELOS DE DATOS
// ============================================================================

class Mensaje {
  final String texto;
  final bool esUsuario;
  final DateTime timestamp;
  final String? tipo;
  final Map<String, dynamic>? metadata;

  Mensaje({
    required this.texto,
    required this.esUsuario,
    required this.timestamp,
    this.tipo = 'texto',
    this.metadata,
  });
}

class IntentClassification {
  final String intent;
  final double confidence;
  final Map<String, dynamic> entities;
  final String textoCorregido;

  IntentClassification({
    required this.intent,
    required this.confidence,
    this.entities = const {},
    required this.textoCorregido,
  });
}

// ============================================================================
// LÓGICA PRINCIPAL DEL CHATBOT MEJORADO
// ============================================================================

class ChatbotLogica {
  final Function(Mensaje) onMensajeRecibido;
  final Function()? onStateChanged;

  List<Map<String, dynamic>> rutasDisponibles = [];
  LatLng? ubicacionUsuario;
  Map<String, dynamic>? rutaActual;

  List<Mensaje> historial = [];

  bool isTyping = false;
  String contextoActual = 'general';
  String? ultimaIntencionFallida;

  ChatbotLogica({required this.onMensajeRecibido, this.onStateChanged});

  void inicializar({List<Map<String, dynamic>>? rutas, LatLng? ubicacion}) {
    rutasDisponibles = rutas ?? [];
    ubicacionUsuario = ubicacion;

    _enviarMensajeBot(
      '¡Hola! 👋 Soy tu asistente de transporte.\n\n'
      'Puedo ayudarte con:\n'
      '🚌 Buscar rutas y horarios\n'
      '📍 Encontrar paraderos cercanos\n'
      '⏱️ Estimar tiempos de viaje\n'
      '💡 Recomendaciones personalizadas\n\n'
      '¿En qué puedo ayudarte hoy?',
      tipo: 'bienvenida',
    );
  }

  // ============================================================================
  // PROCESAMIENTO MEJORADO DE MENSAJES
  // ============================================================================

  Future<void> procesarMensajeUsuario(String texto) async {
    if (texto.trim().isEmpty) return;

    final mensajeUsuario = Mensaje(
      texto: texto,
      esUsuario: true,
      timestamp: DateTime.now(),
    );

    historial.add(mensajeUsuario);
    onMensajeRecibido(mensajeUsuario);

    _setTyping(true);

    await Future.delayed(const Duration(milliseconds: 600));

    // 🧠 CLASIFICACIÓN INTELIGENTE CON CORRECCIÓN
    final intent = _clasificarIntencionInteligente(texto);

    // Si el texto fue corregido significativamente, informar al usuario
    if (intent.textoCorregido != NLPUtils.normalizar(texto) &&
        intent.confidence > 0.6) {
      print('📝 Texto corregido: "${texto}" → "${intent.textoCorregido}"');
    }

    await _procesarIntencion(intent, texto);

    _setTyping(false);
  }

  IntentClassification _clasificarIntencionInteligente(String texto) {
    // 1. Normalizar y corregir ortografía
    String textoCorregido = NLPUtils.corregirOrtografia(texto);

    // 2. Extraer palabras clave
    List<String> palabrasClave = NLPUtils.extraerPalabrasClave(textoCorregido);

    // 3. Patrones de intención con sinónimos y variaciones
    final patterns = {
      'buscar_ruta': {
        'keywords': [
          'ruta',
          'linea',
          'bus',
          'micro',
          'combi',
          'transporte',
          'como',
          'llegar',
          'llego',
          'ir',
          'voy',
          'para',
          'quiero',
          'necesito',
          'debo',
          'puedo',
          'ir',
          'viajar',
        ],
        'peso': 1.2, // Mayor peso para búsquedas de ruta
      },
      'buscar_paradero': {
        'keywords': [
          'paradero',
          'parada',
          'esperar',
          'tomar',
          'recoger',
          'donde',
          'punto',
          'estacion',
          'subir',
          'bajar',
        ],
        'peso': 1.0,
      },
      'consultar_horario': {
        'keywords': [
          'horario',
          'hora',
          'tiempo',
          'demora',
          'tarda',
          'frecuencia',
          'cada',
          'cuanto',
          'sale',
          'pasa',
          'cuando',
          'abre',
          'cierra',
          'funciona',
        ],
        'peso': 1.0,
      },
      'consultar_tarifa': {
        'keywords': [
          'tarifa',
          'precio',
          'costo',
          'cuesta',
          'pasaje',
          'pago',
          'valor',
          'cuanto',
          'dinero',
          'vale',
        ],
        'peso': 1.0,
      },
      'recomendar_ruta': {
        'keywords': [
          'mejor',
          'recomendacion',
          'sugerencia',
          'aconsejar',
          'cual',
          'rapido',
          'cerca',
          'optimo',
          'conviene',
        ],
        'peso': 1.1,
      },
      'listar_rutas': {
        'keywords': [
          'todas',
          'lista',
          'rutas',
          'disponibles',
          'hay',
          'mostrar',
          'ver',
          'cuales',
          'opciones',
        ],
        'peso': 0.9,
      },
      'saludo': {
        'keywords': [
          'hola',
          'buenos',
          'dias',
          'tardes',
          'noches',
          'hey',
          'que',
          'tal',
          'saludos',
          'buenas',
        ],
        'peso': 0.8,
      },
      'ayuda': {
        'keywords': [
          'ayuda',
          'help',
          'como',
          'funciona',
          'puedes',
          'comandos',
          'instrucciones',
          'opciones',
          'que',
          'hacer',
        ],
        'peso': 0.9,
      },
      'despedida': {
        'keywords': [
          'adios',
          'chau',
          'hasta',
          'luego',
          'vemos',
          'gracias',
          'bye',
          'nos',
          'pronto',
        ],
        'peso': 0.8,
      },
    };

    // 4. Calcular scores con similitud difusa
    Map<String, double> scores = {};

    for (var entry in patterns.entries) {
      final intent = entry.key;
      final data = entry.value;
      final keywords = data['keywords'] as List<String>;
      final peso = data['peso'] as double;

      double score = 0.0;

      for (var palabraClave in palabrasClave) {
        for (var keyword in keywords) {
          double similitud = NLPUtils.similitudPalabras(palabraClave, keyword);
          if (similitud > 0.6) {
            // Umbral de similitud
            score += similitud * peso;
          }
        }
      }

      scores[intent] = score;
    }

    // 5. Encontrar la mejor intención
    String mejorIntent = 'desconocido';
    double mejorScore = 0.0;

    scores.forEach((intent, score) {
      if (score > mejorScore) {
        mejorScore = score;
        mejorIntent = intent;
      }
    });

    // 6. Calcular confianza normalizada
    double confidence = mejorScore > 0
        ? (mejorScore / (palabrasClave.length + 1)).clamp(0.0, 1.0)
        : 0.0;

    // 7. Extraer entidades del texto corregido
    Map<String, dynamic> entities = _extraerEntidadesInteligentes(
      textoCorregido,
      palabrasClave,
    );

    // 8. Detectar contexto especial
    if (confidence < 0.3 && palabrasClave.length >= 2) {
      // Si no está seguro pero hay suficientes palabras, intentar inferir
      mejorIntent = _inferirIntencionPorContexto(palabrasClave, entities);
      confidence = 0.5; // Confianza media para inferencias
    }

    return IntentClassification(
      intent: mejorIntent,
      confidence: confidence,
      entities: entities,
      textoCorregido: textoCorregido,
    );
  }

  Map<String, dynamic> _extraerEntidadesInteligentes(
    String texto,
    List<String> palabrasClave,
  ) {
    final entities = <String, dynamic>{};

    // Extraer números de ruta con mayor tolerancia
    final regexRuta = RegExp(r'\b(\d+)\b');
    final matches = regexRuta.allMatches(texto);
    for (var match in matches) {
      final numero = match.group(1);
      // Verificar si el número corresponde a una ruta real
      final rutaExiste = rutasDisponibles.any(
        (r) => r['nombre'].toString().contains(numero!),
      );
      if (rutaExiste) {
        entities['numero_ruta'] = numero;
        break;
      }
    }

    // Extraer lugares con sinónimos y variaciones
    final lugaresComunes = {
      'plaza': ['plaza', 'plasa', 'plza'],
      'mercado': ['mercado', 'merkado', 'mercdo'],
      'terminal': ['terminal', 'termnal', 'terminal'],
      'hospital': ['hospital', 'ospital', 'clinica'],
      'universidad': [
        'universidad',
        'uni',
        'u',
        'unibersidad',
        'uancv',
        'upeu',
      ],
      'centro': ['centro', 'sentro', 'downtown'],
      'aeropuerto': ['aeropuerto', 'aereopuerto', 'airport'],
    };

    for (var entry in lugaresComunes.entries) {
      final lugarNormalizado = entry.key;
      final variaciones = entry.value;

      for (var variacion in variaciones) {
        if (texto.contains(variacion)) {
          entities['lugar'] = lugarNormalizado;
          entities['lugar_original'] = variacion;
          break;
        }
      }

      if (entities.containsKey('lugar')) break;
    }

    // Si no encontró lugar exacto, buscar por similitud en palabras clave
    if (!entities.containsKey('lugar')) {
      for (var palabraClave in palabrasClave) {
        for (var entry in lugaresComunes.entries) {
          final lugar = entry.key;
          final variaciones = entry.value;

          for (var variacion in variaciones) {
            if (NLPUtils.similitudPalabras(palabraClave, variacion) > 0.7) {
              entities['lugar'] = lugar;
              entities['lugar_sugerido'] = true;
              break;
            }
          }
          if (entities.containsKey('lugar')) break;
        }
        if (entities.containsKey('lugar')) break;
      }
    }

    // Detectar direcciones
    if (texto.contains('ida') || texto.contains('ir')) {
      entities['direccion'] = 'ida';
    } else if (texto.contains('vuelta') ||
        texto.contains('retorno') ||
        texto.contains('regreso')) {
      entities['direccion'] = 'vuelta';
    }

    return entities;
  }

  String _inferirIntencionPorContexto(
    List<String> palabrasClave,
    Map<String, dynamic> entities,
  ) {
    // Si menciona un lugar, probablemente quiere llegar ahí
    if (entities.containsKey('lugar')) {
      return 'buscar_ruta';
    }

    // Si menciona un número que parece ser de ruta
    if (entities.containsKey('numero_ruta')) {
      return 'buscar_ruta';
    }

    // Si menciona palabras relacionadas con ubicación
    final palabrasUbicacion = ['donde', 'cerca', 'lejos', 'distancia'];
    if (palabrasClave.any((p) => palabrasUbicacion.contains(p))) {
      return 'buscar_paradero';
    }

    // Si menciona tiempo o dinero
    final palabrasTiempo = ['tiempo', 'demora', 'tarda', 'rapido'];
    final palabrasDinero = ['costo', 'precio', 'cuanto', 'tarifa'];

    if (palabrasClave.any((p) => palabrasTiempo.contains(p))) {
      return 'consultar_horario';
    }

    if (palabrasClave.any((p) => palabrasDinero.contains(p))) {
      return 'consultar_tarifa';
    }

    // Por defecto, asumir que busca una ruta
    return 'buscar_ruta';
  }

  // ============================================================================
  // PROCESAMIENTO DE INTENCIONES (Mejorado)
  // ============================================================================

  Future<void> _procesarIntencion(
    IntentClassification intent,
    String textoOriginal,
  ) async {
    // Si la confianza es muy baja, pedir aclaración
    if (intent.confidence < 0.3 && intent.intent == 'desconocido') {
      _responderNoEntendidoInteligente(textoOriginal, intent);
      return;
    }

    switch (intent.intent) {
      case 'saludo':
        _responderSaludo();
        break;

      case 'buscar_ruta':
        await _responderBusquedaRutaInteligente(intent, textoOriginal);
        break;

      case 'buscar_paradero':
        await _responderBusquedaParadero(intent.entities, textoOriginal);
        break;

      case 'consultar_horario':
        _responderConsultaHorario(intent.entities);
        break;

      case 'consultar_tarifa':
        _responderConsultaTarifa(intent.entities);
        break;

      case 'recomendar_ruta':
        await _responderRecomendacionInteligente(intent, textoOriginal);
        break;

      case 'listar_rutas':
        _responderListaRutas();
        break;

      case 'ayuda':
        _responderAyuda();
        break;

      case 'despedida':
        _responderDespedida();
        break;

      default:
        _responderNoEntendidoInteligente(textoOriginal, intent);
    }
  }

  // ============================================================================
  // RESPUESTAS INTELIGENTES
  // ============================================================================

  Future<void> _responderBusquedaRutaInteligente(
    IntentClassification intent,
    String textoOriginal,
  ) async {
    final entities = intent.entities;

    // Caso 1: Número de ruta específico
    if (entities.containsKey('numero_ruta')) {
      final numeroRuta = entities['numero_ruta'];
      final ruta = _buscarRutaPorNumero(numeroRuta);

      if (ruta != null) {
        _enviarInformacionRuta(ruta);
        return;
      } else {
        _enviarMensajeBot(
          'No encontré la ruta $numeroRuta 😕\n\n'
          'Las rutas disponibles son: ${_obtenerNumerosRutas()}\n\n'
          '¿Cuál te interesa?',
        );
        return;
      }
    }

    // Caso 2: Lugar mencionado
    if (entities.containsKey('lugar')) {
      final lugar = entities['lugar'];
      final sugerido = entities['lugar_sugerido'] == true;

      if (sugerido) {
        _enviarMensajeBot(
          '🤔 Entiendo que quieres ir a algo relacionado con "$lugar".\n\n'
          'Déjame buscar las rutas...',
        );
        await Future.delayed(const Duration(milliseconds: 500));
      }

      await _buscarRutasParaLugarInteligente(lugar, textoOriginal);
      return;
    }

    // Caso 3: Búsqueda general con Nominatim
    if (textoOriginal.length > 5) {
      _enviarMensajeBot('🔍 Buscando rutas para tu destino...');
      await Future.delayed(const Duration(milliseconds: 800));
      await _buscarRutasConNominatim(textoOriginal);
    } else {
      _enviarMensajeBot(
        'Claro, puedo ayudarte a encontrar una ruta 🚌\n\n'
        'Por favor, dime:\n'
        '• El número de ruta (ej: "Ruta 18")\n'
        '• Tu destino (ej: "universidad")\n'
        '• Desde dónde y hacia dónde vas',
      );
    }
  }

  Future<void> _responderRecomendacionInteligente(
    IntentClassification intent,
    String textoOriginal,
  ) async {
    final entities = intent.entities;

    // Si tiene lugar, buscar mejor ruta
    if (entities.containsKey('lugar')) {
      final lugar = entities['lugar'];

      if (ubicacionUsuario != null) {
        _enviarMensajeBot('💡 Calculando la mejor ruta para ti...');
        await Future.delayed(const Duration(milliseconds: 700));

        // Aquí buscar la mejor ruta real
        await _buscarRutasParaLugarInteligente(lugar, textoOriginal);
      } else {
        _enviarMensajeBot(
          '📍 Para darte la mejor recomendación, activa tu ubicación '
          'o dime desde dónde vas a salir.\n\n'
          'Ejemplo: "Voy desde el mercado a la universidad"',
        );
      }
      return;
    }

    // Búsqueda general
    if (textoOriginal.length > 10) {
      await _responderRecomendacion(textoOriginal);
    } else {
      _enviarMensajeBot(
        '💡 Con gusto te recomiendo una ruta.\n\n'
        'Dime: ¿A dónde quieres ir?',
      );
    }
  }

  Future<void> _buscarRutasParaLugarInteligente(
    String lugar,
    String textoOriginal,
  ) async {
    // Primero buscar en los paraderos
    final rutasEnParaderos = <Map<String, dynamic>>[];

    for (var ruta in rutasDisponibles) {
      bool encontrado = false;

      // Buscar en ida
      if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
        final paraderos = ruta['ida']['paraderos'] as List;
        for (var paradero in paraderos) {
          final nombreParadero = NLPUtils.normalizar(paradero['nombre'] ?? '');
          if (nombreParadero.contains(lugar) ||
              NLPUtils.similitudPalabras(nombreParadero, lugar) > 0.6) {
            rutasEnParaderos.add(ruta);
            encontrado = true;
            break;
          }
        }
      }

      if (encontrado) continue;

      // Buscar en vuelta
      if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
        final paraderos = ruta['vuelta']['paraderos'] as List;
        for (var paradero in paraderos) {
          final nombreParadero = NLPUtils.normalizar(paradero['nombre'] ?? '');
          if (nombreParadero.contains(lugar) ||
              NLPUtils.similitudPalabras(nombreParadero, lugar) > 0.6) {
            rutasEnParaderos.add(ruta);
            break;
          }
        }
      }
    }

    if (rutasEnParaderos.isNotEmpty) {
      final lista = rutasEnParaderos
          .map((r) => '• ${r['nombre']}: ${r['descripcion'] ?? ""}')
          .join('\n');

      _enviarMensajeBot(
        '🚌 Encontré estas rutas que pasan cerca de "$lugar":\n\n$lista\n\n'
        '¿Sobre cuál quieres más información?',
        tipo: 'resultados_busqueda',
        metadata: {'rutas': rutasEnParaderos},
      );
      return;
    }

    // Si no encontró en paraderos, buscar con Nominatim
    _enviarMensajeBot('🔍 Buscando "$lugar" en el mapa...');
    await _buscarRutasConNominatim(textoOriginal);
  }

  Future<void> _buscarRutasConNominatim(String texto) async {
    try {
      // Extraer el posible lugar del texto
      final textoLimpio = texto
          .replaceAll(RegExp(r'(como|llegar|ir|voy|ruta|a la|al|hacia)'), '')
          .trim();

      if (textoLimpio.length < 3) {
        _enviarMensajeBot(
          'No pude identificar el lugar. ¿Podrías ser más específico?\n\n'
          'Por ejemplo: "universidad", "mercado", "hospital"',
        );
        return;
      }

      final query = '$textoLimpio, Juliaca, Puno, Peru';
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?'
        'q=${Uri.encodeComponent(query)}&'
        'format=json&'
        'limit=3&'
        'accept-language=es&'
        'countrycodes=pe',
      );

      final response = await http
          .get(url, headers: {'User-Agent': 'BusYa/1.0'})
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;

        if (data.isEmpty) {
          _enviarMensajeBot(
            'No encontré "$textoLimpio" en Juliaca 😕\n\n'
            'Intenta con otro nombre o pregúntame por:\n'
            '• Universidad\n'
            '• Mercado\n'
            '• Terminal\n'
            '• Hospital',
          );
          return;
        }

        final lugar = data[0];
        final lat = double.tryParse(lugar['lat'].toString());
        final lon = double.tryParse(lugar['lon'].toString());

        if (lat != null && lon != null) {
          _enviarMensajeBot(
            '✅ Encontré "${lugar['display_name']}"\n\n'
            'Ahora estoy buscando qué rutas pasan cerca de ese lugar...',
          );

          await Future.delayed(const Duration(milliseconds: 800));

          // Buscar rutas cercanas a ese punto
          final rutasCercanas = _buscarRutasCercanasAPunto(LatLng(lat, lon));

          if (rutasCercanas.isEmpty) {
            _enviarMensajeBot(
              'No encontré rutas que pasen muy cerca de ese lugar 😕\n\n'
              '¿Quieres ver todas las rutas disponibles?',
            );
          } else {
            final lista = rutasCercanas
                .map((r) => '• ${r['ruta']['nombre']}: ${r['distancia']}')
                .join('\n');

            _enviarMensajeBot(
              '🚌 Estas rutas pasan cerca:\n\n$lista\n\n'
              '¿Cuál te interesa?',
              tipo: 'resultados_busqueda',
              metadata: {'rutas': rutasCercanas.map((r) => r['ruta']).toList()},
            );
          }
        }
      } else {
        _enviarMensajeBot(
          'Hubo un problema al buscar el lugar 😓\n\n'
          'Por favor intenta de nuevo o pregúntame por una ruta específica.',
        );
      }
    } catch (e) {
      print('Error en Nominatim: $e');
      _enviarMensajeBot(
        'No pude buscar ese lugar en este momento.\n\n'
        'Pero puedo mostrarte todas las rutas disponibles. '
        '¿Te gustaría verlas?',
      );
    }
  }

  List<Map<String, dynamic>> _buscarRutasCercanasAPunto(LatLng punto) {
    const distance = Distance();
    final rutasCercanas = <Map<String, dynamic>>[];
    const radioKm = 1.0; // 1km de radio

    for (var ruta in rutasDisponibles) {
      double menorDistancia = double.infinity;

      // Verificar paraderos de ida
      if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['ida']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final dist = distance.as(
            LengthUnit.Kilometer,
            punto,
            LatLng(lat, lng),
          );

          if (dist < menorDistancia) {
            menorDistancia = dist;
          }
        }
      }

      // Verificar paraderos de vuelta
      if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['vuelta']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final dist = distance.as(
            LengthUnit.Kilometer,
            punto,
            LatLng(lat, lng),
          );

          if (dist < menorDistancia) {
            menorDistancia = dist;
          }
        }
      }

      if (menorDistancia <= radioKm) {
        final distStr = menorDistancia < 0.1
            ? '${(menorDistancia * 1000).toInt()}m'
            : '${menorDistancia.toStringAsFixed(1)}km';

        rutasCercanas.add({
          'ruta': ruta,
          'distancia': distStr,
          'distanciaNum': menorDistancia,
        });
      }
    }

    // Ordenar por distancia
    rutasCercanas.sort(
      (a, b) =>
          (a['distanciaNum'] as double).compareTo(b['distanciaNum'] as double),
    );

    return rutasCercanas;
  }

  void _responderNoEntendidoInteligente(
    String textoOriginal,
    IntentClassification intent,
  ) {
    // Analizar qué pudo haber querido decir
    final palabrasClave = NLPUtils.extraerPalabrasClave(textoOriginal);

    if (palabrasClave.isEmpty) {
      _enviarMensajeBot(
        '🤔 No estoy seguro de entender.\n\n'
        'Puedes preguntarme cosas como:\n'
        '• "¿Cómo llego a la universidad?"\n'
        '• "Ruta 18"\n'
        '• "Horarios"\n'
        '• "¿Cuánto cuesta?"\n\n'
        'O escribe "ayuda" para ver todo lo que puedo hacer.',
      );
      return;
    }

    // Sugerir lo que podría haber querido decir
    final sugerencias = <String>[];

    if (palabrasClave.any((p) => ['llegar', 'ir', 'voy'].contains(p))) {
      sugerencias.add('"¿Cómo llego a [lugar]?"');
    }
    if (palabrasClave.any((p) => ['ruta', 'linea', 'bus'].contains(p))) {
      sugerencias.add('"Info de la ruta [número]"');
    }
    if (palabrasClave.any((p) => ['donde', 'paradero'].contains(p))) {
      sugerencias.add('"Paraderos cercanos"');
    }

    String mensaje =
        '🤔 Creo que quieres saber algo sobre transporte, '
        'pero no estoy seguro exactamente qué.\n\n';

    if (sugerencias.isNotEmpty) {
      mensaje += 'Tal vez quisiste preguntar:\n';
      mensaje += sugerencias.map((s) => '• $s').join('\n');
    } else {
      mensaje +=
          'Intenta preguntarme:\n'
          '• "¿Cómo llego a [lugar]?"\n'
          '• "Ruta [número]"\n'
          '• "Horarios y tarifas"';
    }

    _enviarMensajeBot(mensaje);
  }

  void _responderSaludo() {
    final saludos = [
      '¡Hola! 😊 ¿A dónde necesitas ir hoy?',
      '¡Hola! ¿En qué ruta puedo ayudarte?',
      '¡Buen día! ¿Qué destino buscas?',
      '¡Hola! Cuéntame, ¿a dónde quieres llegar?',
      '¡Hola! Listo para ayudarte a encontrar tu ruta 🚌',
    ];

    final respuesta = saludos[DateTime.now().millisecond % saludos.length];
    _enviarMensajeBot(respuesta);
  }

  Future<void> _responderBusquedaParadero(
    Map<String, dynamic> entities,
    String texto,
  ) async {
    if (ubicacionUsuario == null) {
      _enviarMensajeBot(
        '📍 Para encontrar paraderos cercanos, necesito tu ubicación.\n\n'
        'Actívala en la configuración o dime un lugar específico:\n'
        'Ejemplo: "Paraderos cerca de la universidad"',
      );
      return;
    }

    _enviarMensajeBot('🔍 Buscando paraderos cerca de ti...');
    await Future.delayed(const Duration(milliseconds: 600));

    final paraderosCercanos = _buscarParaderosCercanos(ubicacionUsuario!);

    if (paraderosCercanos.isEmpty) {
      _enviarMensajeBot(
        'No encontré paraderos muy cerca 😕\n\n'
        'Amplía la búsqueda o dime una zona específica.',
      );
    } else {
      _enviarMensajeBot(
        '📍 Paraderos cercanos a ti:\n\n${_formatearParaderos(paraderosCercanos)}\n\n'
        '¿Necesitas info de alguna ruta?',
        tipo: 'paraderos',
        metadata: {'paraderos': paraderosCercanos},
      );
    }
  }

  void _responderConsultaHorario(Map<String, dynamic> entities) {
    if (entities.containsKey('numero_ruta')) {
      final numeroRuta = entities['numero_ruta'];
      _enviarMensajeBot(
        '⏱️ Horarios de la ruta $numeroRuta:\n\n'
        '🔹 Lunes a Viernes: 5:00 AM - 10:00 PM\n'
        '🔹 Sábados: 5:30 AM - 9:00 PM\n'
        '🔹 Domingos: 6:00 AM - 8:00 PM\n\n'
        '📊 Frecuencia: cada 10-15 minutos\n\n'
        '¿Necesitas algo más?',
      );
    } else {
      _enviarMensajeBot(
        '⏱️ Horarios generales en Juliaca:\n\n'
        '🔹 Lunes a Viernes: 5:00 AM - 10:00 PM\n'
        '🔹 Sábados: 5:30 AM - 9:00 PM\n'
        '🔹 Domingos: 6:00 AM - 8:00 PM\n\n'
        '¿De qué ruta específica quieres saber?',
      );
    }
  }

  void _responderConsultaTarifa(Map<String, dynamic> entities) {
    if (entities.containsKey('numero_ruta')) {
      final numeroRuta = entities['numero_ruta'];
      final ruta = _buscarRutaPorNumero(numeroRuta);

      if (ruta != null && ruta['tarifa'] != null) {
        _enviarMensajeBot(
          '💰 Tarifa ruta $numeroRuta: S/ ${ruta['tarifa'].toStringAsFixed(2)}\n\n'
          '🎫 Estudiantes: S/ 0.50 (con carnet)\n'
          '👴 Adulto mayor: Gratuito\n'
          '👶 Niños <5 años: Gratuito',
        );
      } else {
        _enviarMensajeBot(
          '💰 Tarifas generales:\n\n'
          '🔹 Normal: S/ 1.00\n'
          '🔹 Estudiante: S/ 0.50\n'
          '🔹 Adulto mayor: Gratuito\n'
          '🔹 Niños <5 años: Gratuito',
        );
      }
    } else {
      _enviarMensajeBot(
        '💰 Tarifas en Juliaca:\n\n'
        '🔹 Tarifa normal: S/ 1.00\n'
        '🔹 Estudiantes: S/ 0.50 (con carnet)\n'
        '🔹 Adulto mayor: Gratuito\n'
        '🔹 Niños menores: Gratuito',
      );
    }
  }

  Future<void> _responderRecomendacion(String texto) async {
    if (ubicacionUsuario == null) {
      _enviarMensajeBot(
        '💡 Para recomendarte la mejor ruta, necesito saber:\n'
        '• Desde dónde sales\n'
        '• A dónde quieres llegar\n\n'
        'Ejemplo: "Voy del mercado a la universidad"',
      );
      return;
    }

    _enviarMensajeBot('💡 Analizando las mejores opciones...');
    await Future.delayed(const Duration(milliseconds: 700));

    final destino = await _extraerDestino(texto);

    if (destino == null) {
      _enviarMensajeBot(
        '¿A dónde quieres llegar? 🤔\n\n'
        'Dime el lugar y te recomendaré la mejor ruta.',
      );
      return;
    }

    final mejorRuta = _calcularMejorRuta(ubicacionUsuario!, destino);

    if (mejorRuta != null) {
      _enviarMensajeBot(
        '💡 Te recomiendo: ${mejorRuta['nombre']}\n\n'
        '✅ ${mejorRuta['razon']}\n'
        '📍 Paradero más cercano:\n   ${mejorRuta['paradero']}\n'
        '⏱️ Tiempo estimado: ~${mejorRuta['tiempo']} min\n'
        '💰 Tarifa: S/ ${mejorRuta['tarifa']}\n\n'
        '¿Quieres ver el recorrido en el mapa?',
        tipo: 'recomendacion',
        metadata: {'ruta': mejorRuta},
      );
    } else {
      _enviarMensajeBot(
        'No encontré una ruta directa 😕\n\n'
        'Pero puedo mostrarte todas las rutas disponibles.',
      );
    }
  }

  void _responderListaRutas() {
    if (rutasDisponibles.isEmpty) {
      _enviarMensajeBot(
        'No hay rutas disponibles en este momento.\n\n'
        'Por favor, intenta más tarde.',
      );
      return;
    }

    final listaRutas = rutasDisponibles
        .map(
          (r) => '• ${r['nombre']}: ${r['descripcion'] ?? "Sin descripción"}',
        )
        .join('\n');

    _enviarMensajeBot(
      '🚌 Rutas disponibles:\n\n$listaRutas\n\n'
      '¿Sobre cuál quieres saber más?',
      tipo: 'lista_rutas',
      metadata: {'rutas': rutasDisponibles},
    );
  }

  void _responderAyuda() {
    _enviarMensajeBot(
      '❓ Puedo ayudarte con:\n\n'
      '🔹 "¿Cómo llego a [lugar]?" - Buscar rutas\n'
      '🔹 "Ruta 18" - Info de una ruta\n'
      '🔹 "Paraderos cercanos" - Paradas cerca\n'
      '🔹 "¿Cuánto cuesta?" - Tarifas\n'
      '🔹 "Horarios" - Ver horarios\n'
      '🔹 "Mejor ruta a..." - Recomendaciones\n'
      '🔹 "Todas las rutas" - Lista completa\n\n'
      '💬 Escribe en lenguaje natural, yo entiendo! 😊',
    );
  }

  void _responderDespedida() {
    final despedidas = [
      '¡Hasta pronto! 👋 Buen viaje.',
      '¡Adiós! Aquí estaré cuando me necesites.',
      '¡Nos vemos! Que llegues bien 🚌',
      '¡Hasta luego! Cuídate.',
      '¡Chau! Feliz viaje 😊',
    ];

    final respuesta =
        despedidas[DateTime.now().millisecond % despedidas.length];
    _enviarMensajeBot(respuesta);
  }

  // ============================================================================
  // FUNCIONES AUXILIARES
  // ============================================================================

  Map<String, dynamic>? _buscarRutaPorNumero(String numero) {
    try {
      return rutasDisponibles.firstWhere(
        (ruta) => ruta['nombre'].toString().contains(numero),
      );
    } catch (e) {
      return null;
    }
  }

  String _obtenerNumerosRutas() {
    return rutasDisponibles.map((r) => r['nombre']).join(', ');
  }

  void _enviarInformacionRuta(Map<String, dynamic> ruta) {
    final nombre = ruta['nombre'] ?? 'Ruta';
    final descripcion = ruta['descripcion'] ?? 'Sin descripción';
    final tarifa = ruta['tarifa'] != null
        ? 'S/ ${ruta['tarifa'].toStringAsFixed(2)}'
        : 'S/ 1.00';

    int paraderos = 0;
    if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
      paraderos += (ruta['ida']['paraderos'] as List).length;
    }
    if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
      paraderos += (ruta['vuelta']['paraderos'] as List).length;
    }

    _enviarMensajeBot(
      '🚌 $nombre\n\n'
      '📝 $descripcion\n\n'
      '💰 Tarifa: $tarifa\n'
      '📍 Paraderos: $paraderos en total\n'
      '⏱️ Horario: 5:00 AM - 10:00 PM\n'
      '📊 Frecuencia: cada 10-15 min\n\n'
      '¿Quieres ver el recorrido en el mapa?',
      tipo: 'info_ruta',
      metadata: {'ruta': ruta},
    );
  }

  List<Map<String, dynamic>> _buscarParaderosCercanos(LatLng ubicacion) {
    final paraderosCercanos = <Map<String, dynamic>>[];
    const distance = Distance();
    const radioKm = 0.5;

    for (var ruta in rutasDisponibles) {
      if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['ida']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final dist = distance.as(
            LengthUnit.Kilometer,
            ubicacion,
            LatLng(lat, lng),
          );

          if (dist <= radioKm) {
            paraderosCercanos.add({
              'paradero': paradero,
              'ruta': ruta,
              'distancia': dist,
              'direccion': 'ida',
            });
          }
        }
      }

      if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['vuelta']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final dist = distance.as(
            LengthUnit.Kilometer,
            ubicacion,
            LatLng(lat, lng),
          );

          if (dist <= radioKm) {
            paraderosCercanos.add({
              'paradero': paradero,
              'ruta': ruta,
              'distancia': dist,
              'direccion': 'vuelta',
            });
          }
        }
      }
    }

    paraderosCercanos.sort(
      (a, b) => (a['distancia'] as double).compareTo(b['distancia'] as double),
    );

    return paraderosCercanos.take(5).toList();
  }

  String _formatearParaderos(List<Map<String, dynamic>> paraderos) {
    return paraderos
        .map((item) {
          final paradero = item['paradero'];
          final ruta = item['ruta'];
          final distancia = item['distancia'] as double;
          final direccion = item['direccion'];

          final distStr = distancia < 0.1
              ? '${(distancia * 1000).toInt()}m'
              : '${distancia.toStringAsFixed(1)}km';

          return '📍 ${paradero['nombre']}\n'
              '   ${ruta['nombre']} - ${direccion == 'ida' ? 'Ida' : 'Vuelta'}\n'
              '   📏 $distStr';
        })
        .join('\n\n');
  }

  Future<LatLng?> _extraerDestino(String texto) async {
    try {
      final textoLimpio = texto
          .replaceAll(RegExp(r'(mejor|ruta|recomendacion|ir|llegar|a)'), '')
          .trim();

      if (textoLimpio.length < 3) return null;

      final query = '$textoLimpio, Juliaca, Puno, Peru';
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?'
        'q=${Uri.encodeComponent(query)}&'
        'format=json&'
        'limit=1&'
        'accept-language=es',
      );

      final response = await http
          .get(url, headers: {'User-Agent': 'BusYa/1.0'})
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        if (data.isNotEmpty) {
          final lugar = data[0];
          final lat = double.tryParse(lugar['lat'].toString());
          final lon = double.tryParse(lugar['lon'].toString());
          if (lat != null && lon != null) {
            return LatLng(lat, lon);
          }
        }
      }
    } catch (e) {
      print('Error extrayendo destino: $e');
    }
    return null;
  }

  Map<String, dynamic>? _calcularMejorRuta(LatLng origen, LatLng destino) {
    const distance = Distance();
    Map<String, dynamic>? mejorRuta;
    double menorDistancia = double.infinity;
    Map<String, dynamic>? paraderoMasCercano;

    for (var ruta in rutasDisponibles) {
      if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['ida']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final distOrigen = distance.as(
            LengthUnit.Kilometer,
            origen,
            LatLng(lat, lng),
          );

          final distDestino = distance.as(
            LengthUnit.Kilometer,
            LatLng(lat, lng),
            destino,
          );

          final distTotal = distOrigen + distDestino;

          if (distTotal < menorDistancia) {
            menorDistancia = distTotal;
            mejorRuta = ruta;
            paraderoMasCercano = paradero;
          }
        }
      }

      if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['vuelta']['paraderos'],
        );

        for (var paradero in paraderos) {
          final lat = paradero['lat'];
          final lng = paradero['lng'];
          if (lat == null || lng == null) continue;

          final distOrigen = distance.as(
            LengthUnit.Kilometer,
            origen,
            LatLng(lat, lng),
          );

          final distDestino = distance.as(
            LengthUnit.Kilometer,
            LatLng(lat, lng),
            destino,
          );

          final distTotal = distOrigen + distDestino;

          if (distTotal < menorDistancia) {
            menorDistancia = distTotal;
            mejorRuta = ruta;
            paraderoMasCercano = paradero;
          }
        }
      }
    }

    if (mejorRuta != null && paraderoMasCercano != null) {
      final tiempoEstimado = (menorDistancia * 5).round();

      return {
        'nombre': mejorRuta['nombre'],
        'razon': 'Ruta con paraderos más cercanos',
        'paradero': paraderoMasCercano['nombre'],
        'tiempo': tiempoEstimado,
        'tarifa': mejorRuta['tarifa'] ?? 1.0,
        'distancia': menorDistancia,
        'data': mejorRuta,
      };
    }

    return null;
  }

  void _enviarMensajeBot(
    String texto, {
    String tipo = 'texto',
    Map<String, dynamic>? metadata,
  }) {
    final mensaje = Mensaje(
      texto: texto,
      esUsuario: false,
      timestamp: DateTime.now(),
      tipo: tipo,
      metadata: metadata,
    );

    historial.add(mensaje);
    onMensajeRecibido(mensaje);
  }

  void _setTyping(bool typing) {
    isTyping = typing;
    onStateChanged?.call();
  }

  void actualizarUbicacion(LatLng? nuevaUbicacion) {
    ubicacionUsuario = nuevaUbicacion;
  }

  void actualizarRutas(List<Map<String, dynamic>> nuevasRutas) {
    rutasDisponibles = nuevasRutas;
  }

  void limpiarHistorial() {
    historial.clear();
    inicializar(rutas: rutasDisponibles, ubicacion: ubicacionUsuario);
  }
}

// ============================================================================
// WIDGET PRINCIPAL DEL CHATBOT (Sin cambios)
// ============================================================================

class ChatbotScreen extends StatefulWidget {
  final List<Map<String, dynamic>>? rutasDisponibles;
  final LatLng? ubicacionUsuario;

  const ChatbotScreen({
    super.key,
    this.rutasDisponibles,
    this.ubicacionUsuario,
  });

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen>
    with SingleTickerProviderStateMixin {
  late ChatbotLogica _logica;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  late AnimationController _animationController;
  bool _mostrarSugerencias = true;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _logica = ChatbotLogica(
      onMensajeRecibido: (mensaje) {
        if (mounted) {
          setState(() {});
          _scrollToBottom();
        }
      },
      onStateChanged: () {
        if (mounted) setState(() {});
      },
    );

    _logica.inicializar(
      rutas: widget.rutasDisponibles,
      ubicacion: widget.ubicacionUsuario,
    );
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _enviarMensaje() {
    final texto = _textController.text.trim();
    if (texto.isEmpty) return;

    _textController.clear();
    setState(() {
      _mostrarSugerencias = false;
    });

    _logica.procesarMensajeUsuario(texto);
  }

  void _usarSugerencia(String texto) {
    _textController.text = texto;
    _enviarMensaje();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: _logica.historial.isEmpty
                ? _buildEmptyState()
                : _buildChatList(),
          ),
          if (_mostrarSugerencias && _logica.historial.length <= 1)
            _buildSugerenciasRapidas(),
          _buildInputArea(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xFF1E293B),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.smart_toy_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Asistente Virtual',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _logica.isTyping ? 'Escribiendo...' : 'En línea',
                  style: TextStyle(
                    color: _logica.isTyping
                        ? const Color(0xFF3B82F6)
                        : const Color(0xFF10B981),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
          color: const Color(0xFF1E293B),
          onSelected: (value) {
            if (value == 'limpiar') {
              _mostrarDialogoLimpiar();
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'limpiar',
              child: Row(
                children: [
                  Icon(Icons.delete_outline_rounded, color: Colors.white70),
                  SizedBox(width: 12),
                  Text('Limpiar chat', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: const Icon(
                Icons.smart_toy_rounded,
                size: 60,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '¡Hola! Soy tu asistente',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Pregúntame sobre rutas, horarios,\nparaderos y más',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _logica.historial.length + (_logica.isTyping ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _logica.historial.length && _logica.isTyping) {
          return _buildTypingIndicator();
        }

        final mensaje = _logica.historial[index];
        return _buildMensajeBubble(mensaje);
      },
    );
  }

  Widget _buildMensajeBubble(Mensaje mensaje) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: mensaje.esUsuario
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mensaje.esUsuario) _buildBotAvatar(),
          if (!mensaje.esUsuario) const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: mensaje.esUsuario
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: mensaje.esUsuario
                        ? const LinearGradient(
                            colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                          )
                        : const LinearGradient(
                            colors: [Color(0xFF1E293B), Color(0xFF334155)],
                          ),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(mensaje.esUsuario ? 20 : 4),
                      bottomRight: Radius.circular(mensaje.esUsuario ? 4 : 20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    mensaje.texto,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatearHora(mensaje.timestamp),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (mensaje.esUsuario) const SizedBox(width: 12),
          if (mensaje.esUsuario) _buildUserAvatar(),
        ],
      ),
    );
  }

  Widget _buildBotAvatar() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 20),
    );
  }

  Widget _buildUserAvatar() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF10B981), Color(0xFF059669)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 20),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          _buildBotAvatar(),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                const SizedBox(width: 4),
                _buildDot(1),
                const SizedBox(width: 4),
                _buildDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      builder: (context, value, child) {
        final delay = index * 0.2;
        final animValue = ((value + delay) % 1.0);
        final opacity = (animValue * 2).clamp(0.3, 1.0);

        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(opacity),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildSugerenciasRapidas() {
    final sugerencias = [
      {'texto': 'Universidad Peruana Union', 'icono': Icons.school_rounded},
      {'texto': 'Ruta 18', 'icono': Icons.directions_bus_rounded},
      {'texto': 'Paraderos cercanos', 'icono': Icons.place_rounded},
      {'texto': 'Horarios', 'icono': Icons.schedule_rounded},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sugerencias rápidas:',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: sugerencias.map((sug) {
              return _buildSugerenciaChip(
                sug['texto'] as String,
                sug['icono'] as IconData,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSugerenciaChip(String texto, IconData icono) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _usarSugerencia(texto),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF334155).withOpacity(0.8),
                const Color(0xFF1E293B).withOpacity(0.8),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 16, color: const Color(0xFF3B82F6)),
              const SizedBox(width: 6),
              Text(
                texto,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    hintText: 'Escribe tu pregunta...',
                    hintStyle: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => _enviarMensaje(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withOpacity(0.4),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: _enviarMensaje,
                  child: const Center(
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogoLimpiar() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(
              Icons.delete_outline_rounded,
              color: Color(0xFFEF4444),
              size: 28,
            ),
            SizedBox(width: 12),
            Text('Limpiar chat', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Text(
          '¿Estás seguro de que quieres eliminar todo el historial de conversación?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _logica.limpiarHistorial();
                _mostrarSugerencias = true;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
  }

  String _formatearHora(DateTime fecha) {
    final ahora = DateTime.now();
    final diferencia = ahora.difference(fecha);

    if (diferencia.inMinutes < 1) {
      return 'Ahora';
    } else if (diferencia.inHours < 1) {
      return 'Hace ${diferencia.inMinutes}m';
    } else if (diferencia.inDays < 1) {
      return '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';
    } else {
      return '${fecha.day}/${fecha.month} ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    _animationController.dispose();
    super.dispose();
  }
}
