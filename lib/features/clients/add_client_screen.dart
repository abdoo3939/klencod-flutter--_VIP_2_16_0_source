import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../../core/services/notification_service.dart';

class AddClientScreen extends StatefulWidget {
  const AddClientScreen({super.key, this.editingClient});

  final Client? editingClient;

  @override
  State<AddClientScreen> createState() => _AddClientScreenState();
}

class _AddClientScreenState extends State<AddClientScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _ledgerController = TextEditingController();
  final TextEditingController _pageController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _deliveryDate = DateTime.now();
  SalaryType _salaryType = SalaryType.government;
  int? _salaryDay = 27;
  bool _saving = false;

  int? _normalizeSalaryDayForType(SalaryType type, int? day) {
    if (type == SalaryType.government) {
      if (day == 27 || day == 30) return day;
      return 27;
    }
    if (type == SalaryType.privateSector || type == SalaryType.other) {
      if (day != null && day >= 1 && day <= 28) return day;
      return null;
    }
    return type.defaultDay;
  }

  @override
  void initState() {
    super.initState();
    final Client? client = widget.editingClient;
    if (client != null) {
      _ledgerController.text = client.ledgerNumber;
      _pageController.text = client.pageNumber;
      _nameController.text = client.name;
      _phoneController.text = client.phone;
      _startDate = client.debtStartDate;
      _deliveryDate = client.deliveryDate;
      _salaryType = client.salaryType;
      _salaryDay = _normalizeSalaryDayForType(
        client.salaryType,
        client.salaryDay,
      );
    } else {
      _salaryDay = _normalizeSalaryDayForType(_salaryType, _salaryDay);
      _deliveryDate = _calculateDeliveryDate(
        _startDate,
        _salaryType,
        _salaryDay,
      );
    }
  }

  @override
  void dispose() {
    _ledgerController.dispose();
    _pageController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  DateTime _calculateDeliveryDate(
    DateTime base,
    SalaryType type,
    int? manualDay,
  ) {
    return saudiSalaryDueDateFrom(
      from: base,
      salaryType: type,
      salaryDay: manualDay,
    );
  }

  Future<void> _pickDate({required bool start}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: start ? _startDate : _deliveryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (BuildContext context, Widget? child) {
        return child ?? const SizedBox.shrink();
      },
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
        _deliveryDate = _calculateDeliveryDate(
          _startDate,
          _salaryType,
          _salaryDay,
        );
      } else {
        _deliveryDate = picked;
      }
    });
  }

  Future<void> _save() async {
    final bool valid = _formKey.currentState?.validate() ?? false;
    if (!valid || _saving) return;
    setState(() => _saving = true);

    final DebtStore store = context.read<DebtStore>();
    final Client client = Client(
      id:
          widget.editingClient?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      ledgerNumber: _ledgerController.text.trim(),
      pageNumber: _pageController.text.trim(),
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      debtStartDate: _startDate,
      salaryType: _salaryType,
      salaryDay: _salaryDay,
      deliveryDate: _deliveryDate,
      debts: widget.editingClient?.debts ?? <DebtEntry>[],
    );

    await store.upsertClient(client);

    if (_descController.text.trim().isNotEmpty &&
        _amountController.text.trim().isNotEmpty) {
      final DebtEntry debt = DebtEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        description: _descController.text.trim(),
        amount: double.tryParse(_amountController.text.trim()) ?? 0,
        createdAt: DateTime.now(),
        dueDate: _deliveryDate,
      );
      await store.addDebt(client.id, debt);
      await NotificationService.instance.scheduleDebtReminder(
        debtId: debt.id,
        clientName: client.name,
        dueDate: debt.dueDate,
        amount: debt.amount,
      );
    }

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: <Widget>[
            Icon(Icons.check_circle_rounded, color: Colors.white),
            SizedBox(width: 8),
            Text('تم حفظ العميل بنجاح'),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: AppTheme.emerald,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final DateFormat fmt = DateFormat('yyyy/MM/dd');
    final bool isEditing = widget.editingClient != null;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_forward_ios_rounded, color: scheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEditing ? 'تعديل العميل' : 'إضافة عميل جديد',
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildSectionTitle(
                'البيانات الأساسية',
                Icons.person_rounded,
                AppTheme.indigo,
              ),
              const SizedBox(height: 10),
              _buildInputField(
                controller: _nameController,
                label: 'اسم العميل',
                icon: Icons.person_outline_rounded,
                validator: (String? value) {
                  if ((value ?? '').trim().isEmpty) return 'هذا الحقل مطلوب';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              _buildInputField(
                controller: _phoneController,
                label: 'رقم الجوال',
                icon: Icons.phone_android_rounded,
                keyboardType: TextInputType.phone,
                validator: (String? value) {
                  if ((value ?? '').trim().isEmpty) return 'هذا الحقل مطلوب';
                  if ((value ?? '').trim().length < 9) {
                    return 'رقم الجوال غير صالح';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _buildInputField(
                      controller: _ledgerController,
                      label: 'رقم الدفتر',
                      icon: Icons.menu_book_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInputField(
                      controller: _pageController,
                      label: 'رقم الصفحة',
                      icon: Icons.description_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              _buildSectionTitle(
                'معلومات الراتب',
                Icons.account_balance_wallet_rounded,
                AppTheme.royalBlue,
              ),
              const SizedBox(height: 10),
              _buildDateField(
                label: 'تاريخ بداية الدين',
                value: fmt.format(_startDate),
                icon: Icons.calendar_today_rounded,
                onTap: () => _pickDate(start: true),
              ),
              const SizedBox(height: 10),
              _buildSalaryTypeDropdown(),
              const SizedBox(height: 10),
              if (_salaryType == SalaryType.government) ...<Widget>[
                _buildSalaryDayDropdown(),
                const SizedBox(height: 10),
              ],
              if (_salaryType.needsManualDay) ...<Widget>[
                _buildManualDayDropdown(),
                const SizedBox(height: 10),
              ],
              _buildDateField(
                label: 'تاريخ التسليم',
                value: fmt.format(_deliveryDate),
                icon: Icons.event_available_rounded,
                onTap: () => _pickDate(start: false),
              ),
              const SizedBox(height: 28),
              _buildSectionTitle(
                'إضافة دين أولي',
                Icons.add_card_rounded,
                AppTheme.gold,
              ),
              const SizedBox(height: 10),
              _buildInputField(
                controller: _descController,
                label: 'وصف الدين (اختياري)',
                icon: Icons.notes_rounded,
                isRequired: false,
              ),
              const SizedBox(height: 10),
              _buildInputField(
                controller: _amountController,
                label: 'المبلغ (اختياري)',
                icon: Icons.payments_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                isRequired: false,
              ),
              const SizedBox(height: 32),
              _buildSaveButton(isEditing),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color, color.withValues(alpha: 0.7)],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool isRequired = true,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Container(
            padding: const EdgeInsets.all(14),
            child: ShaderMask(
              shaderCallback: (Rect bounds) =>
                  gradients.primary.createShader(bounds),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: scheme.primary, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: scheme.error, width: 2),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: scheme.error, width: 2),
          ),
          errorStyle: TextStyle(color: scheme.error),
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildDateField({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.secondary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.edit_calendar_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _buildSalaryTypeDropdown() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<SalaryType>(
          value: _salaryType,
          isExpanded: true,
          dropdownColor: scheme.surfaceContainerHighest,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: scheme.onSurfaceVariant,
          ),
          items: SalaryType.values
              .map(
                (SalaryType type) => DropdownMenuItem<SalaryType>(
                  value: type,
                  child: Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.modernGreen.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          color: AppTheme.modernGreen,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        type.labelAr,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (SalaryType? value) {
            if (value == null) return;
            setState(() {
              _salaryType = value;
              _salaryDay = _normalizeSalaryDayForType(_salaryType, _salaryDay);
              _deliveryDate = _calculateDeliveryDate(
                _startDate,
                _salaryType,
                _salaryDay,
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildSalaryDayDropdown() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int? dropdownValue = (_salaryDay == 27 || _salaryDay == 30)
        ? _salaryDay
        : 27;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: dropdownValue,
          isExpanded: true,
          dropdownColor: scheme.surfaceContainerHighest,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: scheme.onSurfaceVariant,
          ),
          items: <DropdownMenuItem<int>>[
            DropdownMenuItem<int>(
              value: 27,
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.warningOrange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.event_repeat_rounded,
                      color: AppTheme.warningOrange,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'يوم 27',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            DropdownMenuItem<int>(
              value: 30,
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.warningOrange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.event_repeat_rounded,
                      color: AppTheme.warningOrange,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'يوم 30',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          onChanged: (int? value) {
            setState(() {
              _salaryDay = value;
              _deliveryDate = _calculateDeliveryDate(
                _startDate,
                _salaryType,
                _salaryDay,
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildManualDayDropdown() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int? dropdownValue =
        (_salaryDay != null && _salaryDay! >= 1 && _salaryDay! <= 28)
        ? _salaryDay
        : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: dropdownValue,
          isExpanded: true,
          dropdownColor: scheme.surfaceContainerHighest,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: scheme.onSurfaceVariant,
          ),
          hint: Text(
            'اختر يوم نزول الراتب',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          items: List<DropdownMenuItem<int>>.generate(
            28,
            (int i) => DropdownMenuItem<int>(
              value: i + 1,
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.danger.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.calendar_month_rounded,
                      color: AppTheme.danger,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'يوم ${i + 1}',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          onChanged: (int? value) {
            setState(() {
              _salaryDay = value;
              _deliveryDate = _calculateDeliveryDate(
                _startDate,
                _salaryType,
                _salaryDay,
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildSaveButton(bool isEditing) {
    final AppGradients gradients = context.appGradients;

    return GestureDetector(
      onTap: _saving ? null : _save,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          gradient: gradients.primary,
          borderRadius: BorderRadius.circular(20),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: gradients.primary.colors.first.withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 6),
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
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      isEditing ? Icons.update_rounded : Icons.save_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isEditing ? 'تحديث البيانات' : 'حفظ العميل',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
