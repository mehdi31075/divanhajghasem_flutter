import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/notebook_controller.dart';
import 'theme.dart';

enum _LoginStep { mobile, otp, name }

class AccountLoginDialog extends StatefulWidget {
  const AccountLoginDialog({super.key, required this.controller});
  final NotebookController controller;

  @override
  State<AccountLoginDialog> createState() => _AccountLoginDialogState();
}

class _AccountLoginDialogState extends State<AccountLoginDialog> {
  final _mobileForm = GlobalKey<FormState>();
  final _otpForm = GlobalKey<FormState>();
  final _nameForm = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _fatherName = TextEditingController();

  _LoginStep _step = _LoginStep.mobile;
  String? _challenge;
  bool _busy = false;
  String? _error;
  Timer? _cooldownTimer;
  int _cooldownRemaining = 0;

  @override
  void dispose() {
    _mobile.dispose();
    _otp.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _fatherName.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  String _asciiDigits(String value) => value
      .replaceAll('۰', '0')
      .replaceAll('۱', '1')
      .replaceAll('۲', '2')
      .replaceAll('۳', '3')
      .replaceAll('۴', '4')
      .replaceAll('۵', '5')
      .replaceAll('۶', '6')
      .replaceAll('۷', '7')
      .replaceAll('۸', '8')
      .replaceAll('۹', '9')
      .replaceAll('٠', '0')
      .replaceAll('١', '1')
      .replaceAll('٢', '2')
      .replaceAll('٣', '3')
      .replaceAll('٤', '4')
      .replaceAll('٥', '5')
      .replaceAll('٦', '6')
      .replaceAll('٧', '7')
      .replaceAll('٨', '8')
      .replaceAll('٩', '9');

  String _normalizedMobile(String value) =>
      _asciiDigits(value).trim().replaceAll(RegExp(r'[\s()\-]'), '');

  String? _validateMobile(String? value) {
    final mobile = _normalizedMobile(value ?? '');
    if (mobile.isEmpty) return 'شمارهٔ موبایل را وارد کنید.';
    if (!RegExp(r'^(?:\+98|0098|0)?9[0-9]{9}$').hasMatch(mobile)) {
      return 'شمارهٔ موبایل را به شکل ۰۹۱۲۳۴۵۶۷۸۹ وارد کنید.';
    }
    return null;
  }

  String? _validateOtp(String? value) {
    final otp = _asciiDigits(value ?? '').trim();
    if (otp.isEmpty) return 'کد یک‌بارمصرف را وارد کنید.';
    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      return 'کد باید دقیقاً ۶ رقم باشد.';
    }
    return null;
  }

