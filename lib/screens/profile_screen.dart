import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart'; // 안드로이드,ios 스타일의 기본 디자인 UI 요소가 들어있는 Flutter 공식 핵심 라이브러리
import 'package:image_picker/image_picker.dart';
import '../theme.dart'; // 앱 전체에 적용할 디자인 시스템
import '../services/api_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // 1. 상태 변수 - 서버에서 받아올 값
  Map<String, dynamic>? _me; // 내 정보
  int _reportCount = 0; // 내 신고 건수

  bool _isLoading = true;
  String? _error;

  Map<String, String>? _photoHeaders; // 사진 요청에 붙일 인증 헤더
  bool _isUploading = false; // 사진 업로드 중

  @override
  void initState() { // 생명주기(Lifecycle)에서 위젯이 생성될 때 한번만 실행되는 초기화 메서드
    super.initState();
    _load(); // 데이터 로딩
  }

  Future<void> _load() async{
    setState(() {_isLoading = true; _error = null; });
    try {
      final results = await Future.wait([ // 여러 비동기 작업을 나란히 실행한다
        ApiService.fetchMe(), // 내 정보
        ApiService.fetchMyHazards(), // 내 신고
        ApiService.authHeaders(), // 사진 요청용 헤더
      ]);

      if (!mounted) return;
      setState(() {
        _me = results[0] as Map<String, dynamic>;
        _reportCount = (results[1] as List).length;
        _photoHeaders = results[2] as Map<String, String>;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      setState(() {
        if (msg.contains('로그인이 필요합니다') ||
            msg.contains('다시 로그인해주세요')) {
          _error = '로그인이 필요합니다. \n로그아웃 후 다시 이용해주세요.';
        } else if (e is TimeoutException) {
          _error = '서버 응답이 너무 늦습니다. \n네트워크를 확인해주세요.';
        } else {
          _error = '내 정보를 불러올 수 없습니다. \n서버가 켜져 있나요?';
        }
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 프로필 사진 변경
  void _showPhotoOptions() {
    final hasPhoto = _me?['photo_url'] != null;
    showModalBottomSheet( // 아래에서 올라오는 선택창
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea( // 요즘 폰의 홈 인디케이터 영역을 피한다
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.primary),
              title: const Text('앨범에서 선택'),
              onTap: () {
                Navigator.pop(sheetContext); // 시트를 먼저 닫는다
                _pickAndUpload(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.primary),
              title: const Text('사진 촬영'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickAndUpload(ImageSource.camera);
              },
            ),
            // 사진이 있을 때만 삭제를 보여준다
            if (hasPhoto)
              ListTile(
                leading:
                const Icon(Icons.delete_outline, color: AppColors.danger),
                title: const Text('기본 이미지로',
                    style: TextStyle(color: AppColors.danger)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _deletePhoto();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // 사진 고르고 서버로 전송
  Future<void> _pickAndUpload(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage( // 이미지 선택
      source: source,
      imageQuality: 60, // 이미지 압출률을 60%
      maxWidth: 512, // 이미지의 가로 길이 최대 512px
    );
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      await ApiService.uploadProfilePhoto(File(picked.path));
      if (!mounted) return;
      await _load(); // 업로드가 성공 후 서버에 저장된 최신 프로필 정보 다시 조회해서 photo_url을 받아와야
      _toast('프로필 사진이 변경되었습니다');
    } catch (e) {
      if (!mounted) return;
      _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // 사진 지우기
  Future<void> _deletePhoto() async {
    setState(() => _isUploading = true);
    try {
      await ApiService.deleteProfilePhoto();
      if(!mounted) return;
      await _load();
      _toast('기본 이미지로 변경되었습니다.');
    } catch (e) {
      if(!mounted) return;
      _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if(mounted) setState(() => _isUploading = false);
    }
  }
  void _toast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : null,
      ),
    );
  }


  String _fmtDate(String? v) {
    if (v == null || v.isEmpty) return '-';
    return v.split('T').first;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('내 정보', style: TextStyle(fontSize: 16)),
        actions: [
          IconButton( // 새로고침 버튼
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _isLoading ? null : _load, // null 버튼을 잠금. 연속으로 눌러 요청이 겹치는 것을 막는다
          ),
        ],
      ),
      body: _buildBody(), // 화면의 세 가지 종류 (로딩 중, 오류, 정상)
    );
  }

  Widget _buildBody() {
    if (_isLoading) { // 로딩 중
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) { // 오류 메시지 + [다시시도]
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      );
    }

    final me = _me ?? {};
    final email = (me['email'] ?? '-').toString();
    final name = (me['name'] ?? '').toString();
    final loginType = me['provider'] == 'google' ? '구글' : '이메일';
    final joinDate = _fmtDate(me['created_at'] as String?);

    return SingleChildScrollView( // 단 하나의 자식(Child) 위젯을 감싸서 스크롤할 수 있게 만들어주는 위젯
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 8),
          _buildAvatar(name),
          const SizedBox(height: 10),

          Text(name.isNotEmpty ? name : '이름 없음',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text('사진을 눌러 변경',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.cardBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                _InfoRow('이메일', email, border: true),
                _InfoRow('로그인 방식', loginType, border: true),
                _InfoRow('가입일', joinDate, border: false),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity, // 부모 위젯만큼 가로 너비를 100%로 확장
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text('$_reportCount건',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primaryDark)),
                const SizedBox(height: 2),
                Text('내가 신고한 위험',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.primaryDark)),
              ],
            ),
          ),
        ],
      ),
    );
  }


  // 원형 아바타
  Widget _buildAvatar(String name) {
    final photo = _me?['photo_url'] as String?;
    final hasPhoto = photo != null && _photoHeaders != null;

    return GestureDetector( // 프로필 아바타를 누르면 사진 변경 옵션을 띄운다
      onTap: _isUploading ? null : _showPhotoOptions,
      child: Stack(
        clipBehavior: Clip.none, // 카메라 배지가 원 밖으로 살짝 나가는데 잘리지 않게 보인다
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: AppColors.primaryLight,
            backgroundImage: hasPhoto
                ? NetworkImage( // 인터넷 URL 주소로부터 이미지를 다운로드하여 보여주는 Flutter의 기본 클래스
                  ApiService.profilePhotoUrl(photo),
                  headers: _photoHeaders, // 로그인한 사용자만 접근 가능한
                )
                : null,
            child: hasPhoto
                ? null
                : Text( // 사진이 있으면 NetworkImage, 없으면 이름 첫 글자
                  name.isNotEmpty ? name[0].toUpperCase() : 'U',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primaryDark),
                ),
          ),
          if (_isUploading) // 업로드 중이면 아바타 위에 로딩
            Positioned.fill( // CircleAvatar 전체를 가리도록
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SizedBox(
                    width: 24, height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white),
                  ),
                ),
              ),
            ),
          Positioned( // 오른쪽 아래 카메라 배지
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child:
              const Icon(Icons.camera_alt, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

// 작은 위젯을 클래스로 분리
// 정보 한 줄 (라벨 - 값)
class _InfoRow extends StatelessWidget {

  final String label;
  final String value;
  final bool border;
  const _InfoRow(this.label, this.value, {required this.border});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        border: border
            ? const Border(
            bottom: BorderSide(color: AppColors.cardBorder, width: 0.5))
            : null, // 마지막 항목만 카드 테두리와 겹쳐 두 겹으로 보이는 것 방지
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          Expanded( // 남는 폭을 차지한다
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
