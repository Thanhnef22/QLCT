import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../data/sync_engine.dart';

/// Báo dữ liệu trên máy chưa đồng bộ được; app vẫn dùng bình thường.
class CacheStatusBanner extends StatelessWidget {
  const CacheStatusBanner(this.state, {super.key});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Row(
        children: [
          Icon(
            state == SyncState.failed
                ? Icons.sync_problem_rounded
                : Icons.cloud_off_outlined,
            size: 20,
            color: colors.onTertiaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              state == SyncState.failed
                  ? 'Đồng bộ gặp lỗi. Dữ liệu vẫn được lưu trên máy và sẽ tự thử lại.'
                  : 'Đang chờ kết nối. Thay đổi được lưu trên máy và sẽ tự đồng bộ.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
