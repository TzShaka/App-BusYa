import 'package:flutter/material.dart';
import 'prefs_helper.dart';
import 'login.dart';
import '/usuario/interfaz/ver_ruta_screen.dart';
import '/app_localizations.dart';
import '/usuario/interfaz/configuracion_screen.dart';
import '/usuario/interfaz/ver_saldo_screen.dart'; // ✅ IMPORTAR LA NUEVA PANTALLA

class VentanaPrincipal extends StatefulWidget {
  const VentanaPrincipal({super.key});

  @override
  State<VentanaPrincipal> createState() => _VentanaPrincipalState();
}

class _VentanaPrincipalState extends State<VentanaPrincipal> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String _nombreUsuario = '';
  bool _isLoading = true;
  String _currentScreenName = 'ver_rutas';
  String _currentTitle = '';

  @override
  void initState() {
    super.initState();
    _cargarDatosUsuario();
  }

  Future<void> _cargarDatosUsuario() async {
    final userData = await PrefsHelper.getUserData();

    setState(() {
      _nombreUsuario = userData?['nombreCompleto'] ?? 'Usuario';
      _isLoading = false;
    });
  }

  void _cambiarPantalla(String screenName, String title) {
    setState(() {
      _currentScreenName = screenName;
      _currentTitle = title;
    });
    Navigator.pop(context); // Cerrar drawer
  }

  // ✅ MÉTODO QUE ABRE EL DRAWER
  void _abrirDrawer() {
    print('🔍 Intentando abrir drawer desde VentanaPrincipal');
    print('🔍 scaffoldKey: $_scaffoldKey');
    print('🔍 currentState: ${_scaffoldKey.currentState}');
    _scaffoldKey.currentState?.openDrawer();
  }

  Widget _getCurrentScreen() {
    switch (_currentScreenName) {
      case 'ver_rutas':
        return VerRutasScreen(onOpenDrawer: _abrirDrawer);
      case 'billetera': // ✅ NUEVA PANTALLA
        return VerSaldoPage(onOpenDrawer: _abrirDrawer);
      case 'configuracion':
        return const ConfiguracionScreen();
      default:
        return VerRutasScreen(onOpenDrawer: _abrirDrawer);
    }
  }

  Future<void> _cerrarSesion() async {
    Navigator.pop(context); // Cerrar drawer

    final loc = AppLocalizations.of(context)!;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc.t('logout_title')),
        content: Text(loc.t('logout_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(loc.t('logout')),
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
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF1E3A5F),
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    // Establecer título por defecto si está vacío
    if (_currentTitle.isEmpty) {
      _currentTitle = loc.t('view_routes');
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF1E3A5F),
      drawer: _buildDrawer(loc),
      appBar: _currentScreenName == 'ver_rutas'
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF1E3A5F),
              elevation: 0,
              leading: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
              title: Text(
                _currentTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout, color: Colors.white, size: 28),
                  onPressed: _cerrarSesionDirecto,
                  tooltip: loc.t('logout'),
                ),
              ],
            ),
      body: _getCurrentScreen(),
    );
  }

  Future<void> _cerrarSesionDirecto() async {
    final loc = AppLocalizations.of(context)!;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc.t('logout_title')),
        content: Text(loc.t('logout_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(loc.t('logout')),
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

  Widget _buildDrawer(AppLocalizations loc) {
    return Drawer(
      child: Container(
        color: const Color(0xFF1E3A5F),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF2C3E50)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_circle,
                      color: Color(0xFF1E3A5F),
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    loc.t('welcome'),
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  Text(
                    _nombreUsuario,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            _buildDrawerItem(
              icon: Icons.route,
              title: loc.t('view_routes'),
              onTap: () {
                _cambiarPantalla('ver_rutas', loc.t('view_routes'));
              },
            ),
            // ✅ NUEVO: OPCIÓN DE BILLETERA
            _buildDrawerItem(
              icon: Icons.account_balance_wallet,
              title: 'Mi Billetera',
              onTap: () {
                _cambiarPantalla('billetera', 'Mi Billetera');
              },
            ),
            _buildDrawerItem(
              icon: Icons.settings,
              title: loc.t('settings'),
              onTap: () {
                _cambiarPantalla('configuracion', loc.t('settings'));
              },
            ),
            const Divider(color: Colors.white24, thickness: 1),
            _buildDrawerItem(
              icon: Icons.logout,
              title: loc.t('logout'),
              textColor: Colors.red[300],
              onTap: _cerrarSesion,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? textColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: textColor ?? Colors.white),
      title: Text(
        title,
        style: TextStyle(color: textColor ?? Colors.white, fontSize: 16),
      ),
      onTap: onTap,
    );
  }
}
