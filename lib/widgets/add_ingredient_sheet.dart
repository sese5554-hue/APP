import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/ingredient.dart';
import '../screens/barcode_scanner_screen.dart';
import '../services/api_service.dart';

const _storageLabels = <String, String>{
  'FRIDGE': '냉장',
  'FREEZER': '냉동',
  'ROOM': '실온',
};

class AddIngredientSheet extends StatefulWidget {
  const AddIngredientSheet({
    super.key,
    required this.initialStorageType,
    this.initialIngredient,
  });

  final String initialStorageType;
  final Ingredient? initialIngredient;

  @override
  State<AddIngredientSheet> createState() => _AddIngredientSheetState();
}

class _AddIngredientSheetState extends State<AddIngredientSheet> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  late String _storageType;
  late DateTime _expireDate;
  bool _isSaving = false;
  bool _isLookingUpBarcode = false;

  bool get _isCreating => widget.initialIngredient == null;

  @override
  void initState() {
    super.initState();

    final ingredient = widget.initialIngredient;
    _storageType = ingredient?.storageType ?? widget.initialStorageType;
    _expireDate =
        ingredient?.expireDate ?? DateTime.now().add(const Duration(days: 7));
    if (ingredient != null) {
      _nameController.text = ingredient.name;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _pickExpireDate() async {
    final today = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _expireDate,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 10),
      locale: const Locale('ko', 'KR'),
    );

    if (pickedDate != null && mounted) {
      setState(() => _expireDate = pickedDate);
    }
  }

  Future<void> _scanBarcode() async {
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (!mounted || barcode == null) return;

    setState(() => _isLookingUpBarcode = true);
    try {
      final productName =
          await ApiService.instance.findProductNameByBarcode(barcode);
      if (!mounted) return;

      if (productName == null) {
        _showMessage('상품을 찾지 못했어요. 이름을 직접 입력해 주세요.');
        _nameFocus.requestFocus();
        return;
      }

      _nameController.value = TextEditingValue(
        text: productName,
        selection: TextSelection.collapsed(offset: productName.length),
      );
      _nameFocus.requestFocus();
      _showMessage('상품명을 불러왔어요. 포장지의 유통기한을 확인해 주세요.');
    } catch (_) {
      if (!mounted) return;
      _showMessage('상품 정보를 불러오지 못했어요. 이름을 직접 입력해 주세요.');
      _nameFocus.requestFocus();
    } finally {
      if (mounted) setState(() => _isLookingUpBarcode = false);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage('식재료 이름을 입력해주세요');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final ingredient = widget.initialIngredient;
      final savedIngredient = ingredient == null
          ? await ApiService.instance.addIngredient(
              name: name,
              storageType: _storageType,
              expireDate: _expireDate,
            )
          : await ApiService.instance.updateIngredient(
              id: ingredient.id,
              name: name,
              storageType: _storageType,
              expireDate: _expireDate,
            );

      if (mounted) Navigator.pop(context, savedIngredient);
    } catch (error) {
      if (mounted) _showMessage('등록에 실패했어요: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 20),
              Text(
                _isCreating ? '식재료 등록' : '식재료 수정',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 18),
              if (_isCreating) ...[
                _BarcodeLookupButton(
                  isLoading: _isLookingUpBarcode,
                  onPressed: _scanBarcode,
                ),
                const SizedBox(height: 10),
              ],
              _IngredientNameField(
                controller: _nameController,
                focusNode: _nameFocus,
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 18),
              _StorageTypePicker(
                selectedType: _storageType,
                onChanged: (value) => setState(() => _storageType = value),
              ),
              const SizedBox(height: 8),
              const Text(
                '바코드는 상품명만 가져와요. 유통기한은 포장지에서 확인해 주세요.',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
              const SizedBox(height: 10),
              _ExpireDateButton(
                expireDate: _expireDate,
                onPressed: _pickExpireDate,
              ),
              const SizedBox(height: 18),
              _SaveButton(
                label: _isCreating ? '등록하기' : '수정하기',
                isSaving: _isSaving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class _BarcodeLookupButton extends StatelessWidget {
  const _BarcodeLookupButton({
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: isLoading ? null : onPressed,
      icon: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.qr_code_scanner),
      label: Text(isLoading ? '상품 정보 확인 중…' : '바코드로 상품명 입력'),
    );
  }
}

class _IngredientNameField extends StatelessWidget {
  const _IngredientNameField({
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.done,
      onSubmitted: onSubmitted,
      decoration: const InputDecoration(
        labelText: '식재료명',
        hintText: '예: 계란',
        border: OutlineInputBorder(),
      ),
    );
  }
}

class _StorageTypePicker extends StatelessWidget {
  const _StorageTypePicker({
    required this.selectedType,
    required this.onChanged,
  });

  final String selectedType;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('보관 장소', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _storageLabels.entries.map((entry) {
            return ChoiceChip(
              label: Text(entry.value),
              selected: selectedType == entry.key,
              onSelected: (selected) {
                if (selected) onChanged(entry.key);
              },
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _ExpireDateButton extends StatelessWidget {
  const _ExpireDateButton({
    required this.expireDate,
    required this.onPressed,
  });

  final DateTime expireDate;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.calendar_month),
      label: Text('유통기한  ${DateFormat('yyyy-MM-dd').format(expireDate)}'),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.label,
    required this.isSaving,
    required this.onPressed,
  });

  final String label;
  final bool isSaving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isSaving ? null : onPressed,
      child: isSaving
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}
