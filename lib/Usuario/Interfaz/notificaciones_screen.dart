import 'package:flutter/material.dart';
import '../logica/notificaciones_acercamiento.dart';

/// Widget para configurar notificaciones de disponibilidad por horario
class NotificacionesHorarioWidget extends StatefulWidget {
  final String? lineaSeleccionada;

  const NotificacionesHorarioWidget({super.key, this.lineaSeleccionada});

  @override
  State<NotificacionesHorarioWidget> createState() =>
      _NotificacionesHorarioWidgetState();
}

class _NotificacionesHorarioWidgetState
    extends State<NotificacionesHorarioWidget> {
  final NotificacionesAcercamiento _notificaciones =
      NotificacionesAcercamiento();

  List<String> _horariosSeleccionados = ['20:00', '20:30', '21:00'];
  bool _cargando = false;

  @override
  Widget build(BuildContext context) {
    final activas = _notificaciones.notificacionesHorarioActivas;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Título
            Row(
              children: [
                const Icon(Icons.schedule, color: Colors.blue),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Notificaciones de Disponibilidad',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Switch(
                  value: activas,
                  onChanged: widget.lineaSeleccionada == null
                      ? null
                      : (value) => _toggleNotificaciones(value),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Descripción
            Text(
              'Recibe notificaciones sobre unidades disponibles en horarios específicos',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),

            const SizedBox(height: 16),

            // Estado actual
            if (widget.lineaSeleccionada == null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Selecciona una línea primero',
                        style: TextStyle(color: Colors.orange),
                      ),
                    ),
                  ],
                ),
              )
            else if (activas)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green),
                        const SizedBox(width: 12),
                        Text(
                          'Activo para línea ${_notificaciones.lineaHorario}',
                          style: const TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Horarios: ${_notificaciones.horariosConfigurables.join(", ")}',
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                  ],
                ),
              ),

            // Configuración de horarios
            if (!activas && widget.lineaSeleccionada != null) ...[
              const SizedBox(height: 16),
              const Text(
                'Selecciona los horarios:',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _generarOpcionesHorarios(),
              ),
              const SizedBox(height: 16),
              // Botón para agregar horario personalizado
              OutlinedButton.icon(
                onPressed: () => _mostrarDialogoHorarioPersonalizado(),
                icon: const Icon(Icons.add),
                label: const Text('Agregar horario personalizado'),
              ),
            ],

            // Botón de acción
            if (widget.lineaSeleccionada != null && !activas) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _cargando ? null : () => _activarNotificaciones(),
                  icon: _cargando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.notifications_active),
                  label: Text(
                    _cargando ? 'Activando...' : 'Activar notificaciones',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _generarOpcionesHorarios() {
    final horariosPopulares = [
      '06:00',
      '06:30',
      '07:00',
      '07:30',
      '08:00',
      '08:30',
      '12:00',
      '12:30',
      '13:00',
      '13:30',
      '17:00',
      '17:30',
      '18:00',
      '18:30',
      '19:00',
      '19:30',
      '20:00',
      '20:30',
      '21:00',
      '21:30',
      '22:00',
    ];

    return horariosPopulares.map((horario) {
      final seleccionado = _horariosSeleccionados.contains(horario);
      return FilterChip(
        label: Text(horario),
        selected: seleccionado,
        onSelected: (selected) {
          setState(() {
            if (selected) {
              if (!_horariosSeleccionados.contains(horario)) {
                _horariosSeleccionados.add(horario);
                _horariosSeleccionados.sort();
              }
            } else {
              _horariosSeleccionados.remove(horario);
            }
          });
        },
        selectedColor: Colors.blue[100],
        checkmarkColor: Colors.blue[700],
      );
    }).toList();
  }

  Future<void> _mostrarDialogoHorarioPersonalizado() async {
    TimeOfDay? horarioSeleccionado = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (horarioSeleccionado != null) {
      final horarioString =
          '${horarioSeleccionado.hour.toString().padLeft(2, '0')}:${horarioSeleccionado.minute.toString().padLeft(2, '0')}';

      setState(() {
        if (!_horariosSeleccionados.contains(horarioString)) {
          _horariosSeleccionados.add(horarioString);
          _horariosSeleccionados.sort();
        }
      });
    }
  }

  Future<void> _toggleNotificaciones(bool activar) async {
    if (activar) {
      await _activarNotificaciones();
    } else {
      _notificaciones.desactivarNotificacionesHorario();
      setState(() {});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notificaciones de horario desactivadas'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _activarNotificaciones() async {
    if (_horariosSeleccionados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un horario'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _cargando = true);

    try {
      final resultado = await _notificaciones.activarNotificacionesHorario(
        linea: widget.lineaSeleccionada!,
        horariosPersonalizados: _horariosSeleccionados,
      );

      if (mounted) {
        setState(() => _cargando = false);

        if (resultado['success']) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(resultado['message']),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(resultado['message']),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _cargando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}
