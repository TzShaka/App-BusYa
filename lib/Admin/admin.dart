import 'package:flutter/material.dart';
import '/prefs_helper.dart';
import '/login.dart';
import '/admin/registrar_trabajadores.dart';
import '/admin/gestionar_rutas.dart';
import '/admin/reporte_unidades.dart';
import 'sistema_deteccion_llegadas.dart';
import '/admin/diagnostico_ubicaciones_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  String _adminName = '';
  bool _isLoading = true;

  // ✅ NUEVO: Sistema de detección automática
  final SistemaDeteccionLlegadas _deteccion = SistemaDeteccionLlegadas();
  bool _sistemaDeteccionActivo = false;

  @override
  void initState() {
    super.initState();
    _cargarDatosAdmin();
    // ✅ Iniciar sistema de detección automática
    _iniciarSistemaDeteccion();
  }

  Future<void> _cargarDatosAdmin() async {
    final userData = await PrefsHelper.getUserData();

    setState(() {
      _adminName = userData?['nombreCompleto'] ?? 'Admin';
      _isLoading = false;
    });
  }

  // ✅ NUEVO: Iniciar sistema de detección
  Future<void> _iniciarSistemaDeteccion() async {
    try {
      await _deteccion.iniciar();
      setState(() {
        _sistemaDeteccionActivo = true;
      });
      print('✅ Sistema de detección de llegadas activo');
    } catch (e) {
      print('❌ Error al iniciar sistema de detección: $e');
    }
  }

  // ✅ NUEVO: Toggle del sistema de detección
  Future<void> _toggleSistemaDeteccion() async {
    if (_sistemaDeteccionActivo) {
      _deteccion.detener();
      setState(() {
        _sistemaDeteccionActivo = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sistema de detección desactivado'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      await _iniciarSistemaDeteccion();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sistema de detección activado'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cerrar Sesión'),
        content: const Text('¿Deseas salir de tu cuenta?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Salir'),
          ),
        ],
      ),
    );

    if (confirmar == true && mounted) {
      await PrefsHelper.logout();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    // ✅ Detener sistema al salir
    _deteccion.detener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF8FAFC), Color(0xFFEFF6FF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header mejorado
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF003D82), Color(0xFF001F3F)],
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Panel de Administración',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white.withOpacity(0.85),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _adminName,
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.logout_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                              onPressed: _cerrarSesion,
                            ),
                          ),
                        ],
                      ),
                      // ✅ NUEVO: Indicador de sistema de detección
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _sistemaDeteccionActivo
                              ? Colors.green.withOpacity(0.2)
                              : Colors.orange.withOpacity(0.2),
                          border: Border.all(
                            color: _sistemaDeteccionActivo
                                ? Colors.green.withOpacity(0.5)
                                : Colors.orange.withOpacity(0.5),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _sistemaDeteccionActivo
                                  ? Icons.gps_fixed
                                  : Icons.gps_off,
                              color: _sistemaDeteccionActivo
                                  ? Colors.green[300]
                                  : Colors.orange[300],
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _sistemaDeteccionActivo
                                  ? 'Sistema Automático: ACTIVO'
                                  : 'Sistema Automático: INACTIVO',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.95),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _toggleSistemaDeteccion,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _sistemaDeteccionActivo
                                      ? 'Desactivar'
                                      : 'Activar',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Contenido principal
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gestión del Sistema',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _buildAdminCard(
                        icon: Icons.people_rounded,
                        title: 'Gestionar Usuarios',
                        description: 'Administrar trabajadores\ny permisos',
                        color: const Color(0xFF0066CC),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const RegistrarTrabajadoresScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildAdminCard(
                        icon: Icons.map_rounded,
                        title: 'Gestionar Rutas',
                        description: 'Crear y editar rutas\nde transporte',
                        color: const Color(0xFF00A86B),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const GestionarRutasScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildAdminCard(
                        icon: Icons.assignment_turned_in_rounded,
                        title: 'Registro de Unidades',
                        description: 'Control de unidades\ny horarios',
                        color: const Color(0xFFFF6B35),
                        // ✅ NUEVO: Badge con indicador de detección automática
                        badge: _sistemaDeteccionActivo
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'AUTO',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const ReporteAsistenciasScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                      // ✅ ACTUALIZADO: Sección informativa con estado del sistema
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFF003D82).withOpacity(0.08),
                              const Color(0xFF003D82).withOpacity(0.02),
                            ],
                          ),
                          border: Border.all(
                            color: const Color(0xFF003D82).withOpacity(0.2),
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF003D82,
                                    ).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    _sistemaDeteccionActivo
                                        ? Icons.radar
                                        : Icons.security_rounded,
                                    color: const Color(0xFF003D82),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _sistemaDeteccionActivo
                                        ? 'Sistema de Detección Activo'
                                        : 'Área Administrativa',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _sistemaDeteccionActivo
                                  ? '• Detección automática de llegadas habilitada\n• Las asistencias se registran cuando las unidades llegan a puntos de inicio/fin\n• Radio de detección: 100 metros\n• Registra IDA y VUELTA independientemente'
                                  : '• Administra de forma segura todos los trabajadores\n• Crea y modifica rutas de transporte\n• Registra asistencias de unidades\n• Monitorea actividades del sistema',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                                height: 1.6,
                              ),
                            ),
                            if (!_sistemaDeteccionActivo) ...[
                              const SizedBox(height: 12),
                              InkWell(
                                onTap: _toggleSistemaDeteccion,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    border: Border.all(
                                      color: Colors.green.withOpacity(0.3),
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.play_arrow,
                                        color: Colors.green[700],
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Activar detección automática',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.green[700],
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required VoidCallback onTap,
    Widget? badge, // ✅ NUEVO: Parámetro opcional para badge
  }) {
    return Material(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.1), width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                // ✅ NUEVO: Stack para agregar badge al ícono
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color.withOpacity(0.12),
                            color.withOpacity(0.04),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: color.withOpacity(0.15)),
                      ),
                      child: Icon(icon, color: color, size: 36),
                    ),
                    if (badge != null)
                      Positioned(top: -4, right: -4, child: badge),
                  ],
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: color,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
