import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '/app_localizations.dart';
import '/language_provider.dart';

class ConfiguracionScreen extends StatelessWidget {
  const ConfiguracionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final langProvider = Provider.of<LanguageProvider>(context);
    final loc = AppLocalizations.of(context)!;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFE8EDF2),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSectionHeader(loc.t('language'), Icons.language),
          const SizedBox(height: 12),
          _buildLanguageCard(
            context,
            'es',
            loc.t('spanish'),
            'Español',
            Icons.flag,
            langProvider.locale.languageCode == 'es',
            () => _cambiarIdioma(context, langProvider, 'es'),
          ),
          const SizedBox(height: 12),
          _buildLanguageCard(
            context,
            'qu',
            loc.t('quechua'),
            'Runa Simi',
            Icons.flag,
            langProvider.locale.languageCode == 'qu',
            () => _cambiarIdioma(context, langProvider, 'qu'),
          ),
          const SizedBox(height: 12),
          _buildLanguageCard(
            context,
            'ay',
            loc.t('aymara'),
            'Aymar Aru',
            Icons.flag,
            langProvider.locale.languageCode == 'ay',
            () => _cambiarIdioma(context, langProvider, 'ay'),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF4285F4).withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF4285F4).withOpacity(0.3),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  color: Color(0xFF4285F4),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _getInfoText(langProvider.locale.languageCode),
                    style: const TextStyle(
                      color: Color(0xFF1E3A5F),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF4285F4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E3A5F),
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageCard(
    BuildContext context,
    String code,
    String name,
    String nativeName,
    IconData icon,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return Card(
      elevation: isSelected ? 4 : 2,
      shadowColor: isSelected
          ? const Color(0xFF4285F4).withOpacity(0.3)
          : Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isSelected
            ? const BorderSide(color: Color(0xFF4285F4), width: 2)
            : BorderSide.none,
      ),
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF4285F4)
                      : const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 32,
                  color: isSelected ? Colors.white : const Color(0xFF1E3A5F),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isSelected
                            ? const Color(0xFF4285F4)
                            : const Color(0xFF1E3A5F),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nativeName,
                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 20),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _getInfoText(String languageCode) {
    switch (languageCode) {
      case 'qu':
        return 'Kay appqa runasimiman tikrasqa kachkan. Tukuy pantallakuna kay simillapi rikurinqa.';
      case 'ay':
        return 'Aka appx aymar arur mayjt\'atawa. Taqi pantallanakas aka arunimp uñstani.';
      default:
        return 'La aplicación está configurada en español. Todas las pantallas se mostrarán en este idioma.';
    }
  }

  Future<void> _cambiarIdioma(
    BuildContext context,
    LanguageProvider provider,
    String code,
  ) async {
    if (provider.locale.languageCode == code) return;

    await provider.setLanguage(code);

    if (!context.mounted) return;

    final loc = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                loc.t('language_changed'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
