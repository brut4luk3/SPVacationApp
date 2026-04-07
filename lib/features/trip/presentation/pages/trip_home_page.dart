import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sp_vacation_app/features/trip/domain/models/activity.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_plan.dart';
import 'package:sp_vacation_app/features/trip/presentation/controllers/trip_controller.dart';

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
            (activity) => _ActivityCard(plan: dayPlan, activity: activity),
          ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.plan, required this.activity});
  final DayPlan plan;
  final ActivityItem activity;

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

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Atividade #${activity.id} 🎯',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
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
                      child: Text(
                        '${row.key}:',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(child: Text(row.value.isEmpty ? '—' : row.value)),
                  ],
                ),
              ),
            ),
          ],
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
  final controller = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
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
              onPressed: () async {
                final day = controller.text.trim();
                if (day.isEmpty) return;
                await ref.read(tripActionsProvider).createDay(day);
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('Criar dia'),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _showAddActivitySheet(
  BuildContext context,
  WidgetRef ref,
  DayPlan dayPlan,
) async {
  final controllers = <String, TextEditingController>{};
  final headers = dayPlan.headers.isNotEmpty
      ? dayPlan.headers
      : ['Horário', 'Evento', 'Endereço', 'Observação', 'Missão'];
  for (final header in headers) {
    controllers[header] = TextEditingController();
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...headers.map(
              (header) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: controllers[header],
                  decoration: InputDecoration(
                    labelText: header,
                    prefixIcon: const Icon(Icons.notes_rounded),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                final payload = <String, String>{};
                controllers.forEach((header, controller) {
                  final key = _headerToApiField(header);
                  payload[key] = controller.text.trim();
                });
                await ref
                    .read(tripActionsProvider)
                    .addActivity(day: dayPlan.day, fields: payload);
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.save_rounded),
              label: const Text('Adicionar atividade'),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _showMissionSheet(
  BuildContext context,
  WidgetRef ref,
  DayPlan dayPlan,
) async {
  if (dayPlan.activities.isEmpty) return;
  String selectedEvent =
      dayPlan.activities.first.fields['event'] ??
      dayPlan.activities.first.fields['Evento'] ??
      '';
  final missionController = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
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
                      child: Text(label.isEmpty ? 'Evento sem nome' : label),
                    );
                  })
                  .toSet()
                  .toList(),
              onChanged: (value) => selectedEvent = value ?? '',
              decoration: const InputDecoration(
                labelText: 'Evento',
                prefixIcon: Icon(Icons.celebration_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: missionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Missão',
                prefixIcon: Icon(Icons.flag_rounded),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                if (selectedEvent.isEmpty) return;
                await ref
                    .read(tripActionsProvider)
                    .updateMission(
                      day: dayPlan.day,
                      event: selectedEvent,
                      mission: missionController.text.trim(),
                    );
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.done_all_rounded),
              label: const Text('Salvar missão'),
            ),
          ],
        ),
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
