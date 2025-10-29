import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '/usuario/logica/ver_ruta.dart';
import '/prefs_helper.dart';
import '/login.dart';
import '/ventana_principal.dart';
import '/app_localizations.dart';
import '/usuario/logica/ver_lineas_unidades.dart';
import '/usuario/logica/chatbot.dart';

class VerRutasScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const VerRutasScreen({super.key, this.onOpenDrawer});

  @override
  State<VerRutasScreen> createState() => _VerRutasScreenState();
}

class _VerRutasScreenState extends State<VerRutasScreen>
    with TickerProviderStateMixin {
  late VerRutaLogica _logica;
  late VerLineasUnidadesLogica _lineasLogica;
  String _nombreUsuario = '';
  bool _menuExpanded = false;
  bool _searchExpanded = false;
  late AnimationController _animationController;
  late AnimationController _badgeAnimationController;
  late Animation<double> _animation;
  late Animation<double> _badgeAnimation;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<Map<String, dynamic>> _resultadosBusqueda = [];

  @override
  void initState() {
    super.initState();

    _logica = VerRutaLogica(
      onStateChanged: () {
        if (mounted) setState(() {});
      },
    );
    _logica.inicializar();

    _lineasLogica = VerLineasUnidadesLogica(
      mapController: _logica.mapController,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
    );
    _lineasLogica.inicializar();

    _cargarDatosUsuario();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _badgeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _badgeAnimation = CurvedAnimation(
      parent: _badgeAnimationController,
      curve: Curves.elasticOut,
    );
    _badgeAnimationController.forward();
  }

  Future<void> _cargarDatosUsuario() async {
    final userData = await PrefsHelper.getUserData();
    setState(() {
      _nombreUsuario = userData?['nombreCompleto'] ?? 'Usuario';
    });
  }

  void _abrirDrawer() {
    widget.onOpenDrawer?.call();
  }

  void _toggleMenu() {
    setState(() {
      _menuExpanded = !_menuExpanded;
      if (_menuExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  void _closeMenu() {
    if (_menuExpanded) {
      setState(() {
        _menuExpanded = false;
        _animationController.reverse();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final unidadesFiltradas = _logica.obtenerUnidadesFiltradas();

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: GestureDetector(
        onTap: () {
          _closeMenu();
          if (_searchExpanded) {
            _searchFocusNode.unfocus();
            setState(() {
              _searchExpanded = false;
            });
          }
        },
        child: _logica.isLoading
            ? _buildLoadingState()
            : Stack(
                children: [
                  _buildMap(unidadesFiltradas),
                  _buildStatusBadges(unidadesFiltradas, loc),
                  _buildBottomSheet(loc),
                  _buildTopBar(context),
                  _buildResultadosBusqueda(), // ← Agregar aquí
                  _buildFloatingMenu(loc, unidadesFiltradas),
                ],
              ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF3B82F6),
                  strokeWidth: 3,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Cargando rutas...',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF0F172A).withOpacity(0.9),
              const Color(0xFF0F172A).withOpacity(0.0),
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _buildDrawerButton(),
                const SizedBox(width: 12),
                Expanded(child: _buildSearchBar(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerButton() {
    return Hero(
      tag: 'menu_button',
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E293B), Color(0xFF334155)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: widget.onOpenDrawer,
            child: const Center(
              child: Icon(Icons.menu_rounded, color: Colors.white, size: 24),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Hero(
      tag: 'search_bar',
      child: Material(
        color: Colors.transparent,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _searchExpanded
                  ? const Color(0xFF3B82F6)
                  : Colors.white.withOpacity(0.1),
              width: _searchExpanded ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _searchExpanded
                    ? const Color(0xFF3B82F6).withOpacity(0.3)
                    : Colors.black.withOpacity(0.2),
                blurRadius: _searchExpanded ? 12 : 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 16),
              Icon(
                Icons.search_rounded,
                color: _searchExpanded
                    ? const Color(0xFF3B82F6)
                    : Colors.white.withOpacity(0.5),
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Buscar ruta, paradero o calle...',
                    hintStyle: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onTap: () {
                    if (!_searchExpanded) {
                      setState(() {
                        _searchExpanded = true;
                      });
                    }
                  },
                  onChanged: _buscarEnTiempoReal,
                ),
              ),
              if (_searchController.text.isNotEmpty)
                IconButton(
                  icon: Icon(
                    Icons.clear_rounded,
                    color: Colors.white.withOpacity(0.5),
                    size: 20,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _resultadosBusqueda = [];
                      _searchExpanded = false;
                    });
                    _searchFocusNode.unfocus();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _buscarEnTiempoReal(String termino) async {
    if (termino.isEmpty) {
      setState(() {
        _resultadosBusqueda = [];
      });
      return;
    }

    final terminoLower = termino.toLowerCase().trim();
    final resultados = <Map<String, dynamic>>[];

    // 1. Buscar en rutas
    for (var ruta in _logica.rutasActivas) {
      final nombre = (ruta['nombre'] ?? '').toLowerCase();
      final descripcion = (ruta['descripcion'] ?? '').toLowerCase();

      if (nombre.contains(terminoLower) || descripcion.contains(terminoLower)) {
        resultados.add({
          'tipo': 'ruta',
          'data': ruta,
          'titulo': ruta['nombre'],
          'subtitulo': ruta['descripcion'] ?? 'Ruta de transporte',
          'icono': Icons.route_rounded,
          'color': const Color(0xFF3B82F6),
        });
      }
    }

    // 2. Buscar en paraderos
    for (var ruta in _logica.rutasActivas) {
      // Buscar en paraderos de IDA
      if (ruta['ida'] != null && ruta['ida']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['ida']['paraderos'],
        );

        for (var i = 0; i < paraderos.length; i++) {
          final paradero = paraderos[i];
          final nombreParadero = (paradero['nombre'] ?? '').toLowerCase();

          if (nombreParadero.contains(terminoLower)) {
            resultados.add({
              'tipo': 'paradero',
              'data': paradero,
              'ruta': ruta,
              'direccion': 'ida',
              'indice': i,
              'titulo': paradero['nombre'],
              'subtitulo': 'Ruta ${ruta['nombre']} - Ida (I${i + 1})',
              'icono': Icons.location_on_rounded,
              'color': const Color(0xFF10B981),
            });
          }
        }
      }

      // Buscar en paraderos de VUELTA
      if (ruta['vuelta'] != null && ruta['vuelta']['paraderos'] != null) {
        final paraderos = List<Map<String, dynamic>>.from(
          ruta['vuelta']['paraderos'],
        );

        for (var i = 0; i < paraderos.length; i++) {
          final paradero = paraderos[i];
          final nombreParadero = (paradero['nombre'] ?? '').toLowerCase();

          if (nombreParadero.contains(terminoLower)) {
            resultados.add({
              'tipo': 'paradero',
              'data': paradero,
              'ruta': ruta,
              'direccion': 'vuelta',
              'indice': i,
              'titulo': paradero['nombre'],
              'subtitulo': 'Ruta ${ruta['nombre']} - Vuelta (V${i + 1})',
              'icono': Icons.location_on_rounded,
              'color': const Color(0xFF3B82F6),
            });
          }
        }
      }
    }

    // 3. Buscar lugares en Nominatim (OpenStreetMap)
    if (termino.length >= 3) {
      try {
        final lugaresEncontrados = await _buscarLugaresNominatim(termino);
        resultados.addAll(lugaresEncontrados);
      } catch (e) {
        print('Error al buscar lugares: $e');
      }
    }

    setState(() {
      _resultadosBusqueda = resultados.take(10).toList();
    });
  }

  Future<List<Map<String, dynamic>>> _buscarLugaresNominatim(
    String query,
  ) async {
    try {
      // Coordenadas de Juliaca para búsqueda centrada
      const lat = -15.4897;
      const lng = -70.1339;
      const radio = 30; // 30km de radio

      // Agregar "Juliaca" a la búsqueda para mejorar resultados
      final queryMejorado = '$query, Juliaca, Puno, Peru';

      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?'
        'q=${Uri.encodeComponent(queryMejorado)}&'
        'format=json&'
        'limit=8&'
        'viewbox=${lng - 0.3},${lat - 0.3},${lng + 0.3},${lat + 0.3}&'
        'addressdetails=1&'
        'accept-language=es&'
        'countrycodes=pe',
      );

      print('🔍 Buscando en Nominatim: $queryMejorado');

      final response = await http
          .get(url, headers: {'User-Agent': 'BusYa/1.0 (contact@busya.app)'})
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        print('📍 Resultados encontrados: ${data.length}');

        final resultados = <Map<String, dynamic>>[];

        for (var lugar in data) {
          final lat = double.tryParse(lugar['lat'].toString());
          final lon = double.tryParse(lugar['lon'].toString());

          if (lat == null || lon == null) continue;

          // Verificar que esté dentro de Juliaca (30km de radio)
          const distance = Distance();
          final distancia = distance.as(
            LengthUnit.Kilometer,
            VerRutaLogica.juliacaCenter,
            LatLng(lat, lon),
          );

          print(
            '  - ${lugar['display_name']} (${distancia.toStringAsFixed(1)}km)',
          );

          if (distancia > radio) {
            print('    ❌ Muy lejos, descartado');
            continue;
          }

          final tipo = lugar['type'] ?? '';
          final clase = lugar['class'] ?? '';
          final displayName = lugar['display_name'] ?? '';
          final address = lugar['address'] ?? {};

          // Extraer nombre más limpio
          String titulo = _extraerNombreLimpio(lugar, query);
          String subtitulo = _construirSubtitulo(
            tipo,
            address,
            displayName,
            distancia,
          );
          IconData icono = _obtenerIconoPorTipo(tipo, clase);
          Color color = _obtenerColorPorTipo(tipo, clase);

          resultados.add({
            'tipo': 'lugar',
            'data': {
              'lat': lat,
              'lng': lon,
              'nombre': titulo,
              'direccion': displayName,
            },
            'titulo': titulo,
            'subtitulo': subtitulo,
            'icono': icono,
            'color': color,
            'distancia': distancia,
          });
        }

        // Ordenar por distancia
        resultados.sort(
          (a, b) =>
              (a['distancia'] as double).compareTo(b['distancia'] as double),
        );

        return resultados;
      } else {
        print('❌ Error en Nominatim: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error en búsqueda Nominatim: $e');
    }

    return [];
  }

  String _extraerNombreLimpio(
    Map<String, dynamic> lugar,
    String queryOriginal,
  ) {
    // Intentar obtener el nombre más relevante
    final nombre = lugar['name'];
    final address = lugar['address'] ?? {};
    final tipo = lugar['type'] ?? '';
    final clase = lugar['class'] ?? '';

    // Si tiene nombre propio, usarlo
    if (nombre != null && nombre.toString().isNotEmpty) {
      return nombre.toString();
    }

    // Para calles y avenidas
    if (clase == 'highway' || tipo == 'road' || tipo == 'residential') {
      if (address['road'] != null) return address['road'];
      if (address['street'] != null) return address['street'];
    }

    // Para lugares específicos
    if (address['amenity'] != null) return address['amenity'];
    if (address['building'] != null) return address['building'];

    // Construir nombre desde dirección
    if (address['road'] != null) return address['road'];
    if (address['suburb'] != null) return address['suburb'];
    if (address['neighbourhood'] != null) return address['neighbourhood'];

    // Último recurso: primera parte del display_name
    final displayName = lugar['display_name'] ?? '';
    final parts = displayName.split(',');
    if (parts.isNotEmpty) {
      return parts.first.trim();
    }

    return queryOriginal;
  }

  String _construirSubtitulo(
    String tipo,
    Map<String, dynamic> address,
    String displayName,
    double distancia,
  ) {
    final partes = <String>[];

    // Agregar tipo de lugar
    final tipoTraducido = _traducirTipo(tipo);
    if (tipoTraducido.isNotEmpty) {
      partes.add(tipoTraducido);
    }

    // Agregar ubicación
    if (address['suburb'] != null) {
      partes.add(address['suburb']);
    } else if (address['neighbourhood'] != null) {
      partes.add(address['neighbourhood']);
    } else if (address['road'] != null) {
      partes.add(address['road']);
    }

    // Agregar distancia
    if (distancia < 1) {
      partes.add('${(distancia * 1000).toInt()}m');
    } else {
      partes.add('${distancia.toStringAsFixed(1)}km');
    }

    if (partes.isEmpty) {
      final parts = displayName.split(',');
      if (parts.length > 1) {
        return parts.skip(1).take(2).join(', ');
      }
    }

    return partes.take(3).join(' • ');
  }

  String _traducirTipo(String tipo) {
    final traducciones = {
      'university': 'Universidad',
      'college': 'Instituto',
      'school': 'Colegio',
      'hospital': 'Hospital',
      'clinic': 'Clínica',
      'pharmacy': 'Farmacia',
      'park': 'Parque',
      'garden': 'Jardín',
      'square': 'Plaza',
      'church': 'Iglesia',
      'cathedral': 'Catedral',
      'temple': 'Templo',
      'restaurant': 'Restaurante',
      'cafe': 'Cafetería',
      'bank': 'Banco',
      'atm': 'Cajero',
      'bus_station': 'Terminal',
      'bus_stop': 'Paradero',
      'marketplace': 'Mercado',
      'supermarket': 'Supermercado',
      'shop': 'Tienda',
      'mall': 'Centro Comercial',
      'police': 'Comisaría',
      'fire_station': 'Bomberos',
      'library': 'Biblioteca',
      'museum': 'Museo',
      'stadium': 'Estadio',
      'cinema': 'Cine',
      'theatre': 'Teatro',
      'residential': 'Zona residencial',
      'road': 'Calle',
      'primary': 'Avenida principal',
      'secondary': 'Avenida',
      'tertiary': 'Calle',
      'street': 'Calle',
    };

    return traducciones[tipo.toLowerCase()] ?? '';
  }

  IconData _obtenerIconoPorTipo(String tipo, dynamic clase) {
    final claseStr = clase?.toString().toLowerCase() ?? '';
    final tipoStr = tipo.toLowerCase();

    // Educación
    if (claseStr == 'amenity' &&
        (tipoStr.contains('university') || tipoStr.contains('college'))) {
      return Icons.school_rounded;
    }
    if (tipoStr.contains('school')) return Icons.school_rounded;

    // Transporte
    if (tipoStr.contains('bus_stop') ||
        tipoStr.contains('bus_station') ||
        tipoStr.contains('station')) {
      return Icons.directions_bus_rounded;
    }

    // Comercio
    if (tipoStr.contains('shop') ||
        tipoStr.contains('mall') ||
        tipoStr.contains('supermarket')) {
      return Icons.shopping_bag_rounded;
    }
    if (tipoStr.contains('market')) return Icons.store_rounded;
    if (tipoStr.contains('restaurant') ||
        tipoStr.contains('cafe') ||
        tipoStr.contains('food')) {
      return Icons.restaurant_rounded;
    }

    // Servicios
    if (tipoStr.contains('bank') || tipoStr.contains('atm')) {
      return Icons.account_balance_rounded;
    }
    if (tipoStr.contains('pharmacy')) return Icons.local_pharmacy_rounded;
    if (tipoStr.contains('hospital') || tipoStr.contains('clinic')) {
      return Icons.local_hospital_rounded;
    }
    if (tipoStr.contains('police')) return Icons.local_police_rounded;
    if (tipoStr.contains('fire')) return Icons.local_fire_department_rounded;

    // Lugares
    if (tipoStr.contains('park') || tipoStr.contains('garden')) {
      return Icons.park_rounded;
    }
    if (tipoStr.contains('church') ||
        tipoStr.contains('cathedral') ||
        tipoStr.contains('temple')) {
      return Icons.church_rounded;
    }
    if (claseStr == 'place' && tipoStr == 'square') {
      return Icons.place_rounded;
    }
    if (tipoStr.contains('library')) return Icons.local_library_rounded;
    if (tipoStr.contains('museum')) return Icons.museum_rounded;
    if (tipoStr.contains('stadium')) return Icons.stadium_rounded;
    if (tipoStr.contains('cinema') || tipoStr.contains('theatre')) {
      return Icons.local_movies_rounded;
    }

    // Calles y direcciones
    if (claseStr == 'highway') {
      if (tipoStr == 'primary' || tipoStr == 'trunk') {
        return Icons.add_road_rounded;
      }
      return Icons.signpost_rounded;
    }
    if (tipoStr.contains('road') ||
        tipoStr.contains('street') ||
        tipoStr.contains('residential')) {
      return Icons.signpost_rounded;
    }

    // Edificios
    if (claseStr == 'building' || tipoStr.contains('building')) {
      return Icons.apartment_rounded;
    }

    // Por defecto
    return Icons.place_rounded;
  }

  Color _obtenerColorPorTipo(String tipo, dynamic clase) {
    final claseStr = clase?.toString().toLowerCase() ?? '';
    final tipoStr = tipo.toLowerCase();

    // Educación - Morado
    if (claseStr == 'amenity' &&
        (tipoStr.contains('university') ||
            tipoStr.contains('college') ||
            tipoStr.contains('school'))) {
      return const Color(0xFF8B5CF6);
    }

    // Transporte - Azul
    if (tipoStr.contains('bus_stop') || tipoStr.contains('station')) {
      return const Color(0xFF3B82F6);
    }

    // Salud - Rojo
    if (tipoStr.contains('hospital') ||
        tipoStr.contains('clinic') ||
        tipoStr.contains('pharmacy')) {
      return const Color(0xFFEF4444);
    }

    // Comercio - Naranja
    if (tipoStr.contains('shop') ||
        tipoStr.contains('mall') ||
        tipoStr.contains('market') ||
        tipoStr.contains('supermarket')) {
      return const Color(0xFFF97316);
    }

    // Comida - Amarillo
    if (tipoStr.contains('restaurant') ||
        tipoStr.contains('cafe') ||
        tipoStr.contains('food')) {
      return const Color(0xFFF59E0B);
    }

    // Parques - Verde
    if (tipoStr.contains('park') || tipoStr.contains('garden')) {
      return const Color(0xFF10B981);
    }

    // Servicios - Cyan
    if (tipoStr.contains('bank') ||
        tipoStr.contains('atm') ||
        tipoStr.contains('police') ||
        tipoStr.contains('fire')) {
      return const Color(0xFF06B6D4);
    }

    // Lugares importantes - Cyan
    if (claseStr == 'place' || tipoStr == 'square') {
      return const Color(0xFF06B6D4);
    }

    // Religioso - Índigo
    if (tipoStr.contains('church') ||
        tipoStr.contains('temple') ||
        tipoStr.contains('cathedral')) {
      return const Color(0xFF6366F1);
    }

    // Cultura - Rosa
    if (tipoStr.contains('library') ||
        tipoStr.contains('museum') ||
        tipoStr.contains('cinema') ||
        tipoStr.contains('theatre')) {
      return const Color(0xFFEC4899);
    }

    // Calles - Gris claro
    if (claseStr == 'highway' ||
        tipoStr.contains('road') ||
        tipoStr.contains('street')) {
      return const Color(0xFF94A3B8);
    }

    // Por defecto - Gris
    return const Color(0xFF64748B);
  }

  void _seleccionarResultado(Map<String, dynamic> resultado) {
    final tipo = resultado['tipo'];

    // Cerrar búsqueda
    _searchFocusNode.unfocus();
    setState(() {
      _searchExpanded = false;
      _searchController.clear();
      _resultadosBusqueda = [];
    });

    if (tipo == 'ruta') {
      // Seleccionar la ruta encontrada
      final ruta = resultado['data'];
      _logica.seleccionarRuta(ruta, tipo: 'ida');

      ScaffoldMessenger.of(context).showSnackBar(
        _buildCustomSnackBar(
          message: 'Ruta "${ruta['nombre']}" seleccionada',
          icon: Icons.check_circle_rounded,
          color: const Color(0xFF10B981),
        ),
      );
    } else if (tipo == 'paradero') {
      // Primero seleccionar la ruta
      final ruta = resultado['ruta'];
      final direccion = resultado['direccion'];
      _logica.seleccionarRuta(ruta, tipo: direccion);

      // Luego centrar en el paradero
      final paradero = resultado['data'];
      final lat = paradero['lat'];
      final lng = paradero['lng'];

      if (lat != null && lng != null) {
        _logica.mapController.move(LatLng(lat, lng), 17.5);

        ScaffoldMessenger.of(context).showSnackBar(
          _buildCustomSnackBar(
            message: 'Mostrando "${paradero['nombre']}"',
            icon: Icons.location_on_rounded,
            color: const Color(0xFF10B981),
          ),
        );
      }
    } else if (tipo == 'lugar') {
      // Centrar en el lugar encontrado
      final lugar = resultado['data'];
      final lat = lugar['lat'];
      final lng = lugar['lng'];
      final nombre = lugar['nombre'];

      if (lat != null && lng != null) {
        _logica.mapController.move(LatLng(lat, lng), 16.5);

        ScaffoldMessenger.of(context).showSnackBar(
          _buildCustomSnackBar(
            message: 'Mostrando "$nombre"',
            icon: Icons.place_rounded,
            color: const Color(0xFF06B6D4),
          ),
        );
      }
    }
  }

  Widget _buildResultadosBusqueda() {
    if (!_searchExpanded || _resultadosBusqueda.isEmpty) {
      return const SizedBox.shrink();
    }

    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      left: 16,
      right: 16,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.5,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF3B82F6).withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: Colors.white.withOpacity(0.7),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_resultadosBusqueda.length} resultado${_resultadosBusqueda.length != 1 ? 's' : ''}',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // Lista de resultados
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.all(8),
                itemCount: _resultadosBusqueda.length,
                itemBuilder: (context, index) {
                  final resultado = _resultadosBusqueda[index];
                  return _buildResultadoItem(resultado);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultadoItem(Map<String, dynamic> resultado) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF334155), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _seleccionarResultado(resultado),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        resultado['color'],
                        resultado['color'].withOpacity(0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    resultado['icono'],
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        resultado['titulo'],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        resultado['subtitulo'],
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withOpacity(0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Colors.white.withOpacity(0.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadges(
    List<Map<String, dynamic>> unidadesFiltradas,
    AppLocalizations loc,
  ) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      left: 16,
      right: 16,
      child: ScaleTransition(
        scale: _badgeAnimation,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_logica.notificacionesActivas)
              _buildBadge(
                icon: Icons.notifications_active_rounded,
                label: loc.t('notifications_active'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                ),
              ),
            if (_logica.compartirUbicacion)
              _buildBadge(
                icon: Icons.person_pin_circle_rounded,
                label: loc.t('sharing_location'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                ),
              ),
            if (_logica.mostrarUnidades && unidadesFiltradas.isNotEmpty)
              _buildBadge(
                icon: Icons.directions_bus_rounded,
                label:
                    '${unidadesFiltradas.length} ${unidadesFiltradas.length != 1 ? loc.t('active_units') : loc.t('active_unit')}',
                gradient: const LinearGradient(
                  colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge({
    required IconData icon,
    required String label,
    required Gradient gradient,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  void _abrirChatbot() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatbotScreen(
          rutasDisponibles: _logica.rutasActivas,
          ubicacionUsuario: _logica.ubicacionActual,
        ),
      ),
    );
  }

  Widget _buildFloatingMenu(
    AppLocalizations loc,
    List<Map<String, dynamic>> unidadesFiltradas,
  ) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      right: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_menuExpanded) ...[
            _buildMenuOptionAnimated(
              icon: _logica.compartirUbicacion
                  ? Icons.person_pin_circle_rounded
                  : Icons.person_pin_circle_outlined,
              label: _logica.compartirUbicacion
                  ? loc.t('stop_sharing')
                  : loc.t('share_location'),
              gradient: _logica.compartirUbicacion
                  ? const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                    ),
              onTap: () {
                _closeMenu();
                _handleCompartirUbicacion();
              },
              delay: 0,
            ),
            // 🤖 NUEVO BOTÓN DEL CHATBOT - AGREGAR AQUÍ
            _buildMenuOptionAnimated(
              icon: Icons.chat_bubble_rounded,
              label: 'Asistente Virtual',
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
              ),
              onTap: () {
                _closeMenu();
                _abrirChatbot();
              },
              delay: 50,
            ),
            if (_logica.rutaSeleccionada != null)
              _buildMenuOptionAnimated(
                icon: _logica.notificacionesActivas
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                label: _logica.notificacionesActivas
                    ? loc.t('deactivate_notifications')
                    : loc.t('activate_notifications'),
                gradient: _logica.notificacionesActivas
                    ? const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                      )
                    : const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                      ),
                onTap: () {
                  _closeMenu();
                  _handleToggleNotificaciones();
                },
                delay: 50,
              ),
            _buildMenuOptionAnimated(
              icon: _logica.mostrarUnidades
                  ? Icons.directions_bus_rounded
                  : Icons.directions_bus_outlined,
              label: _logica.rutaSeleccionada == null
                  ? loc.t('select_route_first')
                  : (_logica.mostrarUnidades
                        ? loc.t('hide_units')
                        : loc.t('show_units')),
              gradient: _logica.rutaSeleccionada == null
                  ? LinearGradient(
                      colors: [
                        Colors.white.withOpacity(0.1),
                        Colors.white.withOpacity(0.05),
                      ],
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
                    ),
              onTap: () {
                _closeMenu();
                if (_logica.rutaSeleccionada == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    _buildCustomSnackBar(
                      message: loc.t('select_route_first'),
                      icon: Icons.info_outline,
                      color: const Color(0xFFF59E0B),
                    ),
                  );
                } else {
                  _logica.toggleMostrarUnidades();
                }
              },
              delay: 100,
            ),
            if (_logica.ubicacionActual != null)
              _buildMenuOptionAnimated(
                icon: _logica.siguiendoUbicacion
                    ? Icons.my_location_rounded
                    : Icons.location_searching_rounded,
                label: _logica.siguiendoUbicacion
                    ? 'Siguiendo ubicación'
                    : 'Centrar ubicación',
                gradient: const LinearGradient(
                  colors: [Color(0xFF06B6D4), Color(0xFF0891B2)],
                ),
                onTap: () {
                  _closeMenu();
                  _logica.toggleSeguimiento();
                },
                delay: 150,
              ),
            _buildMenuOptionAnimated(
              icon: Icons.list_alt_rounded,
              label: 'Ver Líneas',
              gradient: const LinearGradient(
                colors: [Color(0xFFEC4899), Color(0xFFDB2777)],
              ),
              onTap: () {
                _closeMenu();
                _mostrarLineasUnidades();
              },
              delay: 200,
            ),
          ],
          const SizedBox(height: 8),
          _buildMainFloatingButton(),
        ],
      ),
    );
  }

  Widget _buildMenuOptionAnimated({
    required IconData icon,
    required String label,
    required Gradient gradient,
    required VoidCallback onTap,
    required int delay,
  }) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 300 + delay),
      curve: Curves.easeOutBack,
      tween: Tween(begin: 0.0, end: _menuExpanded ? 1.0 : 0.0),
      builder: (context, value, child) {
        // Asegurar que el valor esté siempre en el rango válido
        final clampedValue = value.clamp(0.0, 1.0);

        return Transform.scale(
          scale: clampedValue,
          alignment: Alignment.centerRight,
          child: Opacity(
            opacity: clampedValue,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      gradient: gradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(icon, color: Colors.white, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainFloatingButton() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3B82F6).withOpacity(0.5),
            blurRadius: 12,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _toggleMenu,
          child: Center(
            child: AnimatedRotation(
              turns: _menuExpanded ? 0.125 : 0,
              duration: const Duration(milliseconds: 300),
              child: Icon(
                _menuExpanded ? Icons.close_rounded : Icons.apps_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMap(List<Map<String, dynamic>> unidadesFiltradas) {
    final mostrarUnidadesEnMapa =
        _logica.rutaSeleccionada != null && _logica.mostrarUnidades;

    return FlutterMap(
      mapController: _logica.mapController,
      options: MapOptions(
        initialCenter: _logica.ubicacionActual ?? VerRutaLogica.juliacaCenter,
        initialZoom: 13.5,
        minZoom: 10,
        maxZoom: 18,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://mt1.google.com/vt/lyrs=r&x={x}&y={y}&z={z}',
          userAgentPackageName: 'com.busya.app',
          tileProvider: NetworkTileProvider(),
        ),
        if (_logica.rutaSeleccionada != null) _buildPolylineLayer(),
        _buildMarkerLayer(mostrarUnidadesEnMapa ? unidadesFiltradas : []),
      ],
    );
  }

  Widget _buildPolylineLayer() {
    final rutaActual = _logica.obtenerRutaActual();
    if (rutaActual == null) return const SizedBox.shrink();

    final puntos = List<Map<String, dynamic>>.from(rutaActual['puntos'] ?? []);
    if (puntos.isEmpty) return const SizedBox.shrink();

    final color = _logica.tipoRutaSeleccionada == 'ida'
        ? const Color(0xFF10B981)
        : const Color(0xFF3B82F6);

    return PolylineLayer(
      polylines: [
        Polyline(
          points: puntos.map((p) => LatLng(p['lat'], p['lng'])).toList(),
          strokeWidth: 8.0,
          color: Colors.black.withOpacity(0.3),
        ),
        Polyline(
          points: puntos.map((p) => LatLng(p['lat'], p['lng'])).toList(),
          strokeWidth: 5.0,
          color: color,
        ),
      ],
    );
  }

  Widget _buildMarkerLayer(List<Map<String, dynamic>> unidadesFiltradas) {
    return MarkerLayer(
      markers: [
        if (_logica.ubicacionActual != null) _buildUbicacionActualMarker(),
        ...unidadesFiltradas.map(_buildUnidadMarker).whereType<Marker>(),
        if (_logica.rutaSeleccionada != null) ..._buildParaderosRuta(),
      ],
    );
  }

  List<Marker> _buildParaderosRuta() {
    final rutaActual = _logica.obtenerRutaActual();
    if (rutaActual == null) return [];

    final paraderos = List<Map<String, dynamic>>.from(
      rutaActual['paraderos'] ?? [],
    );
    final color = _logica.tipoRutaSeleccionada == 'ida'
        ? const Color(0xFF10B981)
        : const Color(0xFF3B82F6);
    final prefijo = _logica.tipoRutaSeleccionada == 'ida' ? 'I' : 'V';

    return paraderos.asMap().entries.map((entry) {
      final index = entry.key;
      final paradero = entry.value;

      return Marker(
        point: LatLng(paradero['lat'], paradero['lng']),
        width: 100,
        height: 85,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '$prefijo${index + 1}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      paradero['nombre'],
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.location_on_rounded,
              color: color,
              size: 36,
              shadows: [
                Shadow(color: Colors.black.withOpacity(0.5), blurRadius: 4),
              ],
            ),
          ],
        ),
      );
    }).toList();
  }

  Marker _buildUbicacionActualMarker() {
    return Marker(
      point: _logica.ubicacionActual!,
      width: 50,
      height: 50,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            duration: const Duration(seconds: 2),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Container(
                width: 50 * value,
                height: 50 * value,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF3B82F6,
                  ).withOpacity(0.15 * (1 - value)),
                  shape: BoxShape.circle,
                ),
              );
            },
          ),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withOpacity(0.3),
              shape: BoxShape.circle,
            ),
          ),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3B82F6).withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Marker? _buildUnidadMarker(Map<String, dynamic> unidad) {
    final lat = unidad['lat'];
    final lng = unidad['lng'];
    if (lat == null || lng == null) return null;

    final lineaColor = _getColorLinea(unidad['linea']);

    return Marker(
      point: LatLng(lat, lng),
      width: 44,
      height: 44,
      alignment: Alignment.center,
      child: GestureDetector(
        onTap: () => _mostrarInfoUnidad(unidad),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: lineaColor.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [lineaColor, lineaColor.withOpacity(0.8)],
                ),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: lineaColor.withOpacity(0.6),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.directions_bus_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSheet(AppLocalizations loc) {
    return DraggableScrollableSheet(
      initialChildSize: 0.32,
      minChildSize: 0.28,
      maxChildSize: 0.75,
      snap: true,
      snapSizes: const [0.32, 0.75],
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(28),
              topRight: Radius.circular(28),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF3B82F6).withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.route_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.t('available_routes'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${_logica.rutasActivas.length} rutas activas',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _logica.rutasActivas.isEmpty
                    ? _buildEmptyState(loc)
                    : Column(
                        children: [
                          if (_logica.rutaSeleccionada == null)
                            _buildInfoBanner(loc),
                          Expanded(
                            child: ListView.builder(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: _logica.rutasActivas.length,
                              itemBuilder: (context, index) {
                                final ruta = _logica.rutasActivas[index];
                                final isSelected =
                                    _logica.rutaSeleccionada?['id'] ==
                                    ruta['id'];
                                return _buildRutaCard(ruta, isSelected, loc);
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(AppLocalizations loc) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.route_outlined,
              size: 50,
              color: Colors.white.withOpacity(0.3),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            loc.t('no_routes'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Las rutas aparecerán aquí',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withOpacity(0.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner(AppLocalizations loc) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF3B82F6).withOpacity(0.15),
            const Color(0xFF2563EB).withOpacity(0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF3B82F6).withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              color: Color(0xFF3B82F6),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              loc.t('select_route_info'),
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRutaCard(
    Map<String, dynamic> ruta,
    bool isSelected,
    AppLocalizations loc,
  ) {
    final tieneIda = ruta['ida'] != null;
    final tieneVuelta = ruta['vuelta'] != null;

    int puntosIda = 0, paraderosIda = 0;
    int puntosVuelta = 0, paraderosVuelta = 0;

    if (tieneIda) {
      puntosIda = (ruta['ida']['puntos'] as List?)?.length ?? 0;
      paraderosIda = (ruta['ida']['paraderos'] as List?)?.length ?? 0;
    }

    if (tieneVuelta) {
      puntosVuelta = (ruta['vuelta']['puntos'] as List?)?.length ?? 0;
      paraderosVuelta = (ruta['vuelta']['paraderos'] as List?)?.length ?? 0;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isSelected
              ? [
                  const Color(0xFF2563EB).withOpacity(0.15),
                  const Color(0xFF1E40AF).withOpacity(0.1),
                ]
              : [const Color(0xFF334155), const Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: isSelected
            ? Border.all(color: const Color(0xFF3B82F6), width: 2.5)
            : Border.all(color: Colors.white.withOpacity(0.08), width: 1),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? const Color(0xFF3B82F6).withOpacity(0.3)
                : Colors.black.withOpacity(0.2),
            blurRadius: isSelected ? 12 : 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isSelected
                  ? null
                  : () => _logica.seleccionarRuta(ruta, tipo: 'ida'),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isSelected
                                  ? [
                                      const Color(0xFF3B82F6),
                                      const Color(0xFF2563EB),
                                    ]
                                  : [
                                      const Color(0xFF475569),
                                      const Color(0xFF334155),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: isSelected
                                    ? const Color(0xFF3B82F6).withOpacity(0.4)
                                    : Colors.black.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.route_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ruta['nombre'] ?? 'Sin nombre',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (ruta['descripcion'] != null &&
                                  ruta['descripcion'].toString().isNotEmpty)
                                Text(
                                  ruta['descripcion'],
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.6),
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        if (ruta['tarifa'] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF10B981), Color(0xFF059669)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withOpacity(0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              'S/ ${ruta['tarifa'].toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _buildStatChip(
                          icon: Icons.timeline_rounded,
                          label:
                              '${puntosIda + puntosVuelta} ${loc.t('points')}',
                        ),
                        const SizedBox(width: 10),
                        _buildStatChip(
                          icon: Icons.place_rounded,
                          label:
                              '${paraderosIda + paraderosVuelta} ${loc.t('stops')}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isSelected && tieneIda && tieneVuelta)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildDirectionButton(
                      label: 'IDA',
                      icon: Icons.arrow_forward_rounded,
                      isSelected: _logica.tipoRutaSeleccionada == 'ida',
                      color: const Color(0xFF10B981),
                      onTap: () => _logica.cambiarTipoRuta('ida'),
                      isLeft: true,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 50,
                    color: Colors.white.withOpacity(0.1),
                  ),
                  Expanded(
                    child: _buildDirectionButton(
                      label: 'VUELTA',
                      icon: Icons.arrow_back_rounded,
                      isSelected: _logica.tipoRutaSeleccionada == 'vuelta',
                      color: const Color(0xFF3B82F6),
                      onTap: () => _logica.cambiarTipoRuta('vuelta'),
                      isLeft: false,
                    ),
                  ),
                ],
              ),
            )
          else if (isSelected && (tieneIda || tieneVuelta))
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: tieneIda
                            ? [
                                const Color(0xFF10B981).withOpacity(0.2),
                                const Color(0xFF059669).withOpacity(0.1),
                              ]
                            : [
                                const Color(0xFF3B82F6).withOpacity(0.2),
                                const Color(0xFF2563EB).withOpacity(0.1),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: tieneIda
                            ? const Color(0xFF10B981)
                            : const Color(0xFF3B82F6),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tieneIda
                              ? Icons.arrow_forward_rounded
                              : Icons.arrow_back_rounded,
                          size: 18,
                          color: tieneIda
                              ? const Color(0xFF10B981)
                              : const Color(0xFF3B82F6),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tieneIda ? 'SOLO IDA' : 'SOLO VUELTA',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: tieneIda
                                ? const Color(0xFF10B981)
                                : const Color(0xFF3B82F6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white.withOpacity(0.7)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withOpacity(0.7),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectionButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
    required bool isLeft,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.only(
          bottomLeft: isLeft ? const Radius.circular(18) : Radius.zero,
          bottomRight: !isLeft ? const Radius.circular(18) : Radius.zero,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
                  )
                : null,
            borderRadius: BorderRadius.only(
              bottomLeft: isLeft ? const Radius.circular(18) : Radius.zero,
              bottomRight: !isLeft ? const Radius.circular(18) : Radius.zero,
            ),
            border: isSelected
                ? Border.all(color: color.withOpacity(0.5), width: 0)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? color : Colors.white.withOpacity(0.5),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isSelected ? color : Colors.white.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarLineasUnidades() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => VerLineasUnidadesWidget(logica: _lineasLogica),
    );
  }

  Future<void> _handleCompartirUbicacion() async {
    if (_logica.compartirUbicacion) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => _buildModernDialog(
          title: 'Dejar de compartir ubicación',
          content:
              '¿Deseas dejar de compartir tu ubicación?\n\nLos buses ya no podrán verte en el mapa.',
          confirmText: 'Detener',
          confirmColor: const Color(0xFFEF4444),
          icon: Icons.location_off_rounded,
        ),
      );

      if (confirmar != true) return;
    } else {
      final permisoOK = await _logica.verificarPermisos();
      if (!permisoOK) {
        _mostrarDialogoActivarUbicacion();
        return;
      }
    }

    final resultado = await _logica.toggleCompartirUbicacion();

    if (!mounted) return;

    if (resultado['success']) {
      ScaffoldMessenger.of(context).showSnackBar(
        _buildCustomSnackBar(
          message: resultado['message'],
          icon: resultado['isRunning']
              ? Icons.check_circle_rounded
              : Icons.info_rounded,
          color: resultado['isRunning']
              ? const Color(0xFF10B981)
              : const Color(0xFF64748B),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        _buildCustomSnackBar(
          message: 'Error: ${resultado['error']}',
          icon: Icons.error_rounded,
          color: const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _handleToggleNotificaciones() async {
    final resultado = await _logica.toggleNotificaciones();

    if (!mounted) return;

    if (resultado['type'] == 'warning') {
      ScaffoldMessenger.of(context).showSnackBar(
        _buildCustomSnackBar(
          message: resultado['message'],
          icon: Icons.warning_rounded,
          color: const Color(0xFFF59E0B),
        ),
      );
      return;
    }

    if (resultado['success']) {
      final isActive = resultado['active'] ?? false;
      ScaffoldMessenger.of(context).showSnackBar(
        _buildCustomSnackBar(
          message: resultado['message'],
          icon: isActive
              ? Icons.notifications_active_rounded
              : Icons.notifications_off_rounded,
          color: isActive ? const Color(0xFF10B981) : const Color(0xFF64748B),
        ),
      );
    }
  }

  SnackBar _buildCustomSnackBar({
    required String message,
    required IconData icon,
    required Color color,
  }) {
    return SnackBar(
      content: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 3),
    );
  }

  Widget _buildModernDialog({
    required String title,
    required String content,
    required String confirmText,
    required Color confirmColor,
    required IconData icon,
  }) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: confirmColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: confirmColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
          ),
        ],
      ),
      content: Text(
        content,
        style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: Text(
            'Cancelar',
            style: TextStyle(color: Colors.white.withOpacity(0.7)),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            confirmText,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _mostrarDialogoActivarUbicacion() {
    showDialog<bool>(
      context: context,
      builder: (context) => _buildModernDialog(
        title: 'Ubicación Desactivada',
        content:
            'Para compartir tu ubicación, necesitas activar el servicio de ubicación en tu dispositivo.',
        confirmText: 'Abrir Configuración',
        confirmColor: const Color(0xFF3B82F6),
        icon: Icons.location_off_rounded,
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        Geolocator.openLocationSettings();
      }
    });
  }

  void _mostrarInfoUnidad(Map<String, dynamic> unidad) {
    final lineaColor = _getColorLinea(unidad['linea']);
    final fechaActualizacion = _logica.obtenerFechaActualizacionFormateada(
      unidad,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
          ),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [lineaColor, lineaColor.withOpacity(0.8)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: lineaColor.withOpacity(0.5),
                              blurRadius: 16,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.directions_bus_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Unidad ${unidad['trabajadorId'] ?? "Desconocida"}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (unidad['linea'] != null)
                              Container(
                                margin: const EdgeInsets.only(top: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      lineaColor,
                                      lineaColor.withOpacity(0.8),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Línea ${unidad['linea']}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _buildInfoItem(
                    Icons.update_rounded,
                    'Última actualización',
                    fechaActualizacion,
                  ),
                  const SizedBox(height: 14),
                  _buildInfoItem(
                    Icons.location_on_rounded,
                    'Coordenadas',
                    'Lat: ${unidad['lat']?.toStringAsFixed(6) ?? "N/A"}, '
                        'Lng: ${unidad['lng']?.toStringAsFixed(6) ?? "N/A"}',
                  ),
                  if (unidad['velocidad'] != null) ...[
                    const SizedBox(height: 14),
                    _buildInfoItem(
                      Icons.speed_rounded,
                      'Velocidad',
                      '${(unidad['velocidad'] * 3.6).toStringAsFixed(1)} km/h',
                    ),
                  ],
                  if (unidad['precision'] != null) ...[
                    const SizedBox(height: 14),
                    _buildInfoItem(
                      Icons.gps_fixed_rounded,
                      'Precisión',
                      '±${unidad['precision'].toStringAsFixed(0)} metros',
                    ),
                  ],
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        if (unidad['lat'] != null && unidad['lng'] != null) {
                          _logica.mapController.move(
                            LatLng(unidad['lat'], unidad['lng']),
                            16.0,
                          );
                        }
                      },
                      icon: const Icon(Icons.my_location_rounded, size: 20),
                      label: const Text(
                        'Ver en el mapa',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: lineaColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.12),
                Colors.white.withOpacity(0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: Colors.white.withOpacity(0.8)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getColorLinea(String? linea) {
    if (linea == null) return const Color(0xFF64748B);

    switch (linea.toLowerCase()) {
      case '18':
        return const Color(0xFF3B82F6);
      case '22':
        return const Color(0xFF10B981);
      case '55':
        return const Color(0xFFEF4444);
      case 'naranja':
        return const Color(0xFFF97316);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _badgeAnimationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _logica.dispose();
    _lineasLogica.dispose();
    super.dispose();
  }
}
