// lib/screens/profile/edit_profile_screen.dart

import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart'; // 🌟 Cropper Package
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  const EditProfileScreen({super.key, required this.userData});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final User? currentUser = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;

  late TextEditingController _usernameController;
  late TextEditingController _bioController;
  late TextEditingController _villageController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  File? _imageFile;
  String? _existingProfilePic;

  bool _isPhoneVerified = false;
  bool _isEmailVerified = false;
  Timer? _emailCheckTimer;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: widget.userData['username'] ?? '',
    );
    _bioController = TextEditingController(text: widget.userData['bio'] ?? '');
    _villageController = TextEditingController(
      text: widget.userData['village'] ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.userData['phone'] ?? '',
    );
    _emailController = TextEditingController(
      text: widget.userData['email'] ?? currentUser?.email ?? '',
    );
    _existingProfilePic = widget.userData['profilePic'];

    _isPhoneVerified =
        widget.userData['phone'] != null &&
        widget.userData['phone'].toString().trim().isNotEmpty;
    _isEmailVerified =
        widget.userData['email'] != null &&
        widget.userData['email'].toString().trim().isNotEmpty &&
        currentUser != null &&
        currentUser!.emailVerified;
  }

  // 🌟 THE FIX: cropStyle తీసేశాం. 1:1 Aspect Ratio వాడటం వల్ల పర్ఫెక్ట్ గా వస్తుంది.
  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (pickedFile != null) {
      CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: pickedFile.path,
        aspectRatio: const CropAspectRatio(
          ratioX: 1,
          ratioY: 1,
        ), // 1:1 Perfect Square
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust Profile Picture',
            toolbarColor: Colors.black,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            hideBottomControls: false,
          ),
          IOSUiSettings(
            title: 'Adjust Profile Picture',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
          ),
        ],
      );

      if (croppedFile != null) {
        setState(() {
          _imageFile = File(croppedFile.path);
        });
      }
    }
  }

  // 📱 OTP BASED PHONE VERIFICATION
  Future<void> _verifyPhone() async {
    String phone = _phoneController.text.trim();
    if (phone.isEmpty || phone.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Enter a valid 10-digit number!")),
      );
      return;
    }

    String formattedPhone = "+91$phone";
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Sending OTP... ⏳")));

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: formattedPhone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await _updatePhoneInDatabase(formattedPhone);
      },
      verificationFailed: (FirebaseAuthException e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message ?? "Verification failed.")),
          );
      },
      codeSent: (String verificationId, int? resendToken) {
        _showOtpDialog(verificationId, formattedPhone);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  void _showOtpDialog(String verificationId, String phoneStr) {
    TextEditingController otpController = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Enter OTP"),
        content: Column(
          children: [
            const SizedBox(height: 10),
            Text("We sent an OTP to $phoneStr"),
            const SizedBox(height: 15),
            CupertinoTextField(
              controller: otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              placeholder: "------",
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text("Cancel"),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text("Verify"),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                PhoneAuthCredential credential = PhoneAuthProvider.credential(
                  verificationId: verificationId,
                  smsCode: otpController.text.trim(),
                );
                await FirebaseAuth.instance.currentUser?.linkWithCredential(
                  credential,
                );
                await _updatePhoneInDatabase(phoneStr);
              } catch (e) {
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Invalid OTP!"),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _updatePhoneInDatabase(String phoneStr) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser!.uid)
        .update({'phone': phoneStr});
    if (mounted) {
      setState(() => _isPhoneVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Phone Verified! ✅"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // 📧 GMAIL VERIFICATION
  Future<void> _verifyEmail() async {
    String email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) return;

    try {
      if (currentUser != null) {
        await currentUser!.verifyBeforeUpdateEmail(email);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Verification link sent to $email! 📧 Click the link to verify.",
              ),
              backgroundColor: Colors.blue,
            ),
          );
          _emailCheckTimer = Timer.periodic(const Duration(seconds: 3), (
            timer,
          ) async {
            try {
              await FirebaseAuth.instance.currentUser?.reload();
              if (FirebaseAuth.instance.currentUser?.emailVerified == true) {
                timer.cancel();
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUser!.uid)
                    .update({'email': email});
                if (mounted) {
                  setState(() => _isEmailVerified = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Email Verified! ✅"),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }
            } catch (e) {
              // Ignore temporary refresh errors
            }
          });
        }
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.redAccent,
          ),
        );
    }
  }

  Future<void> _saveProfile() async {
    if (_usernameController.text.trim().isEmpty) return;
    setState(() => _isLoading = true);

    try {
      String? downloadUrl = _existingProfilePic;
      if (_imageFile != null) {
        Reference ref = FirebaseStorage.instance
            .ref()
            .child('profilePics')
            .child('${currentUser!.uid}.jpg');
        await ref.putFile(_imageFile!);
        downloadUrl = await ref.getDownloadURL();
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({
            'username': _usernameController.text.trim(),
            'bio': _bioController.text.trim(),
            'village': _villageController.text.trim(),
            'profilePic': downloadUrl ?? '',
            'updatedAt': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Profile Updated! 🎉"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    _villageController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _emailCheckTimer?.cancel();
    super.dispose();
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    int maxLines = 1,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: GoogleFonts.inter(color: isDark ? Colors.white : Colors.black),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.blueAccent),
          filled: true,
          fillColor: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildVerifyField(
    String label,
    TextEditingController controller,
    IconData icon,
    bool isVerified,
    VoidCallback onVerify,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              readOnly: isVerified,
              style: GoogleFonts.inter(
                color: isVerified
                    ? Colors.grey
                    : (isDark ? Colors.white : Colors.black),
              ),
              decoration: InputDecoration(
                labelText: label,
                prefixIcon: Icon(icon, color: Colors.purpleAccent),
                filled: true,
                fillColor: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) {
                if (isVerified) {
                  setState(() {
                    if (label.contains('Phone')) _isPhoneVerified = false;
                    if (label.contains('Email')) _isEmailVerified = false;
                  });
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          isVerified
              ? const Padding(
                  padding: EdgeInsets.only(right: 10, left: 5),
                  child: Icon(Icons.verified, color: Colors.green, size: 30),
                )
              : ElevatedButton(
                  onPressed: controller.text.isNotEmpty ? onVerify : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    "Verify",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
        title: Text(
          "Edit Complete Profile",
          style: GoogleFonts.inter(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.blueAccent, width: 2),
                        color: isDark ? Colors.grey[900] : Colors.grey[200],
                        image: _imageFile != null
                            ? DecorationImage(
                                image: FileImage(_imageFile!),
                                fit: BoxFit.cover,
                              )
                            : (_existingProfilePic != null &&
                                  _existingProfilePic!.isNotEmpty)
                            ? DecorationImage(
                                image: NetworkImage(_existingProfilePic!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child:
                          (_imageFile == null &&
                              (_existingProfilePic == null ||
                                  _existingProfilePic!.isEmpty))
                          ? const Icon(
                              CupertinoIcons.person_solid,
                              size: 50,
                              color: Colors.grey,
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.blueAccent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? Colors.black : Colors.white,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              _buildTextField(
                "Username / Full Name",
                _usernameController,
                CupertinoIcons.person_fill,
              ),
              _buildTextField(
                "Village / Tanda Name",
                _villageController,
                CupertinoIcons.house_alt_fill,
              ),
              _buildTextField(
                "Bio / About Me",
                _bioController,
                CupertinoIcons.info_circle_fill,
                maxLines: 3,
              ),

              const SizedBox(height: 15),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Contact & Verification",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              _buildVerifyField(
                "Phone Number",
                _phoneController,
                CupertinoIcons.phone_fill,
                _isPhoneVerified,
                _verifyPhone,
              ),
              _buildVerifyField(
                "Email Address",
                _emailController,
                CupertinoIcons.mail_solid,
                _isEmailVerified,
                _verifyEmail,
              ),

              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isLoading ? null : _saveProfile,
                  child: _isLoading
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : Text(
                          "Save & Update Profile",
                          style: GoogleFonts.inter(
                            color: Colors.white,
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
}
