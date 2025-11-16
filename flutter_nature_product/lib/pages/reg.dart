import 'package:flutter/material.dart';
import 'package:flutter_nature_product/pages/navLanding.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegPage extends StatefulWidget {
  const RegPage({super.key});

  @override
  State<RegPage> createState() => _RegPageState();
}

class _RegPageState extends State<RegPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _supabase = Supabase.instance.client;
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  Future<void> _signUp() async {
    if (_emailController.text.isEmpty || 
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty ||
        _fullNameController.text.isEmpty ||
        _phoneController.text.isEmpty) {
      _showError('Заполните все поля');
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Пароли не совпадают');
      return;
    }

    if (_passwordController.text.length < 6) {
      _showError('Пароль должен содержать минимум 6 символов');
      return;
    }

    try {
      setState(() {
        _isLoading = true;
      });

      print('=== STARTING REGISTRATION ===');

      // 1. Регистрация в аутентификации
      final authResponse = await _supabase.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      print('✅ Auth user created: ${authResponse.user?.id}');

      if (authResponse.user != null) {
        // 2. ВАЖНО: Сохраняем в таблицу profiles
        final profileData = {
          'id': authResponse.user!.id,
          'full_name': _fullNameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'role': 'buyer',
        };

        print('📝 Inserting profile data: $profileData');

        try {
          final insertResponse = await _supabase
              .from('profiles')
              .insert(profileData)
              .select();

          print('✅ Profile inserted successfully: $insertResponse');

          // 3. Автоматический вход
          final signInResponse = await _supabase.auth.signInWithPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

          print('✅ Auto login success: ${signInResponse.user?.id}');

          if (signInResponse.user != null && mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => NavlandingPage()),
              (route) => false,
            );
          }
        } catch (insertError) {
          print('❌ ERROR inserting profile: $insertError');
          
          // Если не удалось сохранить профиль, удаляем пользователя из auth
          await _supabase.auth.admin.deleteUser(authResponse.user!.id);
          
          _showError('Ошибка создания профиля. Попробуйте снова.');
        }
      }
    } on AuthException catch (error) {
      print('❌ Auth error: ${error.message}');
      _showError('Ошибка аутентификации: ${error.message}');
    } catch (error) {
      print('❌ General error: $error');
      _showError('Ошибка регистрации: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Регистрация'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: 20),
              
              TextField(
                controller: _fullNameController,
                decoration: InputDecoration(
                  labelText: 'Полное имя *',
                  prefixIcon: Icon(Icons.person, color: Color(0xFF8B4513)),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              SizedBox(height: 16),
              
              TextField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: 'Номер телефона *',
                  prefixIcon: Icon(Icons.phone, color: Color(0xFF8B4513)),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                keyboardType: TextInputType.phone,
              ),
              SizedBox(height: 16),
              
              TextField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email *',
                  prefixIcon: Icon(Icons.email, color: Color(0xFF8B4513)),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              SizedBox(height: 16),
              
              TextField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Пароль *',
                  prefixIcon: Icon(Icons.lock, color: Color(0xFF8B4513)),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility : Icons.visibility_off,
                      color: Color(0xFF8B4513),
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                obscureText: _obscurePassword,
              ),
              SizedBox(height: 16),
              
              TextField(
                controller: _confirmPasswordController,
                decoration: InputDecoration(
                  labelText: 'Подтвердите пароль *',
                  prefixIcon: Icon(Icons.lock_outline, color: Color(0xFF8B4513)),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword ? Icons.visibility : Icons.visibility_off,
                      color: Color(0xFF8B4513),
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureConfirmPassword = !_obscureConfirmPassword;
                      });
                    },
                  ),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                obscureText: _obscureConfirmPassword,
              ),
              SizedBox(height: 8),
              
              Text(
                '* - обязательные поля',
                style: TextStyle(
                  color: Color(0xFF8B4513),
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 24),
              
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _signUp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF27AE60),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Зарегистрироваться',
                          style: TextStyle(fontSize: 18),
                        ),
                ),
              ),
              SizedBox(height: 16),
              
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Уже есть аккаунт? ',
                      style: TextStyle(color: Color(0xFF8B4513)),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: Text(
                        'Войти',
                        style: TextStyle(
                          color: Color(0xFF27AE60),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}