// 내 신고 내역
import 'package:flutter/material.dart'; // Android/iOS 스타일의 기본 디자인 UI 요소
import '../theme.dart'; // 앱 전체에 적용할 디자인 시스템
import '../models/hazard.dart';
import '../services/api_service.dart';
import 'chat_screen.dart';

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  List<Hazard> _all = [];
  bool _isLoading = true;
  String? _error;
  String _filter = '전체';

  final _filters = ['전체', '접수', '처리중', '완료'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  // 내 신고만 가져오기
  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await ApiService.fetchMyHazards();
      if (!mounted) return;

      setState(() {
        _all = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      final msg = e.toString();
      setState(() {
        _error = msg.contains('로그인이 필요합니다.')
            ? '로그인이 필요합니다.\n로그아웃 후 다시 로그인해주세요.'
            : '신고 내역을 불러올 수 없습니다.\n서버를 켠 후 다시 시도하세요.';
        _isLoading = false;
      });
    }
  }

  String _fmtDate(String? v) {
    if(v == null || v.isEmpty) return '-';
    return v.split('T').first;
  }

  List<Hazard> get _filtered { // 게터 메서드 - 조건에 따라 목록을 필터링
    if(_filter == '전체') return _all;
    return _all.where((h) => h.status == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.assignment_outlined, size: 18),
            SizedBox(width: 8),
            Text('내 신고 내역', style: TextStyle(fontSize: 15)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended( // AI 고객센터 버튼
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChatScreen()),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.support_agent, size: 20),
        label: const Text('AI 고객센터', style: TextStyle(fontSize: 13)),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            child: Row(
              children: _filters.map((f) {
                final active = _filter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _filter = f),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.primary
                            : Colors.transparent,
                        border: Border.all(
                          color: active
                              ? AppColors.primary
                              : AppColors.cardBorder,
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Text(
                        f,
                        style: TextStyle(
                          fontSize: 12,
                          color: active
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _buildList(),
          ),
        ],
      ),
    );
  }
  Widget _buildList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if(_error != null){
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
    final items = _filtered;
    if (items.isEmpty) {
      return Center(
        child: Text(
          _filter == '전체'
              ? '아직 신고한 내역이 없습니다'
              : '$_filter 상태인 신고가 없습니다',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _reportCard(items[i]),
    );
  }
  Widget _reportCard(Hazard h) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(h.type,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              StatusBadge(h.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '심각도 ${h.severity} · ${_fmtDate(h.createdAt)} · #${h.id}',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}