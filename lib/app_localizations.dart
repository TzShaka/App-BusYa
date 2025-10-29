import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static final Map<String, Map<String, String>> _localizedValues = {
    'es': {
      // Menú Principal
      'main_menu': 'Menú Principal',
      'welcome': 'Bienvenido',
      'view_routes': 'Ver Rutas',
      'profile': 'Perfil',
      'settings': 'Configuración',
      'notifications': 'Notificaciones',
      'help': 'Ayuda',
      'about': 'Acerca de',
      'logout': 'Cerrar Sesión',
      'explore_routes': 'Explorar rutas disponibles',
      'my_info': 'Mi información',
      'system_settings': 'Ajustes del sistema',
      'view_alerts': 'Ver avisos',
      'support_faq': 'Soporte y FAQ',
      'app_info': 'Información de la app',
      'coming_soon': 'Próximamente',

      // Ver Rutas
      'available_routes': 'Rutas Disponibles',
      'no_routes': 'No hay rutas disponibles',
      'select_route_first': 'Primero selecciona una ruta',
      'select_route_info':
          'Selecciona una ruta para ver las unidades en tiempo real',
      'share_location': 'Compartir mi ubicación',
      'stop_sharing': 'Dejar de compartir ubicación',
      'activate_notifications': 'Activar notificaciones',
      'deactivate_notifications': 'Desactivar notificaciones',
      'show_units': 'Mostrar unidades',
      'hide_units': 'Ocultar unidades',
      'sharing_location': 'Compartiendo ubicación',
      'notifications_active': 'Notificaciones activas',
      'active_units': 'unidades activas',
      'active_unit': 'unidad activa',
      'near_route': 'de la ruta',
      'very_close': '¡Muy cerca!',
      'calculating': 'Calculando...',

      // Unidades
      'unit': 'Unidad',
      'line': 'Línea',
      'last_update': 'Última actualización',
      'coordinates': 'Coordenadas',
      'speed': 'Velocidad',
      'precision': 'Precisión',
      'view_on_map': 'Ver en el mapa',
      'unknown': 'Desconocida',
      'points': 'puntos',
      'stops': 'paraderos',

      // Diálogos
      'confirm': 'Confirmar',
      'cancel': 'Cancelar',
      'close': 'Cerrar',
      'logout_title': 'Cerrar Sesión',
      'logout_message': '¿Estás seguro de que deseas cerrar sesión?',
      'stop_sharing_title': 'Dejar de compartir ubicación',
      'stop_sharing_message':
          '¿Deseas dejar de compartir tu ubicación?\n\nLos buses ya no podrán verte en el mapa.',
      'stop': 'Detener',
      'location_disabled': 'Ubicación Desactivada',
      'location_disabled_message':
          'Para compartir tu ubicación, necesitas activar el servicio de ubicación en tu dispositivo.',
      'open_settings': 'Abrir Configuración',

      // Acerca de
      'about_title': 'Acerca de Busya',
      'app_name': 'Busya',
      'version': 'Versión 1.0.0',
      'developed_with': 'Desarrollado con Flutter y Firebase',

      // Configuración
      'language': 'Idioma',
      'select_language': 'Seleccionar idioma',
      'spanish': 'Español',
      'quechua': 'Quechua',
      'aymara': 'Aimara',
      'language_changed': 'Idioma cambiado exitosamente',
    },
    'qu': {
      // Menú Principal
      'main_menu': 'Hatun Akllana',
      'welcome': 'Allin hamusqayki',
      'view_routes': 'Ñankunata Qhaway',
      'profile': 'Ñuqap Willakuyniy',
      'settings': 'tupachiy',
      'notifications': 'Willaykuna',
      'help': 'Yanapay',
      'about': 'Kaypi',
      'logout': 'Lluqsiy',
      'explore_routes': 'Ñankunata maskay',
      'my_info': 'Ñuqap willakuyniy',
      'system_settings': 'Sistemap allichayninkunata',
      'view_alerts': 'Willariykunata qhaway',
      'support_faq': 'Yanapay tapuykunawan',
      'app_info': 'Aplicacionmanta willay',
      'coming_soon': 'Hamuq pachapi',

      // Ver Rutas
      'available_routes': 'Ñankuna Kachkan',
      'no_routes': 'Mana ñankuna kanchu',
      'select_route_first': 'Ñaupaqta huk ñanta akllay',
      'select_route_info':
          'Huk ñanta akllay chiqap pachanpi unidadkunata qhawanaykipaq',
      'share_location': 'Maypichus kani chayta quy',
      'stop_sharing': 'Ama maypichus kani chayta quychu',
      'activate_notifications': 'Willakunata paqarichiy',
      'deactivate_notifications': 'Willakunata wañuchiy',
      'show_units': 'Unidadkunata rikuchiy',
      'hide_units': 'Unidadkunata pakay',
      'sharing_location': 'Maypichus kani chayta quspa',
      'notifications_active': 'Willaykuna llamkachkan',
      'active_units': 'unidadkuna llamkachkan',
      'active_unit': 'unidad llamkachkan',
      'near_route': 'ñanmanta',
      'very_close': '¡Ancha qayllapiña!',
      'calculating': 'Yupaspa...',

      // Unidades
      'unit': 'Unidad',
      'line': 'Linea',
      'last_update': 'Qhipa musuqchay',
      'coordinates': 'Coordenadakuna',
      'speed': 'Utqaylla',
      'precision': 'Chiqan',
      'view_on_map': 'Mapapi qhaway',
      'unknown': 'Mana riqsisqa',
      'points': 'puntukuna',
      'stops': 'paraderkuna',

      // Diálogos
      'confirm': 'Takyachiy',
      'cancel': 'Ama niy',
      'close': 'Wichqay',
      'logout_title': 'Lluqsiy',
      'logout_message': '¿Chiqamantachu lluqsiyta munankiri?',
      'stop_sharing_title': 'Ama maypichus kani chayta quychu',
      'stop_sharing_message':
          '¿Munankichu ama maypichus kanki chayta quychu?\n\nBuskuna ama qamta qhawasunkiñachu mapapi.',
      'stop': 'Sayachiy',
      'location_disabled': 'Maypichus kay wañuchisqa',
      'location_disabled_message':
          'Maypichus kanki chayta quynaykipaq, dispositivoykipi maypichus kay serviciota paqarichinayki.',
      'open_settings': 'Allichayta kichay',

      // Acerca de
      'about_title': 'Busyamanta',
      'app_name': 'Busya',
      'version': 'Version 1.0.0',
      'developed_with': 'Flutter chaymanta Firebasewan rurasqa',

      // Configuración
      'language': 'Simi',
      'select_language': 'Simita akllay',
      'spanish': 'Español',
      'quechua': 'Quechua',
      'aymara': 'Aimara',
      'language_changed': 'Simiqa allinta hukchasqa',
    },
    'ay': {
      // Menú Principal
      'main_menu': 'Jach\'a Ajllita',
      'welcome': 'Sum jutawi',
      'view_routes': 'Thakhinaka Uñjañataki',
      'profile': 'Nayan Yatiyawinaka',
      'settings': 'Askichañataki',
      'notifications': 'Yatiyawinaka',
      'help': 'Yanapt\'añataki',
      'about': 'Akana',
      'logout': 'Mistuñataki',
      'explore_routes': 'Thakhinaka thaqhañataki',
      'my_info': 'Nayan yatiyawinaka',
      'system_settings': 'Sisteman askichañanaka',
      'view_alerts': 'Yatiyawinaka uñjañataki',
      'support_faq': 'Yanapt\'aña jiskt\'awinakampi',
      'app_info': 'Aplicacionat yatiyawi',
      'coming_soon': 'Jutir pachana',

      // Ver Rutas
      'available_routes': 'Thakhinaka Utji',
      'no_routes': 'Janiw thakhinakax utjkiti',
      'select_route_first': 'Nayrax maya thakhi ajlliñam',
      'select_route_info':
          'Maya thakhi ajllim chiqap pachan unidadanaka uñjañataki',
      'share_location': 'Kawkhans utjta yatiyañataki',
      'stop_sharing': 'Jan kawkhans utjta yatiyañataki',
      'activate_notifications': 'Yatiyawinaka jalt\'ayañataki',
      'deactivate_notifications': 'Yatiyawinaka jiwayañataki',
      'show_units': 'Unidadanaka uñachayañataki',
      'hide_units': 'Unidadanaka imt\'ayañataki',
      'sharing_location': 'Kawkhans utjta yatiyasa',
      'notifications_active': 'Yatiyawinaka irnaqasipxi',
      'active_units': 'unidadanaka irnaqasipxi',
      'active_unit': 'unidad irnaqasipxi',
      'near_route': 'thakhinkat',
      'very_close': '¡Wali jak\'anipuniwa!',
      'calculating': 'Jakhuña...',

      // Unidades
      'unit': 'Unidad',
      'line': 'Linea',
      'last_update': 'Qhipa machaqaña',
      'coordinates': 'Coordenadanaka',
      'speed': 'Jarank\'añataki',
      'precision': 'Chiqapa',
      'view_on_map': 'Mapat uñjañataki',
      'unknown': 'Jan uñt\'ata',
      'points': 'chimpunaka',
      'stops': 'paradernaka',

      // Diálogos
      'confirm': 'Jikxatañataki',
      'cancel': 'Jan lurañataki',
      'close': 'Jist\'antañataki',
      'logout_title': 'Mistuñataki',
      'logout_message': '¿Chiqpachatsa mistuñ munsta?',
      'stop_sharing_title': 'Jan kawkhans utjta yatiyañataki',
      'stop_sharing_message':
          '¿Munasmati jan kawkhans utjta yatiyañataki?\n\nBusanakax janiw mapat uñjapxañäkiti.',
      'stop': 'Sayt\'ayañataki',
      'location_disabled': 'Kawkhans uka jiwayata',
      'location_disabled_message':
          'Kawkhans utjta yatiyañataki, dispositivom kawkhans uka servicio jalt\'ayañamaw.',
      'open_settings': 'Askichañataki jist\'arañataki',

      // Acerca de
      'about_title': 'Busyat',
      'app_name': 'Busya',
      'version': 'Version 1.0.0',
      'developed_with': 'Flutter ukat Firebasempi lurata',

      // Configuración
      'language': 'Aru',
      'select_language': 'Aru ajlliñataki',
      'spanish': 'Español',
      'quechua': 'Quechua',
      'aymara': 'Aimara',
      'language_changed': 'Arux suma mayjt\'atawa',
    },
  };

  String translate(String key) {
    return _localizedValues[locale.languageCode]?[key] ?? key;
  }

  // Método helper
  String t(String key) => translate(key);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return ['es', 'qu', 'ay'].contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
