// lib/screens/admin/admin_dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';

import 'admin_withdrawals_screen.dart';
import 'admin_store_manager_screen.dart';
import 'admin_manage_users_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_content_manager_screen.dart';
import 'admin_surveys_screen.dart';
import 'admin_notifications_screen.dart';
import 'admin_settings_screen.dart';
// 🌟 NEW: టాస్క్స్ & ఈవెంట్స్ మేనేజర్ కోసం
import 'admin_tasks_events_screen.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    final List<Map<String, dynamic>> adminMenu = [
      {
        "title": "Withdrawals",
        "icon": CupertinoIcons.money_dollar_circle_fill,
        "color": Colors.green,
        "screen": const WithdrawalsManagerScreen(),
      },
      {
        "title": "Store Manager",
        "icon": CupertinoIcons.cart_fill,
        "color": Colors.orangeAccent,
        "screen": const StoreConfigScreen(),
      },
      {
        "title": "Manage Users",
        "icon": CupertinoIcons.person_3_fill,
        "color": Colors.blue,
        "screen": const UsersManagerScreen(),
      },
      {
        "title": "Tasks & Events", // 🌟 NEW MENU ITEM
        "icon": CupertinoIcons.list_bullet,
        "color": Colors.teal,
        "screen": const AdminTasksEventsScreen(),
      },
      {
        "title": "Smart Reports",
        "icon": CupertinoIcons.flag_fill,
        "color": Colors.redAccent,
        "screen": const ReportsManagerScreen(),
      },
      {
        "title": "Content Moderation",
        "icon": CupertinoIcons.square_grid_2x2_fill,
        "color": Colors.purple,
        "screen": const ContentManagerScreen(),
      },
      {
        "title": "Opinion Polls",
        "icon": CupertinoIcons.chart_pie_fill,
        "color": Colors.cyan,
        "screen": const SurveysManagerScreen(),
      },
      {
        "title": "Push Notifications",
        "icon": CupertinoIcons.bell_solid,
        "color": Colors.orange,
        "screen": const NotificationsManagerScreen(),
      },
      {
        "title": "App Settings",
        "icon": CupertinoIcons.settings_solid,
        "color": Colors.blueGrey,
        "screen": const SettingsManagerScreen(),
      },
    ];

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.blueAccent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          "Super Admin 🛡️",
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Overview & Controls",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 15),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: adminMenu.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemBuilder: (context, index) {
                var menu = adminMenu[index];
                Color cardColor = menu['color'];
                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => menu['screen']),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade900 : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: cardColor.withAlpha(20),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                      border: Border.all(
                        color: cardColor.withAlpha(50),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardColor.withAlpha(20),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(menu['icon'], color: cardColor, size: 30),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          menu['title'],
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
