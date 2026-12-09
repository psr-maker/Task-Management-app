import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/widgets/auth_page_frame.dart';
import 'package:staff_work_track/screen/authen/oto_verify.dart';
import 'package:staff_work_track/services/auth_service.dart';

import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';

class LoginSelection extends StatefulWidget {
  const LoginSelection({super.key});

  @override
  State<LoginSelection> createState() => _LoginSelectionState();
}

class _LoginSelectionState extends State<LoginSelection> {
  final emailController = TextEditingController();
  final List<TextEditingController> otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );

  final List<FocusNode> focusNodes = List.generate(6, (_) => FocusNode());

  final AuthService authService = AuthService();

  bool _isLoading = false;

  String? _topMessage;
  bool _isErrorMessage = true;
  bool _showTopMessage = false;

  String? emailRoleMessage;
  bool isCheckingRole = false;

  Future<void> _sendOtp() async {
    if (_isLoading) return; // ✅ HARD BLOCK

    if (emailController.text.trim().isEmpty) {
      _showMessage("Please enter email", isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      await authService.sendOtp(emailController.text.trim());

      _showMessage(
        "OTP sent to ${emailController.text.trim()}",
        isError: false,
      );

      // ✅ DO NOT reset loading before navigation
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => Otpverify(email: emailController.text.trim()),
        ),
      );
    } catch (e) {
      final errorMsg = e.toString().replaceAll("Exception:", "").trim();

      if (errorMsg.toLowerCase().contains("inactive")) {
        await showPendingAlert(
          context,
          "Your Email is not Approved Yet, Please Wait for Director approval",
        );
      } else {
        _showMessage(errorMsg, isError: true);
      }

      setState(() => _isLoading = false); // ✅ only reset on error
    }
  }

  void _showMessage(String message, {bool isError = true}) {
    setState(() {
      _topMessage = message;
      _isErrorMessage = isError;
      _showTopMessage = true;
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _showTopMessage = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = AppLayout.isDesktop(context);

    return Scaffold(
      backgroundColor: isDesktop
          ? const Color(0xFFF4F7F5)
          : const Color(0xFF2C6737),
      body: Stack(
        children: [
          AuthPageFrame(
            form: isDesktop
                ? _webLoginCard(440)
                : SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 24,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight - 48,
                            ),
                            child: Center(child: _buildLoginCard(context)),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          if (_topMessage != null)
            AnimatedPositioned(
              top: _showTopMessage ? 24 : -120,
              left: 16,
              right: 16,
              duration: const Duration(milliseconds: 300),
              child: Msgsnackbar(
                context,
                message: _topMessage!,
                isError: _isErrorMessage,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final bool isMobile = screenWidth < 600;
        final bool isDesktop = AppLayout.isDesktop(context);

        final double cardWidth = isMobile
            ? screenWidth
            : isDesktop
            ? 440
            : 480;

        if (isDesktop) {
          return _webLoginCard(cardWidth);
        }

        final double horizontalPadding = isMobile ? 18 : 24;
        final double verticalPadding = isMobile ? 22 : 28;

        return Container(
          width: cardWidth,
          constraints: const BoxConstraints(maxWidth: 500),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF1B4F2E),
            borderRadius: BorderRadius.circular(isMobile ? 18 : 24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "Welcome Back !",
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                "Login to your account",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: Color.fromARGB(255, 226, 224, 224),
                ),
              ),
              const SizedBox(height: 15),
              const Icon(Icons.person, size: 64, color: Colors.white),
              const SizedBox(height: 12),
              const Text(
                "Login",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 40),
              _loginFields(isWebStyle: false),
              const SizedBox(height: 50),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset("assets/flower.png", height: 15, width: 15),
                  const Text(
                    "  Poornasree Equipments",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color.fromARGB(255, 245, 243, 243),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _webLoginCard(double cardWidth) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(20 * (1 - value), 0),
            child: child,
          ),
        );
      },
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.fromLTRB(36, 40, 36, 36),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE6EBE8)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F2E1C).withValues(alpha: 0.08),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEDF5F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: Color(0xFF2C6737),
                size: 22,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Sign in',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: Color(0xFF12261A),
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your work email. We will send a one-time password.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF5F6F66),
              ),
            ),
            const SizedBox(height: 28),
            _loginFields(isWebStyle: true),
            const SizedBox(height: 20),
            const Text(
              'Secure OTP login · No password stored on this device',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF8A968E),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loginFields({required bool isWebStyle}) {
    final labelColor = isWebStyle ? const Color(0xFF12261A) : Colors.white;
    final fieldFill = isWebStyle ? const Color(0xFFF5F8F6) : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        left: isWebStyle ? 0 : 20,
        right: isWebStyle ? 0 : 20,
        top: isWebStyle ? 0 : 30,
        bottom: isWebStyle ? 0 : 30,
      ),
      decoration: isWebStyle
          ? null
          : BoxDecoration(
              color: const Color.fromARGB(255, 25, 77, 38),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black,
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Work email",
            style: TextStyle(
              fontSize: isWebStyle ? 13 : 12,
              fontWeight: FontWeight.w700,
              color: labelColor,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (value) async {
              if (value.contains("@") && value.contains(".")) {
                setState(() {
                  isCheckingRole = true;
                  emailRoleMessage = null;
                });

                try {
                  final role = await AuthService.checkEmailRole(value.trim());

                  setState(() {
                    isCheckingRole = false;
                    if (role != null) {
                      emailRoleMessage = "This email role is $role";
                    }
                  });
                } catch (e) {
                  setState(() {
                    isCheckingRole = false;
                  });
                }
              } else {
                setState(() {
                  emailRoleMessage = null;
                });
              }
            },
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              if (!_isLoading) _sendOtp();
            },
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: isWebStyle ? const Color(0xFF12261A) : Colors.white,
            ),
            decoration: InputDecoration(
              hintText: 'name@company.com',
              hintStyle: TextStyle(
                color: isWebStyle
                    ? const Color(0xFF9AA59E)
                    : Colors.white54,
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: Icon(
                Icons.mail_outline_rounded,
                size: 20,
                color: isWebStyle
                    ? const Color(0xFF6B7A71)
                    : Colors.white70,
              ),
              filled: isWebStyle,
              fillColor: fieldFill,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isWebStyle
                      ? const Color(0xFFD7E0DA)
                      : Colors.white38,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isWebStyle
                      ? const Color(0xFF2C6737)
                      : Colors.white,
                  width: 1.5,
                ),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 16,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (isCheckingRole)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          if (emailRoleMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                emailRoleMessage!,
                style: TextStyle(
                  color: isWebStyle
                      ? const Color(0xFF2C6737)
                      : Colors.yellow,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: isWebStyle ? 48 : null,
            child: AppButton(
              text: "Continue with OTP",
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _sendOtp,
              txtcolor: isWebStyle
                  ? Colors.white
                  : const Color.fromARGB(255, 50, 99, 49),
              color: isWebStyle
                  ? const Color(0xFF2C6737)
                  : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
