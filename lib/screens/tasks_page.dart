import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final supabase = Supabase.instance.client;

  late final Stream<List<Map<String, dynamic>>> tasksStream = supabase
      .from('tasks')
      .stream(primaryKey: ['id'])
      .eq('user_id', supabase.auth.currentUser!.id)
      .order('created_at', ascending: false);

  void _afficherMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Exécute une opération sur la base et signale les erreurs éventuelles.
  Future<void> _executer(Future<void> Function() operation) async {
    try {
      await operation();
    } on PostgrestException catch (e) {
      _afficherMessage(e.message);
    } catch (e) {
      _afficherMessage('Une erreur inattendue est survenue');
    }
  }

  Future<void> _ajouterTache() async {
    final saisie = await showDialog<_SaisieTache>(
      context: context,
      builder: (context) => const _TaskDialog(),
    );

    if (saisie == null) return;

    await _executer(
      () => supabase.from('tasks').insert({
        'title': saisie.title,
        'description': saisie.description,
        'completed': false,
        'user_id': supabase.auth.currentUser!.id,
      }),
    );
  }

  Future<void> _modifierTache(int taskId, _SaisieTache actuelle) async {
    final saisie = await showDialog<_SaisieTache>(
      context: context,
      builder: (context) => _TaskDialog(initiale: actuelle),
    );

    if (saisie == null) return;

    await _executer(
      () => supabase.from('tasks').update({
        'title': saisie.title,
        'description': saisie.description,
      }).eq('id', taskId),
    );
  }

  Future<void> _basculerCompletion(int taskId, bool completed) {
    return _executer(
      () => supabase
          .from('tasks')
          .update({'completed': completed}).eq('id', taskId),
    );
  }

  Future<void> _supprimerTache(int taskId, String title) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la tâche ?'),
        content: Text('« $title » sera définitivement supprimée.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    await _executer(
      () => supabase.from('tasks').delete().eq('id', taskId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes tâches'),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: tasksStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Erreur de chargement des tâches'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final tasks = snapshot.data!;

          if (tasks.isEmpty) {
            return const Center(
              child: Text('Aucune tâche pour le moment'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];
              final taskId = task['id'] as int;
              final title = task['title'] as String;
              final description = task['description'] as String? ?? '';
              final completed = task['completed'] as bool;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Checkbox(
                    value: completed,
                    onChanged: (value) {
                      _basculerCompletion(taskId, value ?? false);
                    },
                  ),
                  title: Text(
                    title,
                    style: TextStyle(
                      decoration:
                          completed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: description.isEmpty ? null : Text(description),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Modifier',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _modifierTache(
                          taskId,
                          (title: title, description: description),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _supprimerTache(taskId, title),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter une tâche',
        onPressed: _ajouterTache,
        child: const Icon(Icons.add),
      ),
    );
  }
}

typedef _SaisieTache = ({String title, String description});

/// Formulaire utilisé pour ajouter une tâche ou modifier une tâche existante.
class _TaskDialog extends StatefulWidget {
  const _TaskDialog({this.initiale});

  final _SaisieTache? initiale;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController =
      TextEditingController(text: widget.initiale?.title);
  late final _descriptionController =
      TextEditingController(text: widget.initiale?.description);

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _valider() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(context, (
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final modification = widget.initiale != null;

    return AlertDialog(
      title: Text(modification ? 'Modifier la tâche' : 'Nouvelle tâche'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _titleController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Titre'),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Titre obligatoire'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description (facultative)',
              ),
              minLines: 2,
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _valider,
          child: Text(modification ? 'Enregistrer' : 'Ajouter'),
        ),
      ],
    );
  }
}
