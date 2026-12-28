import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/teacher_code.dart';
import '../../../../shared/models/teacher_model.dart';
import '../providers/teacher_providers.dart';
import '../../../../shared/widgets/offline_banner.dart';
import '../../../../core/utils/friendly_error.dart';

class TeacherDetailScreen extends ConsumerStatefulWidget {
  final String teacherId;

  const TeacherDetailScreen({
    super.key,
    required this.teacherId,
  });

  @override
  ConsumerState<TeacherDetailScreen> createState() =>
      _TeacherDetailScreenState();
}

class _TeacherDetailScreenState extends ConsumerState<TeacherDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _salaryController = TextEditingController();

  List<Map<String, String>> _localAssignments = [];
  bool _isSavingSalary = false;
  bool _isSavingAssignments = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _updateSalary() async {
    if (!guardOnline(context, ref)) return;
    final newSalary = double.tryParse(_salaryController.text.trim());
    if (newSalary == null) return;

    setState(() => _isSavingSalary = true);
    try {
      await ref.read(teacherRepositoryProvider).updateTeacherSalary(
            teacherId: widget.teacherId,
            monthlySalary: newSalary,
          );
      ref.invalidate(teacherDetailProvider(widget.teacherId));
      ref.invalidate(teacherListProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Monthly salary updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating salary: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingSalary = false);
    }
  }

  Future<void> _toggleStatus(bool currentStatus) async {
    if (!guardOnline(context, ref)) return;
    try {
      await ref.read(teacherRepositoryProvider).toggleTeacherStatus(
            teacherId: widget.teacherId,
            isActive: !currentStatus,
          );
      ref.invalidate(teacherDetailProvider(widget.teacherId));
      ref.invalidate(teacherListProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Teacher status updated to ${!currentStatus ? "Active" : "Inactive"}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating status: ${friendlyError(e)}')),
        );
      }
    }
  }

  bool _hasClass(String board, String standard) => _localAssignments
      .any((a) => a['board'] == board && a['standard'] == standard);

  /// Adds every board + standard (e.g. for the owner's own teaching profile).
  void _addAllClasses() {
    setState(() {
      for (final b in AppConstants.boards) {
        for (final s in AppConstants.standards) {
          if (!_hasClass(b, s)) {
            _localAssignments.add({'board': b, 'standard': s});
          }
        }
      }
    });
  }

  void _showAddAssignmentDialog() {
    String selectedBoard = 'SSC';
    String selectedStandard = '10th';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign a Class'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The teacher gets the whole class (all subjects) for this '
              'academic year: attendance, homework, classwork and timetable.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedBoard,
              decoration: const InputDecoration(labelText: 'Board'),
              items: const [
                DropdownMenuItem(value: 'SSC', child: Text('SSC')),
                DropdownMenuItem(value: 'CBSE', child: Text('CBSE')),
              ],
              onChanged: (val) {
                if (val != null) selectedBoard = val;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedStandard,
              decoration: const InputDecoration(labelText: 'Standard'),
              items: const [
                DropdownMenuItem(value: '1st', child: Text('1st Std')),
                DropdownMenuItem(value: '2nd', child: Text('2nd Std')),
                DropdownMenuItem(value: '3rd', child: Text('3rd Std')),
                DropdownMenuItem(value: '4th', child: Text('4th Std')),
                DropdownMenuItem(value: '5th', child: Text('5th Std')),
                DropdownMenuItem(value: '6th', child: Text('6th Std')),
                DropdownMenuItem(value: '7th', child: Text('7th Std')),
                DropdownMenuItem(value: '8th', child: Text('8th Std')),
                DropdownMenuItem(value: '9th', child: Text('9th Std')),
                DropdownMenuItem(value: '10th', child: Text('10th Std')),
              ],
              onChanged: (val) {
                if (val != null) selectedStandard = val;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _addAllClasses();
            },
            child: const Text('All classes'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_hasClass(selectedBoard, selectedStandard)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('This class is already assigned.')),
                );
              } else {
                setState(() {
                  _localAssignments.add({
                    'board': selectedBoard,
                    'standard': selectedStandard,
                  });
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAssignments() async {
    if (!guardOnline(context, ref)) return;
    setState(() => _isSavingAssignments = true);
    try {
      await ref.read(teacherRepositoryProvider).saveTeacherAssignments(
            teacherId: widget.teacherId,
            assignments: _localAssignments,
          );
      ref.invalidate(teacherAssignmentsProvider(widget.teacherId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Class assignments saved successfully!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving assignments: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingAssignments = false);
    }
  }

  /// The admin gives the teacher a new 6-digit access code. The code is the
  /// teacher's login password, so this also replaces a forgotten password.
  Future<void> _resetAccessCode(TeacherModel teacher) async {
    if (!guardOnline(context, ref)) return;
    final controller = TextEditingController(
      text: TeacherCode.generate(),
    );
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset login access code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The teacher logs in with their mobile number or email and this 6-digit code. Share the new code with them.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'New access code (6 digits)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final problem = TeacherCode.validate(controller.text);
              if (problem == null) {
                Navigator.pop(ctx, controller.text.trim());
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(problem)),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return;
    try {
      await ref
          .read(teacherRepositoryProvider)
          .resetAccessCode(teacher.id, code);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Access code updated'),
          content: Text(
            "New login access code for ${teacher.fullName}: $code\n\nShare it with the teacher now. It is not shown again.",
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update the access code: ${friendlyError(e)}')),
      );
    }
  }

  Future<void> _deleteTeacher() async {
    if (!guardOnline(context, ref)) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Teacher Profile'),
        content: const Text(
          'Are you sure you want to permanently delete this teacher account from the database? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref
            .read(teacherRepositoryProvider)
            .deleteTeacher(widget.teacherId);
        ref.invalidate(teacherListProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Teacher deleted from database successfully'),
            ),
          );
          context.pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete teacher: ${friendlyError(e)}')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final teacherAsync = ref.watch(teacherDetailProvider(widget.teacherId));
    final assignmentsAsync =
        ref.watch(teacherAssignmentsProvider(widget.teacherId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Profile'),
        actions: [
          IconButton(
            tooltip: 'Delete Teacher',
            icon: const Icon(
              Icons.delete_forever_rounded,
              color: Colors.redAccent,
            ),
            onPressed: _deleteTeacher,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.person), text: 'Profile'),
            Tab(icon: Icon(Icons.class_), text: 'Assigned Classes'),
          ],
        ),
      ),
      body: teacherAsync.when(
        data: (teacher) {
          if (teacher == null) {
            return const Center(child: Text('Teacher profile not found'));
          }

          if (_salaryController.text.isEmpty) {
            _salaryController.text = teacher.monthlySalary.toStringAsFixed(0);
          }

          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Profile & Salary
              _buildProfileTab(context, teacher),

              // Tab 2: Class Assignments
              _buildAssignmentsTab(context, assignmentsAsync),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildProfileTab(BuildContext context, TeacherModel teacher) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // Header Card
          Card(
            elevation: 3,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    child: Text(
                      teacher.fullName.isNotEmpty
                          ? teacher.fullName[0].toUpperCase()
                          : 'T',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: context.headingColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    teacher.fullName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Teacher ID: ${teacher.teacherId}',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Account Status: ',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Switch(
                        value: teacher.isActive,
                        activeThumbColor: Colors.green,
                        onChanged: (val) => _toggleStatus(teacher.isActive),
                      ),
                      Text(
                        teacher.isActive ? 'Active' : 'Inactive',
                        style: TextStyle(
                          color: teacher.isActive ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Details Card
          Card(
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personal & Employment Info',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.headingColor,
                    ),
                  ),
                  const Divider(),
                  if (teacher.email != null)
                    _buildDetailRow('Email', teacher.email!),
                  if (teacher.gender != null)
                    _buildDetailRow('Gender', teacher.gender!),
                  if (teacher.joiningDate != null)
                    _buildDetailRow('Joining Date', teacher.joiningDate!),
                  _buildDetailRow(
                    'Created At',
                    teacher.createdAt.split('T').first,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Salary Card
          Card(
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Monthly Salary Structure',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.headingColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _salaryController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Monthly Salary (₹)',
                            prefixIcon: Icon(Icons.currency_rupee),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                        onPressed: _isSavingSalary ? null : _updateSalary,
                        child: _isSavingSalary
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Update'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_reset_rounded),
              title: const Text('Reset login access code'),
              subtitle: const Text(
                "The 6-digit code is the teacher's login password",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _resetAccessCode(teacher),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentsTab(
    BuildContext context,
    AsyncValue<List<TeacherAssignmentModel>> assignmentsAsync,
  ) {
    return assignmentsAsync.when(
      data: (remoteAssignments) {
        if (_localAssignments.isEmpty && remoteAssignments.isNotEmpty) {
          final seen = <String>{};
          _localAssignments = [
            for (final a in remoteAssignments)
              if (seen.add('${a.board}|${a.standard}'))
                {'board': a.board, 'standard': a.standard},
          ];
        }

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Assigned Classes',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                    ),
                    onPressed: _showAddAssignmentDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Class'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _localAssignments.isEmpty
                    ? const Center(
                        child: Text(
                          'No classes assigned yet.\nTap "+ Add Class" to give this teacher a whole class (all subjects).',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _localAssignments.length,
                        itemBuilder: (ctx, idx) {
                          final a = _localAssignments[idx];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    AppColors.primary.withValues(alpha: 0.1),
                                child: FittedBox(
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Text(
                                      a['board'] ?? 'S',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: context.headingColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              title: Text(
                                '${a['board']} • Standard ${a['standard']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: const Text('All subjects • this academic year'),
                              trailing: IconButton(
                                tooltip: 'Delete assignment',
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _localAssignments.removeAt(idx);
                                  });
                                },
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: _isSavingAssignments ? null : _saveAssignments,
                  child: _isSavingAssignments
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'SAVE CLASS ASSIGNMENTS',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text('Error: $err')),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
