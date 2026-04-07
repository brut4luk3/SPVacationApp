import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sp_vacation_app/app/theme_mode_controller.dart';
import 'package:sp_vacation_app/features/trip/domain/models/activity.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_plan.dart';
import 'package:sp_vacation_app/features/trip/presentation/controllers/trip_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio/dio.dart';

class TripHomePage extends ConsumerWidget {
  const TripHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allPlansAsync = ref.watch(allPlansProvider);
    final currentPlanAsync = ref.watch(currentDayPlanProvider);
    final selectedDay = ref.watch(selectedDayProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SP Trip Planner ✨'),
        actions: [
          IconButton(
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
            tooltip: 'Alternar tema',
          ),
          IconButton(
            onPressed: () => ref.invalidate(allPlansProvider),
            icon: const Icon(Icons.sync_rounded),
            tooltip: 'Sincronizar agora',
          ),
          IconButton(
            onPressed: () => _showCreateDaySheet(context, ref),
            icon: const Icon(Icons.calendar_month_rounded),
            tooltip: 'Criar novo dia',
          ),
        ],
      ),
      body: allPlansAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorView(
          message: 'Erro ao carregar roteiro: $error',
          onRetry: () => ref.invalidate(allPlansProvider),
        ),
        data: (allPlans) {
          if (allPlans.isEmpty) {
            return _ErrorView(
              message: 'Nenhum dia encontrado na planilha.',
              onRetry: () => ref.invalidate(allPlansProvider),
            );
          }

          if (selectedDay == null ||
              !allPlans.any((element) => element.day == selectedDay)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ref.read(selectedDayProvider.notifier).select(allPlans.first.day);
            });
          }

          return currentPlanAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _ErrorView(
              message: 'Erro ao montar o dia: $error',
              onRetry: () => ref.invalidate(allPlansProvider),
            ),
            data: (dayPlan) {
              if (dayPlan == null) {
                return _ErrorView(
                  message: 'Não foi possível identificar o dia selecionado.',
                  onRetry: () => ref.invalidate(allPlansProvider),
                );
              }

              return _DayPlanView(dayPlan: dayPlan);
            },
          );
        },
      ),
      bottomNavigationBar: allPlansAsync.when(
        loading: () => null,
        error: (_, _) => null,
        data: (plans) {
          if (plans.isEmpty) return null;
          final safeSelected = plans.indexWhere((e) => e.day == selectedDay);
          return NavigationBar(
            selectedIndex: safeSelected >= 0 ? safeSelected : 0,
            onDestinationSelected: (index) {
              ref.read(selectedDayProvider.notifier).select(plans[index].day);
            },
            destinations: plans
                .map(
                  (e) => NavigationDestination(
                    icon: const Icon(Icons.place_outlined),
                    selectedIcon: const Icon(Icons.place_rounded),
                    label: _compactDayLabel(e.day),
                  ),
                )
                .toList(),
          );
        },
      ),
      floatingActionButton: currentPlanAsync.when(
        loading: () => null,
        error: (_, _) => null,
        data: (plan) {
          if (plan == null) return null;
          return _ActionsFab(dayPlan: plan);
        },
      ),
    );
  }
}

class _ActionsFab extends ConsumerWidget {
  const _ActionsFab({required this.dayPlan});
  final DayPlan dayPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton.small(
          heroTag: 'mission-fab',
          onPressed: () => _showMissionSheet(context, ref, dayPlan),
          tooltip: 'Atualizar missão',
          child: const Icon(Icons.flag_circle_rounded),
        ),
        const SizedBox(height: 10),
        FloatingActionButton.extended(
          heroTag: 'add-fab',
          onPressed: () => _showAddActivitySheet(context, ref, dayPlan),
          icon: const Icon(Icons.add_task_rounded),
          label: const Text('Nova atividade'),
        ),
      ],
    );
  }
}

class _DayPlanView extends StatelessWidget {
  const _DayPlanView({required this.dayPlan});
  final DayPlan dayPlan;

