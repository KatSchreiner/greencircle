import 'package:material_ui/material_ui.dart';
import 'package:greencircle/features/settings/screens/permissions_screen.dart';
import 'package:greencircle/core/theme/app_colors.dart';

enum UserRole { child, adult }

class RoleAndNameScreen extends StatefulWidget {
  const RoleAndNameScreen({super.key});

  @override
  State<RoleAndNameScreen> createState() => _RoleAndNameScreenState();
}

class _RoleAndNameScreenState extends State<RoleAndNameScreen> {
  UserRole? _selectedRole;
  final _nameController = TextEditingController();

  bool get _canContinue =>
      _selectedRole != null && _nameController.text.trim().isNotEmpty;

  void _onContinue() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PermissionsScreen()),
    );
  }

  void _onRoleSelected(UserRole role) {
    setState(() {
      _selectedRole = role;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          color: AppColors.primaryText,
          onPressed: () => Navigator.pop(context),
        ),
      ),

      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Кто пользуется приложением?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'это повлияет на доступные функции',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.darkGray,
                  ),
                ),

                const SizedBox(height: 32),

                Row(
                  children: [
                    Expanded(child: _buildRoleTile(UserRole.child)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildRoleTile(UserRole.adult)),
                  ],
                ),

                const SizedBox(height: 24),

                TextField(
                  controller: _nameController,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.words,
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (_canContinue) _onContinue();
                  },
                  decoration: InputDecoration(
                    labelText: 'Как тебя зовут?',
                    hintText: 'Например, Миша или Анна',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide:
                      const BorderSide(color: AppColors.mint, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 16,
                    ),
                  ),
                ),

                const Spacer(),

                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _canContinue
                        ? AppColors.primaryText
                        : AppColors.lightGray,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _canContinue ? _onContinue : null,
                  child: Text(
                    'Продолжить',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: _canContinue ? Colors.white : Colors.grey.shade500,
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleTile(UserRole role) {
    final isSelected = _selectedRole == role;

    return Semantics(
      button: true,
      selected: isSelected,
      label: role == UserRole.child ? 'Ребёнок' : 'Взрослый',
      child: GestureDetector(
        onTap: () {
          FocusScope.of(context).unfocus();
          _onRoleSelected(role);
        },
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.mint : AppColors.lightGray,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppColors.mint : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                role == UserRole.child ? Icons.child_care : Icons.person,
                size: 36,
                color: isSelected ? Colors.white : AppColors.primaryText,
              ),
              const SizedBox(height: 12),
              Text(
                role == UserRole.child ? 'Ребёнок' : 'Взрослый',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}