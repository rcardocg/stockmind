/// ═════════════════════════════════════════════
/// FILE: especialidades_management_screen.dart
/// PURPOSE: CRUD de especialidades (tabla public.especialidades) solo ADMIN
/// STATUS: READY
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/especialidad_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/especialidad_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
/// SCREENS / ADMIN
// ╚════════════════════════╝

class EspecialidadesManagementScreen extends ConsumerStatefulWidget {
  const EspecialidadesManagementScreen({super.key});

  @override
  ConsumerState<EspecialidadesManagementScreen> createState() =>
      _EspecialidadesManagementScreenState();
}

class _EspecialidadesManagementScreenState
    extends ConsumerState<EspecialidadesManagementScreen> {
  Future<void> _refresh() async {
    ref.invalidate(especialidadesProvider);
  }

  Future<void> _showForm({Especialidad? existing}) async {
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    bool esEmergencia = existing?.esEmergencia ?? false;
    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;
              setDialogState(() => isSaving = true);
              try {
                final repo = ref.read(especialidadRepositoryProvider);
                if (existing == null) {
                  await repo.createEspecialidad(
                    nombre: nombreCtrl.text,
                    esEmergencia: esEmergencia,
                  );
                } else {
                  await repo.updateEspecialidad(
                    existing.copyWith(
                      nombre: nombreCtrl.text.trim(),
                      esEmergencia: esEmergencia,
                    ),
                  );
                }
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                AppLogger.error('ERROR_SAVE_ESPECIALIDAD', e);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('No se pudo guardar: $e')),
                  );
                }
              } finally {
                if (context.mounted) setDialogState(() => isSaving = false);
              }
            }

            return AlertDialog(
              title: Text(
                existing == null ? 'Nueva Especialidad' : 'Editar Especialidad',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nombreCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nombre * (único)',
                        hintText: 'Ej. Ginecología, Emergencia, Pediatría',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'El nombre es obligatorio'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Es emergencia',
                        style: TextStyle(fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Marca la especialidad que atiende urgencias.',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: esEmergencia,
                      onChanged: (v) => setDialogState(() => esEmergencia = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: isSaving ? null : submit,
                  icon: isSaving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(existing == null ? 'Crear' : 'Guardar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true) {
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.colors(context).success,
            content: Text(
              existing == null
                  ? 'Especialidad creada correctamente'
                  : 'Especialidad actualizada correctamente',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(Especialidad esp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar especialidad?'),
        content: Text(
          'Se eliminará "${esp.nombre}". Las consultas/citas que usen esta FK quedarán huérfanas o bloquearán el borrado según RLS/FK.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(especialidadRepositoryProvider).deleteEspecialidad(esp.id);
      await _refresh();
    } catch (e) {
      AppLogger.error('ERROR_DELETE_ESPECIALIDAD', e);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final espAsync = ref.watch(especialidadesProvider);

    return ApplicationScaffold(
      module: AppModule.organization,
      appBar: const CustomAppBar(
        title: 'Gestión de Especialidades',
        role: UserRole.ADMIN,
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva'),
        onPressed: () => _showForm(),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: espAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error al cargar especialidades:\n$e',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (lista) {
            if (lista.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Sin especialidades registradas.\nCrea la primera con el botón "Nueva".',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final e = lista[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: e.esEmergencia
                          ? AppTheme.colors(context).errorSoft
                          : AppTheme.colors(context).primarySoft,
                      foregroundColor: e.esEmergencia
                          ? AppTheme.colors(context).error
                          : AppTheme.colors(context).primary,
                      child: Icon(
                        e.esEmergencia
                            ? Icons.emergency_rounded
                            : Icons.medical_services_rounded,
                      ),
                    ),
                    title: Text(
                      e.nombre,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      e.esEmergencia
                          ? 'Emergencia · ${e.isGinecologia ? "Gine/Obst" : "General"}'
                          : (e.isGinecologia
                                ? 'Ginecología / Obstetricia'
                                : 'Consulta general'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: AppTheme.colors(context).primary,
                          tooltip: 'Editar',
                          onPressed: () => _showForm(existing: e),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                          ),
                          color: AppTheme.colors(context).error,
                          tooltip: 'Eliminar',
                          onPressed: () => _confirmDelete(e),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
