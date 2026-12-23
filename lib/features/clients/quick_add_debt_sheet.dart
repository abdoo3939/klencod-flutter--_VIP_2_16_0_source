import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../../core/services/notification_service.dart';
import 'add_client_screen.dart';

class QuickAddDebtSheet extends StatefulWidget {
  const QuickAddDebtSheet({super.key});

  @override
  State<QuickAddDebtSheet> createState() => _QuickAddDebtSheetState();
}

class _QuickAddDebtSheetState extends State<QuickAddDebtSheet> {
  String? _selectedClientId;
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  DateTime _dueDate = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Client? _findSelectedClient(DebtStore store) {
    final String? clientId = _selectedClientId;
    if (clientId == null) return null;
    for (final Client client in store.clients) {
      if (client.id == clientId) return client;
    }
    return null;
  }

  Future<void> _openAddClientScreen() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AddClientScreen()));
    if (!mounted) return;

    final DebtStore store = context.read<DebtStore>();
    if (store.clients.isNotEmpty && _selectedClientId == null) {
      setState(() => _selectedClientId = store.clients.last.id);
    }
  }

  Future<void> _pickDueDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() => _dueDate = picked);
  }

  void _onClientChanged(String? clientId, DebtStore store) {
    setState(() {
      _selectedClientId = clientId;
    });
  }

  Future<void> _save() async {
    final DebtStore store = context.read<DebtStore>();
    final Client? client = _findSelectedClient(store);
    final String description = _descController.text.trim();
    final double? amount = double.tryParse(_amountController.text.trim());

    if (client == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('يرجى اختيار عميل'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }

    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('يرجى إدخال وصف الدين'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }

    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('يرجى إدخال مبلغ صحيح'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    HapticFeedback.mediumImpact();

    final DebtEntry debt = DebtEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      description: description,
      amount: amount,
      createdAt: DateTime.now(),
      dueDate: _dueDate,
    );

    await store.addDebt(client.id, debt);
    await NotificationService.instance.scheduleDebtReminder(
      debtId: debt.id,
      clientName: client.name,
      dueDate: debt.dueDate,
      amount: debt.amount,
    );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: <Widget>[
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Text('تم إضافة دين للعميل ${client.name}'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: AppTheme.modernGreen,
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_selectedClientId != null) return;

    final DebtStore store = context.read<DebtStore>();
    if (store.clients.isEmpty) return;

    final Client firstClient = store.clients.first;
    _selectedClientId = firstClient.id;
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final DateFormat dateFormat = DateFormat('yyyy/MM/dd');
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double keyboardInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, keyboardInset + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.textSecondary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.add_card_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'إضافة دين لعميل مسجل',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: AppTheme.highContrastBlack,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _openAddClientScreen,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: AppTheme.clientsGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.add_rounded, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'اضغط + لتسجيل عميل جديد',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              if (store.clients.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.warningOrange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'لا يوجد عملاء مسجلون. اضف عميل جديد من زر +.',
                    style: TextStyle(
                      color: AppTheme.highContrastBlack,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (store.clients.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.lightBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.textSecondary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedClientId,
                      isExpanded: true,
                      hint: const Row(
                        children: <Widget>[
                          Icon(
                            Icons.person_outline_rounded,
                            color: AppTheme.textSecondary,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'اختر العميل',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppTheme.textSecondary,
                      ),
                      items: store.clients
                          .map(
                            (Client client) => DropdownMenuItem<String>(
                              value: client.id,
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      gradient: AppTheme.clientsGradient
                                          .scaleAlpha(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      client.name.isEmpty
                                          ? '?'
                                          : client.name.characters.first,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        foreground: Paint()
                                          ..shader = AppTheme.clientsGradient
                                              .createShader(
                                                const Rect.fromLTWH(
                                                  0,
                                                  0,
                                                  24,
                                                  24,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      client.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? value) =>
                          _onClientChanged(value, store),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              _QuickAddTextField(
                controller: _descController,
                label: 'وصف الدين',
                icon: Icons.notes_rounded,
                color: AppTheme.royalBlue,
              ),
              const SizedBox(height: 10),
              _QuickAddTextField(
                controller: _amountController,
                label: 'المبلغ',
                icon: Icons.payments_outlined,
                color: AppTheme.modernGreen,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _pickDueDate,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.lightBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.textSecondary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.event_rounded,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'تاريخ التسليم',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateFormat.format(_dueDate),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.highContrastBlack,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.edit_calendar_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _saving || store.clients.isEmpty ? null : _save,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppTheme.royalBlue.withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: _saving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(Icons.save_rounded, color: Colors.white),
                              SizedBox(width: 8),
                              Text(
                                'حفظ الدين',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAddTextField extends StatefulWidget {
  const _QuickAddTextField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.color,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final Color color;
  final TextInputType? keyboardType;

  @override
  State<_QuickAddTextField> createState() => _QuickAddTextFieldState();
}

class _QuickAddTextFieldState extends State<_QuickAddTextField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: _focused
            ? <BoxShadow>[
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : <BoxShadow>[],
      ),
      child: Focus(
        onFocusChange: (bool focused) => setState(() => _focused = focused),
        child: TextField(
          controller: widget.controller,
          keyboardType: widget.keyboardType,
          decoration: InputDecoration(
            labelText: widget.label,
            labelStyle: TextStyle(
              color: _focused ? widget.color : AppTheme.textSecondary,
            ),
            prefixIcon: Container(
              padding: const EdgeInsets.all(14),
              child: Icon(
                widget.icon,
                color: _focused ? widget.color : AppTheme.textSecondary,
                size: 22,
              ),
            ),
            filled: true,
            fillColor: _focused
                ? widget.color.withValues(alpha: 0.05)
                : AppTheme.lightBackground,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: _focused
                    ? widget.color
                    : AppTheme.textSecondary.withValues(alpha: 0.2),
                width: _focused ? 2 : 1,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppTheme.textSecondary.withValues(alpha: 0.2),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: widget.color, width: 2),
            ),
          ),
        ),
      ),
    );
  }
}

extension _GradientExtension on LinearGradient {
  LinearGradient scaleAlpha(double factor) {
    return LinearGradient(
      colors: colors.map((Color c) => c.withValues(alpha: factor)).toList(),
      begin: begin,
      end: end,
    );
  }
}