  @override
  Widget build(BuildContext context) {
    final now = DateFormat('HH:mm').format(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Text('🧭')),
            title: Text(dayPlan.day),
            subtitle: Text('Atualização automática ativa • $now'),
          ),
        ),
        const SizedBox(height: 8),
        if (dayPlan.activities.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Sem atividades por enquanto. Que tal adicionar uma? 😊',
              ),
            ),
          )
        else
          ...dayPlan.activities.map(
            (activity) => _ActivityCard(
              plan: dayPlan,
              activity: activity,
              onTap: () => _showEditActivitySheet(
                context,
                dayPlan: dayPlan,
                activity: activity,
              ),
            ),
          ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.plan,
    required this.activity,
    required this.onTap,
  });
  final DayPlan plan;
  final ActivityItem activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <MapEntry<String, String>>[];
    if (plan.headers.isNotEmpty) {
      for (final header in plan.headers) {
        final key = _headerToApiField(header);
        rows.add(MapEntry(header, activity.fields[key] ?? ''));
      }
    } else {
      for (final entry in activity.fields.entries) {
        rows.add(MapEntry(_titleize(entry.key), entry.value));
      }
    }

    final extras = activity.fields.entries
        .where(
          (entry) => !rows.any(
            (row) =>
                row.value == entry.value &&
                _headerToApiField(row.key) == entry.key,
          ),
        )
        .toList();
    for (final entry in extras) {
      rows.add(MapEntry(_titleize(entry.key), entry.value));
    }

    final address = activity.fields['address']?.trim() ?? '';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Atividade #${activity.id} 🎯',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (address.isNotEmpty)
                    IconButton(
                      onPressed: () => _openAddressOnMaps(context, address),
                      tooltip: 'Abrir no Google Maps',
                      icon: const Icon(Icons.map_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ...rows.map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 100,
                        child: Row(
                          children: [
                            Icon(
                              _iconForField(row.key),
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${row.key}:',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _isAddressField(row.key) && row.value.isNotEmpty
                            ? InkWell(
                                onTap: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: row.value),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Endereco copiado para a area de transferencia.',
                                      ),
                                    ),
                                  );
                                },
                                child: Text(
                                  row.value,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        decoration: TextDecoration.underline,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              )
                            : Text(
                                row.value.isEmpty ? '—' : row.value,
                                style: _isMissionField(row.key)
                                    ? Theme.of(
                                        context,
                                      ).textTheme.bodyLarge?.copyWith(
                                        color: const Color(0xFFE65100),
                                        fontWeight: FontWeight.w700,
                                        fontStyle: FontStyle.italic,
                                      )
                                    : null,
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
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Ops! 😵', style: TextStyle(fontSize: 28)),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showCreateDaySheet(BuildContext context, WidgetRef ref) async {
  final parentContext = context;
  final controller = TextEditingController();
  var isSaving = false;
  await showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    labelText: 'Novo dia (ex: 15/04 - Terça)',
                    prefixIcon: Icon(Icons.edit_calendar_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final day = controller.text.trim();
                          if (day.isEmpty) return;
                          setModalState(() => isSaving = true);
                          try {
                            await ref.read(tripActionsProvider).createDay(day);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (parentContext.mounted) {
                              await _showStatusDialog(
                                parentContext,
                                title: 'Sucesso',
                                message: 'Dia criado com sucesso.',
                                isSuccess: true,
                              );
                            }
                          } catch (error) {
                            if (sheetContext.mounted) {
                              await _showStatusDialog(
                                sheetContext,
                                title: 'Erro',
                                message: error.toString(),
                                isSuccess: false,
                              );
                            }
                          } finally {
                            if (sheetContext.mounted) {
                              setModalState(() => isSaving = false);
                            }
                          }
                        },
                  icon: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_rounded),
                  label: Text(isSaving ? 'Salvando...' : 'Criar dia'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<void> _showAddActivitySheet(
  BuildContext context,
  WidgetRef ref,
  DayPlan dayPlan,
) async {
  final parentContext = context;
  final controllers = <String, TextEditingController>{};
  var isSaving = false;
  final headers = dayPlan.headers.isNotEmpty
      ? dayPlan.headers
      : ['Horário', 'Evento', 'Endereço', 'Observação', 'Missão'];
  for (final header in headers) {
    controllers[header] = TextEditingController();
  }

  await showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setModalState) {
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...headers.map(
                  (header) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FieldInput(
                      header: header,
                      controller: controllers[header]!,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final payload = <String, String>{};
                          controllers.forEach((header, controller) {
                            final key = _headerToApiField(header);
                            payload[key] = controller.text.trim();
                          });
                          setModalState(() => isSaving = true);
                          try {
                            await ref
                                .read(tripActionsProvider)
                                .addActivity(day: dayPlan.day, fields: payload);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (parentContext.mounted) {
                              await _showStatusDialog(
                                parentContext,
                                title: 'Sucesso',
                                message: 'Atividade adicionada com sucesso.',
                                isSuccess: true,
                              );
                            }
                          } catch (error) {
                            if (sheetContext.mounted) {
                              await _showStatusDialog(
                                sheetContext,
                                title: 'Erro',
                                message: error.toString(),
                                isSuccess: false,
                              );
                            }
                          } finally {
                            if (sheetContext.mounted) {
                              setModalState(() => isSaving = false);
                            }
                          }
                        },
                  icon: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(isSaving ? 'Salvando...' : 'Adicionar atividade'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<void> _showEditActivitySheet(
  BuildContext context, {
  required DayPlan dayPlan,
  required ActivityItem activity,
}) async {
  final parentContext = context;
  var isSaving = false;
  final headers = dayPlan.headers.isNotEmpty
      ? dayPlan.headers
      : activity.fields.keys.map(_titleize).toList();
  final controllers = <String, TextEditingController>{};
  for (final header in headers) {
    final key = _headerToApiField(header);
    controllers[header] = TextEditingController(
      text: activity.fields[key] ?? '',
    );
  }

  await showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return Consumer(
        builder: (sheetContext, ref, _) {
          return StatefulBuilder(
            builder: (sheetContext, setModalState) {
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...headers.map(
                      (header) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _FieldInput(
                          header: header,
                          controller: controllers[header]!,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final payload = <String, String>{};
                              controllers.forEach((header, controller) {
                                payload[_headerToApiField(header)] = controller
                                    .text
                                    .trim();
                              });
                              setModalState(() => isSaving = true);
                              try {
                                await ref
                                    .read(tripActionsProvider)
                                    .updateActivity(
                                      day: dayPlan.day,
                                      event:
                                          (activity.fields['event'] ??
                                                  activity.fields['Evento'] ??
                                                  '')
                                              .trim(),
                                      fields: payload,
                                    );
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                if (parentContext.mounted) {
                                  await _showStatusDialog(
                                    parentContext,
                                    title: 'Sucesso',
                                    message:
                                        'Atividade atualizada com sucesso.',
                                    isSuccess: true,
                                  );
                                }
                              } on DioException catch (error) {
                                if (!sheetContext.mounted) return;
                                await _showStatusDialog(
                                  sheetContext,
                                  title: 'Erro ao salvar',
                                  message: error.message ?? 'Erro de rede/API',
                                  isSuccess: false,
                                );
                              } catch (error) {
                                if (!sheetContext.mounted) return;
                                await _showStatusDialog(
                                  sheetContext,
                                  title: 'Erro ao salvar',
                                  message: error.toString(),
                                  isSuccess: false,
                                );
                              } finally {
                                if (sheetContext.mounted) {
                                  setModalState(() => isSaving = false);
                                }
                              }
                            },
                      icon: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.edit_rounded),
                      label: Text(
                        isSaving ? 'Salvando...' : 'Salvar alterações',
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

Future<void> _showMissionSheet(
  BuildContext context,
  WidgetRef ref,
  DayPlan dayPlan,
) async {
  final parentContext = context;
  var isSaving = false;
  if (dayPlan.activities.isEmpty) return;
  String selectedEvent =
      dayPlan.activities.first.fields['event'] ??
      dayPlan.activities.first.fields['Evento'] ??
      '';
  final missionController = TextEditingController();

  await showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedEvent.isEmpty ? null : selectedEvent,
                  items: dayPlan.activities
                      .map((activity) {
                        final label = activity.fields['event'] ?? '';
                        return DropdownMenuItem<String>(
                          value: label,
                          child: Text(
                            label.isEmpty ? 'Evento sem nome' : label,
                          ),
                        );
                      })
                      .toSet()
                      .toList(),
                  onChanged: isSaving
                      ? null
                      : (value) => selectedEvent = value ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Evento',
                    prefixIcon: Icon(Icons.celebration_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: missionController,
                  enabled: !isSaving,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Missão',
                    prefixIcon: Icon(Icons.flag_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (selectedEvent.isEmpty) return;
                          setModalState(() => isSaving = true);
                          try {
                            await ref
                                .read(tripActionsProvider)
                                .updateMission(
                                  day: dayPlan.day,
                                  event: selectedEvent,
                                  mission: missionController.text.trim(),
                                );
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (parentContext.mounted) {
                              await _showStatusDialog(
                                parentContext,
                                title: 'Sucesso',
                                message: 'Missao salva com sucesso.',
                                isSuccess: true,
                              );
                            }
                          } catch (error) {
                            if (sheetContext.mounted) {
                              await _showStatusDialog(
                                sheetContext,
                                title: 'Erro',
                                message: error.toString(),
                                isSuccess: false,
                              );
                            }
                          } finally {
                            if (sheetContext.mounted) {
                              setModalState(() => isSaving = false);
                            }
                          }
                        },
                  icon: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.done_all_rounded),
                  label: Text(isSaving ? 'Salvando...' : 'Salvar missão'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<void> _showStatusDialog(
  BuildContext context, {
  required String title,
  required String message,
  required bool isSuccess,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        icon: Icon(
          isSuccess ? Icons.check_circle_rounded : Icons.error_rounded,
          color: isSuccess ? Colors.green : Colors.red,
        ),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      );
    },
  );
}

String _headerToApiField(String header) {
  const mapping = {
    'horário': 'time',
    'evento': 'event',
    'endereço': 'address',
    'observação': 'observation',
    'missão': 'mission',
  };
  final normalized = header.toLowerCase().trim();
  return mapping[normalized] ?? normalized.replaceAll(' ', '_');
}

IconData _iconForField(String header) {
  switch (_headerToApiField(header)) {
    case 'time':
      return Icons.access_time_rounded;
    case 'event':
      return Icons.celebration_rounded;
    case 'address':
      return Icons.place_rounded;
    case 'observation':
      return Icons.sticky_note_2_rounded;
    case 'mission':
      return Icons.flag_rounded;
    default:
      return Icons.label_rounded;
  }
}

bool _isMissionField(String header) => _headerToApiField(header) == 'mission';
bool _isAddressField(String header) => _headerToApiField(header) == 'address';

Future<void> _openAddressOnMaps(BuildContext context, String address) async {
  final encoded = Uri.encodeComponent(address);
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=$encoded',
  );
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nao foi possivel abrir o Google Maps.')),
      );
    }
  } on MissingPluginException {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Plugin nao carregado. Feche o app e rode novamente com flutter run.',
        ),
      ),
    );
  }
}

class _FieldInput extends StatelessWidget {
  const _FieldInput({required this.header, required this.controller});
  final String header;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final isTime = _headerToApiField(header) == 'time';
    return TextField(
      controller: controller,
      readOnly: isTime,
      onTap: isTime
          ? () async {
              final now = TimeOfDay.now();
              final picked = await showTimePicker(
                context: context,
                initialTime: _parseTime(controller.text) ?? now,
              );
              if (picked != null) {
                final hh = picked.hour.toString().padLeft(2, '0');
                final mm = picked.minute.toString().padLeft(2, '0');
                controller.text = '$hh:$mm';
              }
            }
          : null,
      decoration: InputDecoration(
        labelText: header,
        prefixIcon: Icon(_iconForField(header)),
      ),
    );
  }
}

TimeOfDay? _parseTime(String value) {
  final parts = value.split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

String _titleize(String value) {
  if (value.isEmpty) return value;
  final fixed = value.replaceAll('_', ' ');
  return '${fixed[0].toUpperCase()}${fixed.substring(1)}';
}

String _compactDayLabel(String day) {
  final parts = day.split('-');
  if (parts.isEmpty) return day;
  return parts.first.trim();
}
