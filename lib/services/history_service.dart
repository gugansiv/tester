import 'package:hive_flutter/hive_flutter.dart';

class HistoryService {
  final Box _historyBox = Hive.box('search_history');
  static const int _maxHistoryCount = 50; // ✅ Increased limit for better UX

  Box get historyBox => _historyBox;

  // ✅ Enhanced: Add track to history with duplicate handling
  Future<void> addToHistory(Map<String, dynamic> track) async {
    try {
      final String? songId = track['id'];
      if (songId == null || songId.isEmpty) {
        print('⚠️ Cannot add track to history: Invalid track ID');
        return;
      }

      // ✅ Enhanced: Remove existing entry to move it to top
      if (_historyBox.containsKey(songId)) {
        await _historyBox.delete(songId);
        print('🔄 Moved existing track to top of history: ${track['name']}');
      } else {
        print('📝 Added new track to history: ${track['name']}');
      }
      
      // Add timestamp for better tracking
      final trackWithTimestamp = Map<String, dynamic>.from(track);
      trackWithTimestamp['playedAt'] = DateTime.now().millisecondsSinceEpoch;
      
      await _historyBox.put(songId, trackWithTimestamp);

      // ✅ Enhanced: Clean up old entries
      await _cleanupOldHistory();
      
    } catch (e) {
      print('❌ Error adding track to history: $e');
    }
  }

  // ✅ New: Clean up old history entries
  Future<void> _cleanupOldHistory() async {
    if (_historyBox.length > _maxHistoryCount) {
      // Get all entries sorted by timestamp (oldest first)
      final entries = _historyBox.toMap().entries.toList();
      entries.sort((a, b) {
        final aTime = a.value['playedAt'] ?? 0;
        final bTime = b.value['playedAt'] ?? 0;
        return aTime.compareTo(bTime);
      });

      // Remove oldest entries
      final entriesToRemove = entries.take(_historyBox.length - _maxHistoryCount);
      for (var entry in entriesToRemove) {
        await _historyBox.delete(entry.key);
      }
      
      print('🧹 Cleaned up ${entriesToRemove.length} old history entries');
    }
  }

  // ✅ New: Get recent history with limit
  List<Map<String, dynamic>> getRecentHistory({int limit = 20}) {
    try {
      final allHistory = _historyBox.values
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      // Sort by playedAt timestamp (most recent first)
      allHistory.sort((a, b) {
        final aTime = a['playedAt'] ?? 0;
        final bTime = b['playedAt'] ?? 0;
        return bTime.compareTo(aTime);
      });

      return allHistory.take(limit).toList();
    } catch (e) {
      print('❌ Error getting recent history: $e');
      return [];
    }
  }

  // ✅ New: Clear all history
  Future<void> clearHistory() async {
    try {
      await _historyBox.clear();
      print('🗑️ Cleared all search history');
    } catch (e) {
      print('❌ Error clearing history: $e');
    }
  }

  // ✅ New: Remove specific track from history
  Future<void> removeFromHistory(String trackId) async {
    try {
      if (_historyBox.containsKey(trackId)) {
        await _historyBox.delete(trackId);
        print('🗑️ Removed track from history: $trackId');
      }
    } catch (e) {
      print('❌ Error removing track from history: $e');
    }
  }

  // ✅ New: Get history count
  int get historyCount => _historyBox.length;

  // ✅ New: Check if track exists in history
  bool isInHistory(String trackId) {
    return _historyBox.containsKey(trackId);
  }
}
