import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Delegado de Material que cae de vuelta al español para idiomas no soportados
class FallbackMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async {
    // Para quechua y aimara, usar español
    if (locale.languageCode == 'qu' || locale.languageCode == 'ay') {
      return await GlobalMaterialLocalizations.delegate.load(
        const Locale('es'),
      );
    }
    // Para otros idiomas, intentar cargar normalmente
    return await GlobalMaterialLocalizations.delegate.load(locale);
  }

  @override
  bool shouldReload(FallbackMaterialLocalizationsDelegate old) => false;
}

/// Delegado de Cupertino que cae de vuelta al español para idiomas no soportados
class FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) async {
    // Para quechua y aimara, usar español
    if (locale.languageCode == 'qu' || locale.languageCode == 'ay') {
      return await GlobalCupertinoLocalizations.delegate.load(
        const Locale('es'),
      );
    }
    // Para otros idiomas, intentar cargar normalmente
    return await GlobalCupertinoLocalizations.delegate.load(locale);
  }

  @override
  bool shouldReload(FallbackCupertinoLocalizationsDelegate old) => false;
}