  String? _validateName(String? value, String label) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return '$label را وارد کنید.';
    if (name.length < 2 || name.length > 60) {
      return '$label باید بین ۲ تا ۶۰ نویسه باشد.';
    }
    if (!RegExp(
      r'^[\u0600-\u06FFa-zA-Z]+(?:[ \u200c\u200f\u0640\x27\-][\u0600-\u06FFa-zA-Z]+)*$',
    ).hasMatch(name)) {
      return '$label را با حروف وارد کنید.';
    }
    return null;
  }

  Future<void> _requestCode({bool resend = false}) async {
    if (resend) {
      if (_cooldownRemaining > 0) return;
    } else if (!(_mobileForm.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.controller.startAccountOtp(
        _normalizedMobile(_mobile.text),
      );
      if (!mounted) return;
      final challenge = result['challenge_id'] as String?;
      if (challenge == null) {
        setState(() => _error = 'کد ورود از سرور دریافت نشد.');
        return;
      }
      _cooldownTimer?.cancel();
      setState(() {
        _challenge = challenge;
        _otp.clear();
        _step = _LoginStep.otp;
        _cooldownRemaining = (result['resend_after'] as num?)?.toInt() ?? 60;
      });
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return timer.cancel();
        setState(() {
          if (_cooldownRemaining > 0) _cooldownRemaining--;
          if (_cooldownRemaining == 0) timer.cancel();
        });
      });
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (!(_otpForm.currentState?.validate() ?? false)) return;
    final challenge = _challenge;
    if (challenge == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.controller.verifyAccountOtp(
        challenge,
        _asciiDigits(_otp.text).trim(),
      );
      if (result['needs_name'] == true) {
        if (mounted) setState(() => _step = _LoginStep.name);
        return;
      }
      if (widget.controller.isSignedIn && mounted) {
        Navigator.pop(context, true);
      } else if (mounted) {
        setState(() => _error = 'ورود از سرور تأیید نشد.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finishRegistration() async {
    if (!(_nameForm.currentState?.validate() ?? false)) return;
    final challenge = _challenge;
    if (challenge == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final fullName = '${_firstName.text.trim()} ${_lastName.text.trim()}';
      final fatherName = _fatherName.text.trim();
      await widget.controller.verifyAccountOtp(
        challenge,
        _asciiDigits(_otp.text).trim(),
        name: fullName,
        fatherName: fatherName.isNotEmpty ? fatherName : null,
      );
      if (widget.controller.isSignedIn && mounted) {
        Navigator.pop(context, true);
      } else if (mounted) {
        setState(() => _error = 'ساخت حساب از سرور تأیید نشد.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  String get _title => switch (_step) {
    _LoginStep.mobile => 'ورود یا عضویت',
    _LoginStep.otp => 'تأیید شمارهٔ همراه',
    _LoginStep.name => 'تکمیل مشخصات',
  };

  String get _description => switch (_step) {
    _LoginStep.mobile => 'شمارهٔ موبایل خود را وارد کنید تا کد ورود ارسال شود.',
    _LoginStep.otp => 'کد ارسال‌شده به ${_mobile.text.trim()} را وارد کنید.',
    _LoginStep.name => 'کد تأیید شد. لطفاً نام و نام خانوادگی‌تان را وارد کنید.',
  };

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    backgroundColor: Colors.white,
    elevation: 8,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: NotebookColors.muted),
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                  tooltip: 'بستن',
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: NotebookColors.soft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    switch (_step) {
                      _LoginStep.mobile => Icons.phone_android_rounded,
                      _LoginStep.otp => Icons.sms_outlined,
                      _LoginStep.name => Icons.person_outline_rounded,
                    },
                    color: NotebookColors.teal,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            if (_step == _LoginStep.otp) ...[
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    'کد ارسال‌شده به ${_mobile.text.trim()}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: NotebookColors.muted,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _step = _LoginStep.mobile;
                            _challenge = null;
                            _error = null;
                          }),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'تغییر شماره',
                      style: TextStyle(
                        fontSize: 13,
                        color: NotebookColors.teal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                _description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: NotebookColors.muted,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (_step == _LoginStep.mobile)
              Form(
                key: _mobileForm,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: TextFormField(
                  key: const Key('account-mobile'),
                  controller: _mobile,
                  keyboardType: TextInputType.phone,
                  maxLength: 16,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  inputFormatters: const [
                    PersianDigitsTextInputFormatter(),
                  ],
                  validator: _validateMobile,
                  decoration: InputDecoration(
                    labelText: 'شمارهٔ موبایل',
                    hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.phone_outlined,
                      color: NotebookColors.muted,
                    ),
                    filled: true,
                    fillColor: NotebookColors.soft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: NotebookColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: NotebookColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: NotebookColors.teal,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              )
            else if (_step == _LoginStep.otp)
              Column(
                children: [
                  Form(
                    key: _otpForm,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: SixSegmentOtpField(
                      fieldKey: const Key('account-otp'),
                      controller: _otp,
                      validator: _validateOtp,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('account-resend-otp'),
                    onPressed: _busy || _cooldownRemaining > 0
                        ? null
                        : () => _requestCode(resend: true),
                    child: Text(_cooldownRemaining > 0
                        ? 'ارسال دوبارهٔ کد پس از $_cooldownRemaining ثانیه'
                        : 'ارسال دوبارهٔ کد'),
                  ),
                ],
              )
            else
              Form(
                key: _nameForm,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  children: [
                    TextFormField(
                      key: const Key('account-first-name'),
                      controller: _firstName,
                      textDirection: TextDirection.rtl,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 60,
                      validator: (value) => _validateName(value, 'نام'),
                      decoration: InputDecoration(
                        labelText: 'نام',
                        counterText: '',
                        filled: true,
                        fillColor: NotebookColors.soft,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: NotebookColors.teal,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      key: const Key('account-last-name'),
                      controller: _lastName,
                      textDirection: TextDirection.rtl,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 60,
                      validator: (value) =>
                          _validateName(value, 'نام خانوادگی'),
                      decoration: InputDecoration(
                        labelText: 'نام خانوادگی',
                        counterText: '',
                        filled: true,
                        fillColor: NotebookColors.soft,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: NotebookColors.teal,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      key: const Key('account-father-name'),
                      controller: _fatherName,
                      textDirection: TextDirection.rtl,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 60,
                      decoration: InputDecoration(
                        labelText: 'نام پدر (اختیاری)',
                        counterText: '',
                        filled: true,
                        fillColor: NotebookColors.soft,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: NotebookColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: NotebookColors.teal,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                key: const Key('account-error'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              child: FilledButton(
                key: Key(switch (_step) {
                  _LoginStep.mobile => 'account-request-otp',
                  _LoginStep.otp => 'account-verify-otp',
                  _LoginStep.name => 'account-finish-registration',
                }),
                onPressed: _busy
                    ? null
                    : switch (_step) {
                        _LoginStep.mobile => _requestCode,
                        _LoginStep.otp => _verifyOtp,
                        _LoginStep.name => _finishRegistration,
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: NotebookColors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  _busy
                      ? 'لطفاً صبر کنید…'
                      : switch (_step) {
                          _LoginStep.mobile => 'دریافت کد ورود',
                          _LoginStep.otp => 'تأیید کد',
                          _LoginStep.name => 'ساخت حساب و ورود',
                        },
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SixSegmentOtpField extends StatefulWidget {
  const SixSegmentOtpField({
    super.key,
    required this.controller,
    required this.fieldKey,
    this.validator,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final FormFieldValidator<String>? validator;

  @override
  State<SixSegmentOtpField> createState() => _SixSegmentOtpFieldState();
}

class _SixSegmentOtpFieldState extends State<SixSegmentOtpField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocus);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, _focusNode]),
      builder: (context, _) {
        final text = widget.controller.text;
        final hasFocus = _focusNode.hasFocus;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focusNode.requestFocus(),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  TextFormField(
                    key: widget.fieldKey,
                    controller: widget.controller,
                    focusNode: _focusNode,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    cursorColor: Colors.transparent,
                    style: const TextStyle(
                      color: Colors.transparent,
                      fontSize: 1,
                      letterSpacing: 0,
                    ),
                    inputFormatters: [
                      const PersianDigitsTextInputFormatter(),
                      LengthLimitingTextInputFormatter(6),
                    ],
                    validator: widget.validator,
                    decoration: InputDecoration(
                      counterText: '',
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.only(top: 62),
                      errorStyle: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 58,
                    child: IgnorePointer(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(6, (index) {
                            final hasChar = index < text.length;
                            final char = hasChar ? text[index] : '';
                            final isCurrent = hasFocus &&
                                (index == text.length ||
                                    (index == 5 && text.length == 6));

                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 46,
                              height: 58,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? Colors.white
                                    : (hasChar ? Colors.white : NotebookColors.soft),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCurrent
                                      ? NotebookColors.teal
                                      : (hasChar
                                          ? NotebookColors.teal.withValues(alpha: 0.6)
                                          : NotebookColors.border),
                                  width: isCurrent ? 2.2 : 1.4,
                                ),
                                boxShadow: isCurrent
                                    ? [
                                        BoxShadow(
                                          color: NotebookColors.teal.withValues(alpha: 0.12),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  hasChar
                                      ? PersianDigitsTextInputFormatter.toPersianDigits(char)
                                      : '',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: NotebookColors.ink,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class PersianDigitsTextInputFormatter extends TextInputFormatter {
  const PersianDigitsTextInputFormatter();

  static const _persianDigits = [
    '۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹',
  ];

  static String toPersianDigits(String text) {
    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      // ASCII 0-9
      if (code >= 48 && code <= 57) {
        buffer.write(_persianDigits[code - 48]);
      }
      // Arabic-Indic ٠-٩
      else if (code >= 1632 && code <= 1641) {
        buffer.write(_persianDigits[code - 1632]);
      } else {
        buffer.write(text[i]);
      }
    }
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final converted = toPersianDigits(newValue.text);
    return newValue.copyWith(
      text: converted,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
