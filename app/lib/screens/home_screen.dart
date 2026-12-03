import 'package:flutter/material.dart'; // 안드로이드,ios 스타일의 기본 디자인 UI 요소가 들어있는 Flutter 공식 핵심 라이브러리
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../theme.dart'; // 앱 전체에 적용할 디자인 시스템
import '../services/auth_service.dart';
import '../services/api_service.dart';
import 'login_screen.dart';
import 'upload_screen.dart';
import 'report_screen.dart';
import 'profile_screen.dart';


// stless 탭키, stful 탭키
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // 서버에서 받아올 이름 (받기 전에는 기본 값)
  String _userName = '사용자';

  @override
  void initState() {
    super.initState();
    _loadUserName();
  }
  Future<void> _loadUserName() async {
    try {
      final me = await ApiService.fetchMe();
      if(!mounted) return;
      final name = (me['name'] ?? '').toString();
      if(name.isNotEmpty) {
        setState(() => _userName = name);
      }
    } catch(_) { // 예외 내용을 안 쓴다, 쓰지 않을 변수에 _를 쓰는 관례
      final user = FirebaseAuth.instance.currentUser;
      final fallback = user?.displayName ?? user?.email?.split('@').first;
      if(mounted && fallback != null && fallback.isNotEmpty) {
        setState(() => _userName = fallback);
      }
    }
  }

  // 로그아웃 - 로그인 화면으로
  Future<void> _logout(BuildContext context) async{
    await AuthService.logout();
    await GoogleSignIn.instance.signOut(); // 구글 계정 선택 해제, 다시 로그인할 때 게정 선택 창이 뜨도록
    await FirebaseAuth.instance.signOut(); // Firebase 세션 종료, 토큰이 남아 자동 로그인 방지

    if (context.mounted) {
      Navigator.pushAndRemoveUntil( // 쌓인 화면을 전부 지운다. 로그인 화면만 남는다. 뒤로가기하면 앱이 종료된다.
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false, // 남길 화면이 하나도 없다
            // (route) => route.isFirst로 하면 첫 화면만 남는다
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar( // appBarTheme이 적용된 것
        // AppBar의 구조: leading 왼쪽 (뒤로가기 버튼이 자동으로 들어간다)
        // title 가운데 또는 왼쪽, actions 오른쪽(버튼 여러 개를 배열로)
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, size: 20),
            SizedBox(width: 8),
            Text('도로 위험 감지', style: TextStyle(fontSize: 16)),
          ],
        ),
        actions: [ // 메뉴가 들어가는 자리
          Center( // actions 안의 위젯은 세로로 늘어난다. Center로 가운데를 맞춘다.
              child: Text('$_userName님',
              style: const TextStyle(fontSize: 12, color: Colors.white))
          ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (v) {
              if (v == 'profile') {
                Navigator.push(context, // 뒤로가기 가능
                    MaterialPageRoute(builder: (_) => const ProfileScreen()));
              } else if (v == 'logout') {
                _logout(context);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(children: [
                  Icon(Icons.person_outline, size: 18, color: AppColors.textSecondary),
                  SizedBox(width: 10),
                  Text('내 정보'),
                ]),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(children: [
                  Icon(Icons.logout, size: 18, color: AppColors.danger),
                  SizedBox(width: 10),
                  Text('로그아웃', style: TextStyle(color: AppColors.danger)),
                ]),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView( // 입력칸을 누르면 키보드가 올라와 아래쪽 버튼이 가려진다. 스크롤해서 볼 수 있다
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              const Text('무엇을 하시겠어요?',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              const Text('사진 감지 또는 직접 신고를 선택하세요',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 24),
              _menuCard(
                icon: Icons.camera_alt,
                iconBg: AppColors.primaryLight,
                iconColor: AppColors.primaryDark,
                title: '사진으로 위험 감지',
                subtitle: '촬영하면 AI가 분석합니다',
                onTap: () => Navigator.push(context, // 업로드 화면으로 이동
                    MaterialPageRoute(builder: (_) => const UploadScreen())),
              ),
              const SizedBox(height: 12),
              _menuCard(
                icon: Icons.location_on,
                iconBg: AppColors.dangerLight,
                iconColor: AppColors.danger,
                title: '위험 직접 신고',
                subtitle: '위치와 함께 신고합니다',
                onTap: () => Navigator.push(context, // 직접 신고 화면으로 이동
                    MaterialPageRoute(builder: (_) => const ReportScreen())),
              ),
            ],
          ),
      ),
    );
  }

  Widget _menuCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }){
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 24, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded( // 글자 부분이 남는 공간을 다 차지하게 한다
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
