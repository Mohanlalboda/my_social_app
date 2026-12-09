// lib/screens/search/banjara_radar_screen.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../profile/profile_screen.dart';
import '../chat/chat_room_screen.dart';

class BanjaraRadarScreen extends StatefulWidget {
  const BanjaraRadarScreen({super.key});

  @override
  State<BanjaraRadarScreen> createState() => _BanjaraRadarScreenState();
}

class _BanjaraRadarScreenState extends State<BanjaraRadarScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  GoogleMapController? _mapController;
  Position? _currentPosition;
  Set<Marker> _markers = {};
  List<Map<String, dynamic>> _nearbyDataList = [];
  List<dynamic> _myFollowingList = [];

  bool _isLocating = true;
  String _statusText = "Initializing Banjara Radar... 🛰️";

  Map<String, dynamic>? _myUserData;
  bool _isGhostMode = false;

  String _selectedFilter = "All Users";
  String _searchQuery = "";

  StreamSubscription<QuerySnapshot>? _usersSubscription;
  StreamSubscription<Position>?
  _positionStreamSubscription; // 🌟 NEW: Live Tracking Stream

  late AnimationController _radarAnimationController;
  bool _isAppInForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _radarAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _initMapAndLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _radarAnimationController.dispose();
    _usersSubscription?.cancel();
    _positionStreamSubscription?.cancel(); // 🌟 NEW: ట్రాకింగ్ ఆపేయడానికి
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _isAppInForeground = true;
      _listenToNearbyData();
      _startLiveLocationTracking(); // 🌟 యాప్ ఓపెన్ చేయగానే మళ్ళీ లైవ్ ట్రాకింగ్ మొదలు
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _isAppInForeground = false;
      _usersSubscription?.cancel();
      _positionStreamSubscription
          ?.cancel(); // 🌟 బ్యాక్గ్రౌండ్ లో బ్యాటరీ సేవ్ చేయడానికి ఆపేస్తాం
    }
  }

  Future<void> _initMapAndLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _isLocating = false;
          _statusText = "Please enable GPS Location services.";
        });
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _isLocating = false;
            _statusText = "Location permission denied.";
          });
        }
        return;
      }
    }

    // ఫస్ట్ టైమ్ ఓపెన్ చేసినప్పుడు కరెంట్ లొకేషన్ తెచ్చుకుంటాం
    Position pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    var myDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    if (myDoc.exists) {
      _myUserData = myDoc.data();
      _isGhostMode = _myUserData?['isGhostMode'] ?? false;
      _myFollowingList = _myUserData?['following'] ?? [];
    }

    if (!_isGhostMode) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .update({'latitude': pos.latitude, 'longitude': pos.longitude});
    }

    if (mounted) {
      setState(() {
        _currentPosition = pos;
        _isLocating = false;
      });
      _listenToNearbyData();
      _startLiveLocationTracking(); // 🌟 లైవ్ ట్రాకింగ్ స్టార్ట్ చేస్తాం
    }
  }

  // 🌟 THE FIX: ఎప్పటికప్పుడు లైవ్ లొకేషన్ తీసుకునే ఫంక్షన్!
  void _startLiveLocationTracking() {
    _positionStreamSubscription?.cancel();

    // ప్రతి 100 మీటర్లు కదిలినా లేదా టైమ్ గడిచినా లొకేషన్ అప్‌డేట్ అవుతుంది
    final LocationSettings locationSettings = const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 100, // 100 meters కదిలితే అప్‌‌డేట్
    );

    _positionStreamSubscription =
        Geolocator.getPositionStream(
          locationSettings: locationSettings,
        ).listen((Position? position) async {
          if (position != null && _isAppInForeground) {
            if (mounted) {
              setState(() {
                _currentPosition = position;
              });
            }

            // Ghost Mode లేకపోతేనే వాళ్ల కొత్త లొకేషన్ ని ఫైర్‌బేస్ లో సేవ్ చేస్తాం (వేరే వాళ్ళకి కనపడటానికి)
            if (!_isGhostMode) {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .update({
                    'latitude': position.latitude,
                    'longitude': position.longitude,
                  });
            }
          }
        });
  }

  void _listenToNearbyData() {
    _usersSubscription?.cancel();

    _usersSubscription = FirebaseFirestore.instance
        .collection('users')
        .snapshots()
        .listen((snapshot) async {
          if (_currentPosition == null || !_isAppInForeground) return;

          List<Map<String, dynamic>> tempList = [];
          List<Future<Marker?>> markerFutures = [];

          for (var doc in snapshot.docs) {
            if (doc.id == currentUid) continue;

            var data = doc.data();
            if (data['isGhostMode'] == true) continue;

            if (data['latitude'] != null && data['longitude'] != null) {
              double lat = double.parse(data['latitude'].toString());
              double lng = double.parse(data['longitude'].toString());

              double distanceInMeters = Geolocator.distanceBetween(
                _currentPosition!.latitude,
                _currentPosition!.longitude,
                lat,
                lng,
              );
              double distanceInKm = distanceInMeters / 1000;

              String pinType = data['accountType'] ?? "user";
              String surname = (data['gothra'] ?? "").toString().toLowerCase();
              String village = (data['thanda'] ?? "").toString().toLowerCase();

              bool shouldAddTitle = false;

              if (_selectedFilter == "All Users" &&
                  pinType != "event" &&
                  pinType != "shop") {
                shouldAddTitle = true;
              } else if (_selectedFilter == "Search by Surname" &&
                  pinType != "event" &&
                  pinType != "shop") {
                if (_searchQuery.isEmpty || surname.contains(_searchQuery))
                  shouldAddTitle = true;
              } else if (_selectedFilter == "Search by Village") {
                if (_searchQuery.isEmpty || village.contains(_searchQuery))
                  shouldAddTitle = true;
              } else if (_selectedFilter == "Nearby Events 🎪" &&
                  pinType == "event") {
                shouldAddTitle = true;
              } else if (_selectedFilter == "Local Shops 🛍️" &&
                  pinType == "shop") {
                shouldAddTitle = true;
              }

              if (shouldAddTitle) {
                data['uid'] = doc.id;
                data['distance'] = distanceInKm.toStringAsFixed(1);

                if (distanceInKm <= 100.0) {
                  tempList.add(data);
                }

                markerFutures.add(
                  _buildMarkerAsync(doc.id, lat, lng, data, distanceInKm),
                );
              }
            }
          }

          tempList.sort(
            (a, b) => double.parse(
              a['distance'],
            ).compareTo(double.parse(b['distance'])),
          );

          var markerResults = await Future.wait(markerFutures);
          Set<Marker> tempMarkers = {};
          for (var m in markerResults) {
            if (m != null && _isAppInForeground) tempMarkers.add(m);
          }

          if (mounted && _isAppInForeground) {
            setState(() {
              _nearbyDataList = tempList;
              _markers = tempMarkers;
            });
          }
        });
  }

  Future<Marker?> _buildMarkerAsync(
    String docId,
    double lat,
    double lng,
    Map<String, dynamic> data,
    double distanceInKm,
  ) async {
    String pinType = data['accountType'] ?? "user";
    String displayTitle = data['username'] ?? "User";
    BitmapDescriptor customIcon;

    if (pinType == "shop") {
      customIcon = await _getMarkerWithText(
        displayTitle,
        Colors.blueAccent,
        "shop",
      );
    } else if (pinType == "event") {
      customIcon = await _getMarkerWithText(
        displayTitle,
        Colors.greenAccent.shade700,
        "event",
      );
    } else {
      String? pPic = data['profilePic'] ?? data['profilePicture'];
      String fallback = displayTitle.isNotEmpty ? displayTitle[0] : "U";
      customIcon = await _getUserProfileMarker(pPic, fallback);
    }

    return Marker(
      markerId: MarkerId(docId),
      position: LatLng(lat, lng),
      icon: customIcon,
      anchor: const Offset(0.5, 1.0),
      infoWindow: InfoWindow(
        title: displayTitle,
        snippet: "${distanceInKm.toStringAsFixed(1)} KM away",
      ),
      onTap: () => _showPinDetailsPopup(data),
    );
  }

  Future<void> _openGoogleMapsDirections(double destLat, double destLng) async {
    if (_currentPosition == null) return;
    double srcLat = _currentPosition!.latitude;
    double srcLng = _currentPosition!.longitude;

    final Uri url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=$srcLat,$srcLng&destination=$destLat,$destLng&travelmode=driving',
    );

    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps')),
        );
      }
    }
  }

  Future<void> _followUser(String targetUid) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .update({
            'following': FieldValue.arrayUnion([targetUid]),
          });
      await FirebaseFirestore.instance
          .collection('users')
          .doc(targetUid)
          .update({
            'followers': FieldValue.arrayUnion([currentUid]),
          });
      if (mounted) {
        setState(() {
          _myFollowingList.add(targetUid);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Followed successfully! 🎉"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint("Error following user: $e");
    }
  }

  void _showPinDetailsPopup(Map<String, dynamic> data) {
    String type = data['accountType'] ?? "user";
    String name = data['username'] ?? "Name";
    String desc = data['thanda'] ?? "No description available.";
    String distance = data['distance'] ?? "0";
    String uid = data['uid'];
    String ownerId = data['ownerId'] ?? "";
    String image = data['profilePic'] ?? "";
    double lat = data['latitude'];
    double lng = data['longitude'];

    bool isMine = ownerId == currentUid;
    final navigator = Navigator.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 25),
              Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: type == 'shop'
                        ? Colors.blueAccent
                        : (type == 'event' ? Colors.green : Colors.grey),
                    backgroundImage: image.isNotEmpty
                        ? CachedNetworkImageProvider(image)
                        : null,
                    child: image.isEmpty
                        ? Icon(
                            type == 'shop'
                                ? Icons.storefront_rounded
                                : (type == 'event'
                                      ? CupertinoIcons.flag
                                      : CupertinoIcons.person),
                            color: Colors.white,
                            size: 30,
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${type.toUpperCase()} • $distance KM Away 📍",
                          style: GoogleFonts.inter(
                            color: Colors.blueAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.location_circle_fill,
                      color: Colors.blueAccent,
                      size: 35,
                    ),
                    onPressed: () => _openGoogleMapsDirections(lat, lng),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (type == 'shop' || type == 'event') ...[
                Text(
                  "Details:",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  desc,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 30),
              ],
              if (isMine)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(CupertinoIcons.trash, color: Colors.white),
                    label: Text(
                      "Delete this Pin",
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () {
                      navigator.pop();
                      _deletePin(uid);
                    },
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    icon: Icon(
                      type == "user"
                          ? CupertinoIcons.person
                          : CupertinoIcons.chat_bubble,
                      color: Colors.white,
                    ),
                    label: Text(
                      type == "user" ? "View Profile" : "Chat / Inquire",
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () {
                      navigator.pop();
                      if (type == "user") {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileScreen(userId: uid),
                          ),
                        );
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatRoomScreen(
                              receiverUid: ownerId.isNotEmpty ? ownerId : uid,
                              receiverUsername: name,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deletePin(String uid) async {
    final messenger = ScaffoldMessenger.of(context);
    bool? confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Delete Pin?"),
        content: const Text(
          "Are you sure you want to delete this pin from the radar map?",
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      messenger.showSnackBar(
        const SnackBar(
          content: Text("🗑️ Pin deleted successfully!"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _toggleGhostMode() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isGhostMode = !_isGhostMode);

    // Ghost Mode ఆన్ చేస్తే ఫైర్ బేస్ లో ఉన్న లాస్ట్ లొకేషన్ ని కూడా డిలీట్ చేస్తాం (పూర్తిగా ఇన్విజిబుల్)
    await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .update({
          'isGhostMode': _isGhostMode,
          'latitude': _isGhostMode
              ? FieldValue.delete()
              : _currentPosition?.latitude,
          'longitude': _isGhostMode
              ? FieldValue.delete()
              : _currentPosition?.longitude,
        });
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _isGhostMode
              ? "👻 Ghost Mode ON: You are invisible"
              : "📍 Ghost Mode OFF: You are visible",
        ),
        backgroundColor: _isGhostMode ? Colors.purple : Colors.green,
      ),
    );
  }

  void _showAddPinForm() {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("📍 Waiting for location..."),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final nameController = TextEditingController();
    final infoController = TextEditingController();
    String pinType = "shop";
    DateTime selectedEndDateTime = DateTime.now().add(const Duration(days: 1));
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            "➕ Add Radar Pin",
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButton<String>(
                  value: pinType,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: "shop",
                      child: Text("Store / Shop 🏪"),
                    ),
                    DropdownMenuItem(
                      value: "event",
                      child: Text("Festival / Event 🚩"),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setModalState(() => pinType = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: "Title / Name",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: infoController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: "Description / Details",
                    border: OutlineInputBorder(),
                  ),
                ),
                if (pinType == "event") ...[
                  const SizedBox(height: 14),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Event Ends on:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Card(
                    color: Colors.orange.shade50,
                    elevation: 0,
                    child: ListTile(
                      leading: const Icon(
                        CupertinoIcons.alarm,
                        color: Colors.orange,
                      ),
                      title: Text(
                        "${selectedEndDateTime.day}/${selectedEndDateTime.month}/${selectedEndDateTime.year} - ${TimeOfDay.fromDateTime(selectedEndDateTime).format(context)}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                      trailing: const Icon(
                        CupertinoIcons.pencil,
                        size: 18,
                        color: Colors.orange,
                      ),
                      onTap: () async {
                        DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: selectedEndDateTime,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 90),
                          ),
                        );
                        if (pickedDate != null) {
                          TimeOfDay? pickedTime = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(
                              selectedEndDateTime,
                            ),
                          );
                          if (pickedTime != null) {
                            setModalState(() {
                              selectedEndDateTime = DateTime(
                                pickedDate.year,
                                pickedDate.month,
                                pickedDate.day,
                                pickedTime.hour,
                                pickedTime.minute,
                              );
                            });
                          }
                        }
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                Navigator.pop(ctx);

                await FirebaseFirestore.instance.collection('users').add({
                  'username': nameController.text.trim(),
                  'gothra': pinType == "shop" ? "Shop" : "Event",
                  'thanda': infoController.text.trim(),
                  'accountType': pinType,
                  'latitude': _currentPosition!.latitude,
                  'longitude': _currentPosition!.longitude,
                  'isGhostMode': false,
                  'ownerId': currentUid,
                  'timestamp': FieldValue.serverTimestamp(),
                  'endDate': pinType == "event"
                      ? Timestamp.fromDate(selectedEndDateTime)
                      : null,
                });

                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      "🎉 ${pinType.toUpperCase()} Added to Radar Map!",
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              child: const Text(
                "ADD PIN",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<BitmapDescriptor> _getMarkerWithText(
    String name,
    Color pinColor,
    String type,
  ) async {
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    const double boxWidth = 110.0,
        boxHeight = 34.0,
        arrowWidth = 10.0,
        arrowHeight = 8.0,
        totalHeight = boxHeight + arrowHeight,
        radius = 12.0;

    final Paint fillPaint = Paint()
      ..color = pinColor
      ..style = PaintingStyle.fill;
    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final Path arrowPath = Path();
    arrowPath.moveTo((boxWidth / 2) - (arrowWidth / 2), boxHeight - 2);
    arrowPath.lineTo(boxWidth / 2, totalHeight);
    arrowPath.lineTo((boxWidth / 2) + (arrowWidth / 2), boxHeight - 2);
    arrowPath.close();
    canvas.drawPath(arrowPath, fillPaint);
    canvas.drawPath(arrowPath, borderPaint);

    final RRect boxRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.0, 0.0, boxWidth, boxHeight),
      const Radius.circular(radius),
    );
    canvas.drawRRect(boxRect, fillPaint);
    canvas.drawRRect(boxRect, borderPaint);

    String iconPrefix = type == "shop" ? "🏪 " : "🚩 ";
    String cleanName = name.length > 8 ? '${name.substring(0, 6)}..' : name;

    TextPainter painter = TextPainter(textDirection: TextDirection.ltr);
    painter.text = TextSpan(
      text: iconPrefix + cleanName,
      style: const TextStyle(
        fontSize: 11.0,
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    );
    painter.layout();
    painter.paint(
      canvas,
      Offset((boxWidth - painter.width) / 2, (boxHeight - painter.height) / 2),
    );

    final img = await pictureRecorder.endRecording().toImage(
      boxWidth.toInt(),
      totalHeight.toInt(),
    );
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  Future<BitmapDescriptor> _getUserProfileMarker(
    String? imageSource,
    String fallbackLetter,
  ) async {
    const double size = 42.0, totalHeight = 56.0;
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    final Paint paint = Paint()..isAntiAlias = true;

    final Path pinPath = Path();
    pinPath.moveTo(size / 2, totalHeight);
    pinPath.lineTo((size / 2) - 6, size - 4);
    pinPath.lineTo((size / 2) + 6, size - 4);
    pinPath.close();
    paint.color = const Color(0xFFE1306C);
    canvas.drawPath(pinPath, paint);

    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, paint);
    paint.color = Colors.white;
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      (size / 2) - 2.0,
      paint,
    );

    final Path clipPath = Path()
      ..addOval(const Rect.fromLTWH(2, 2, size - 4, size - 4));
    canvas.save();
    canvas.clipPath(clipPath);

    bool imgLoaded = false;
    if (imageSource != null && imageSource.trim().isNotEmpty) {
      try {
        String src = imageSource.trim();
        Uint8List imageBytes = Uint8List(0);
        if (src.startsWith('http')) {
          final Completer<Uint8List> bytesCompleter = Completer();
          final NetworkImage networkImage = NetworkImage(src);
          final ImageStream stream = networkImage.resolve(
            ImageConfiguration.empty,
          );
          late ImageStreamListener listener;
          listener = ImageStreamListener((ImageInfo info, bool syncCall) async {
            final ByteData? data = await info.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (data != null && !bytesCompleter.isCompleted)
              bytesCompleter.complete(data.buffer.asUint8List());
            stream.removeListener(listener);
          });
          stream.addListener(listener);
          imageBytes = await bytesCompleter.future.timeout(
            const Duration(seconds: 2),
            onTimeout: () => Uint8List(0),
          );
        }
        if (imageBytes.isNotEmpty) {
          final ui.Codec codec = await ui.instantiateImageCodec(imageBytes);
          final ui.FrameInfo frameInfo = await codec.getNextFrame();
          canvas.drawImageRect(
            frameInfo.image,
            Rect.fromLTWH(
              0,
              0,
              frameInfo.image.width.toDouble(),
              frameInfo.image.height.toDouble(),
            ),
            const Rect.fromLTWH(2, 2, size - 4, size - 4),
            paint,
          );
          imgLoaded = true;
        }
      } catch (e) {
        imgLoaded = false;
      }
    }

    if (!imgLoaded) {
      paint.color = Colors.orangeAccent;
      canvas.drawRect(const Rect.fromLTWH(2, 2, size - 4, size - 4), paint);
      TextPainter painter = TextPainter(textDirection: TextDirection.ltr);
      painter.text = TextSpan(
        text: fallbackLetter.toUpperCase(),
        style: const TextStyle(
          fontSize: 18.0,
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      );
      painter.layout();
      painter.paint(
        canvas,
        Offset((size - painter.width) / 2, (size - painter.height) / 2),
      );
    }
    canvas.restore();
    final img = await pictureRecorder.endRecording().toImage(
      size.toInt(),
      totalHeight.toInt(),
    );
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      drawer: _buildFilterDrawer(isDark),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          "Banjara Radar 📡",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isGhostMode
                  ? CupertinoIcons.eye_slash_fill
                  : CupertinoIcons.eye_fill,
              color: _isGhostMode ? Colors.purple : Colors.green,
            ),
            onPressed: _toggleGhostMode,
          ),
        ],
      ),
      body: _isLocating
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CupertinoActivityIndicator(radius: 14),
                  const SizedBox(height: 12),
                  Text(
                    _statusText,
                    style: GoogleFonts.inter(color: Colors.grey),
                  ),
                ],
              ),
            )
          : _currentPosition == null
          ? Center(
              child: Text(
                "Location required to use Radar.",
                style: GoogleFonts.inter(color: Colors.grey),
              ),
            )
          : Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: LatLng(
                      _currentPosition!.latitude,
                      _currentPosition!.longitude,
                    ),
                    zoom: 13,
                  ),
                  myLocationEnabled:
                      !_isGhostMode, // Ghost mode లో వాడి సొంత లొకేషన్ మార్క్ కూడా మ్యాప్ లో పడదు
                  zoomControlsEnabled: false,
                  compassEnabled: false,
                  myLocationButtonEnabled: false,
                  onMapCreated: (controller) => _mapController = controller,
                  markers: _markers,
                ),

                Positioned(
                  top: 75,
                  right: 16,
                  child: AnimatedBuilder(
                    animation: _radarAnimationController,
                    builder: (context, child) {
                      return Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.blueAccent.withValues(
                            alpha: 1.0 - _radarAnimationController.value,
                          ),
                          border: Border.all(
                            color: Colors.blueAccent,
                            width: _radarAnimationController.value * 4,
                          ),
                        ),
                      );
                    },
                  ),
                ),

                if (_selectedFilter == "Search by Surname" ||
                    _selectedFilter == "Search by Village")
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: TextField(
                        onChanged: (val) {
                          setState(() => _searchQuery = val.toLowerCase());
                        },
                        style: GoogleFonts.inter(color: textColor),
                        decoration: InputDecoration(
                          hintText:
                              "Search ${_selectedFilter == 'Search by Surname' ? 'Surname' : 'Village'}...",
                          hintStyle: GoogleFonts.inter(color: Colors.grey),
                          prefixIcon: const Icon(
                            CupertinoIcons.search,
                            color: Colors.grey,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 15,
                          ),
                        ),
                      ),
                    ),
                  ),

                Positioned(
                  bottom: 120,
                  left: 16,
                  child: FloatingActionButton.extended(
                    heroTag: "add_pin_btn",
                    backgroundColor: const Color(0xFFFF5A5F),
                    onPressed: _showAddPinForm,
                    icon: const Icon(
                      Icons.add_location_alt_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    label: Text(
                      "Add Pin",
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                Positioned(
                  bottom: 120,
                  right: 16,
                  child: FloatingActionButton(
                    heroTag: "my_loc_btn",
                    mini: true,
                    backgroundColor: cardColor,
                    onPressed: () {
                      _mapController?.animateCamera(
                        CameraUpdate.newLatLngZoom(
                          LatLng(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                          ),
                          14.0,
                        ),
                      );
                    },
                    child: const Icon(
                      CupertinoIcons.location_fill,
                      color: Colors.blueAccent,
                      size: 20,
                    ),
                  ),
                ),

                DraggableScrollableSheet(
                  initialChildSize: 0.14,
                  minChildSize: 0.12,
                  maxChildSize: 0.75,
                  snap: true,
                  builder: (BuildContext context, ScrollController scrollController) {
                    return Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 15,
                            offset: const Offset(0, -2),
                          ),
                        ],
                      ),
                      child: ListView.builder(
                        controller: scrollController,
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: _nearbyDataList.isEmpty
                            ? 2
                            : _nearbyDataList.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Column(
                              children: [
                                const SizedBox(height: 12),
                                Container(
                                  width: 45,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade400,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  "Connections Within 100 KM (${_nearbyDataList.length})",
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            );
                          }

                          if (_nearbyDataList.isEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 20),
                                child: Text(
                                  "No connections found within 100 KM. 🏜️",
                                  style: GoogleFonts.inter(color: Colors.grey),
                                ),
                              ),
                            );
                          }

                          var data = _nearbyDataList[index - 1];
                          String uid = data['uid'];
                          String name = data['username'] ?? "User";
                          bool isVerified =
                              data['isVerified'] == true; // 🌟 బ్లూ టిక్ చెక్
                          String pic = data['profilePic'] ?? "";
                          String type = data['accountType'] ?? "user";
                          String distance = data['distance'] ?? "0";
                          String village = data['thanda'] ?? "";
                          String surname = data['gothra'] ?? "";

                          double lat = data['latitude'];
                          double lng = data['longitude'];

                          bool isFriend = _myFollowingList.contains(uid);

                          return Column(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                leading: GestureDetector(
                                  onTap: () {
                                    _mapController?.animateCamera(
                                      CameraUpdate.newLatLngZoom(
                                        LatLng(lat, lng),
                                        16,
                                      ),
                                    );
                                  },
                                  child: CircleAvatar(
                                    radius: 26,
                                    backgroundColor: type == 'shop'
                                        ? Colors.blueAccent.withValues(
                                            alpha: 0.2,
                                          )
                                        : (type == 'event'
                                              ? Colors.green.withValues(
                                                  alpha: 0.2,
                                                )
                                              : Colors.grey.shade200),
                                    backgroundImage:
                                        (type == 'user' && pic.isNotEmpty)
                                        ? CachedNetworkImageProvider(pic)
                                        : null,
                                    child: type != 'user'
                                        ? Icon(
                                            type == 'shop'
                                                ? Icons.storefront_rounded
                                                : CupertinoIcons.flag,
                                            color: type == 'shop'
                                                ? Colors.blueAccent
                                                : Colors.green,
                                            size: 24,
                                          )
                                        : null,
                                  ),
                                ),
                                title: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              type == "user"
                                                  ? "$surname $name"
                                                  : name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14.5,
                                                color: textColor,
                                              ),
                                            ),
                                          ),
                                          if (type == "user" && isVerified) ...[
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.verified,
                                              color: Colors.blueAccent,
                                              size: 15,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () =>
                                          _openGoogleMapsDirections(lat, lng),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.blueAccent.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              CupertinoIcons.location_solid,
                                              color: Colors.blueAccent,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              "$distance km",
                                              style: GoogleFonts.inter(
                                                color: Colors.blueAccent,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    "📍 $village",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ),
                                onTap: () => _showPinDetailsPopup(data),
                              ),

                              if (type == "user")
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 80,
                                    right: 16,
                                    bottom: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      if (isFriend) ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.blueAccent,
                                              elevation: 0,
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            icon: const Icon(
                                              CupertinoIcons.chat_bubble_text,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              "Chat",
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ChatRoomScreen(
                                                        receiverUid: uid,
                                                        receiverUsername: name,
                                                      ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                              elevation: 0,
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            icon: const Icon(
                                              CupertinoIcons.phone_fill,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              "Call",
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                            onPressed: () {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    "Calling feature coming soon! 📞",
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ] else ...[
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.blueAccent,
                                              elevation: 0,
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            icon: const Icon(
                                              CupertinoIcons.person_add_solid,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              "Follow",
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                            onPressed: () => _followUser(uid),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                              Divider(
                                height: 1,
                                color: Colors.grey.withValues(alpha: 0.1),
                                indent: 70,
                              ),
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _buildFilterDrawer(bool isDark) {
    return Drawer(
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Colors.blueAccent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.radar_rounded, size: 40, color: Colors.white),
                const SizedBox(height: 10),
                Text(
                  "Radar Filters",
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          _buildDrawerTile(
            "All Users",
            CupertinoIcons.person_3,
            "All Users",
            isDark,
          ),
          _buildDrawerTile(
            "Search by Surname",
            CupertinoIcons.tag,
            "Search by Surname",
            isDark,
          ),
          _buildDrawerTile(
            "Search by Village",
            CupertinoIcons.house,
            "Search by Village",
            isDark,
          ),
          const Divider(),
          _buildDrawerTile(
            "Nearby Events 🎪",
            CupertinoIcons.flag,
            "Nearby Events 🎪",
            isDark,
          ),
          _buildDrawerTile(
            "Local Shops 🛍️",
            Icons.storefront_rounded,
            "Local Shops 🛍️",
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerTile(
    String title,
    IconData icon,
    String filterType,
    bool isDark,
  ) {
    return ListTile(
      leading: Icon(icon, color: isDark ? Colors.white70 : Colors.black87),
      title: Text(
        title,
        style: GoogleFonts.inter(
          color: isDark ? Colors.white : Colors.black87,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: _selectedFilter == filterType
          ? const Icon(Icons.check_circle, color: Colors.blueAccent)
          : null,
      onTap: () {
        setState(() {
          _selectedFilter = filterType;
          _searchQuery = "";
        });
        Navigator.pop(context);
        _listenToNearbyData();
      },
    );
  }
}
