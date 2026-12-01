import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firestore_service.dart';

class SearchHistoryService {
  static const maxEntries = 10;

  static List<String> updatedHistory(Iterable<String> current, String query) {
    final normalizedQuery = query.trim();
    final history = _cleanHistory(current);
    if (normalizedQuery.isEmpty) return history;

    history.removeWhere(
      (entry) => entry.toLowerCase() == normalizedQuery.toLowerCase(),
    );
    history.insert(0, normalizedQuery);
    return history.take(maxEntries).toList();
  }

  DocumentReference<Map<String, dynamic>>? get _userDocument {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return appFirestore.collection('users').doc(uid);
  }

  Future<List<String>> recentSearches() async {
    final userDocument = _userDocument;
    if (userDocument == null) return const [];

    final snapshot = await userDocument.get();
    return _cleanHistory(snapshot.data()?['searchHistory']);
  }

  Future<List<String>> recordSearch(String query) async {
    final normalizedQuery = query.trim();
    final userDocument = _userDocument;
    if (normalizedQuery.isEmpty || userDocument == null) return const [];

    return appFirestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);
      final updatedHistory = SearchHistoryService.updatedHistory(
        _cleanHistory(snapshot.data()?['searchHistory']),
        normalizedQuery,
      );

      transaction.set(userDocument, {
        'searchHistory': updatedHistory,
      }, SetOptions(merge: true));
      return updatedHistory;
    });
  }

  Future<void> clear() async {
    final userDocument = _userDocument;
    if (userDocument == null) return;
    await userDocument.set({
      'searchHistory': const <String>[],
    }, SetOptions(merge: true));
  }

  static List<String> _cleanHistory(Object? value) {
    if (value is! Iterable) return [];
    final seen = <String>{};
    final history = <String>[];
    for (final entry in value.whereType<String>()) {
      final query = entry.trim();
      if (query.isNotEmpty && seen.add(query.toLowerCase())) {
        history.add(query);
        if (history.length == maxEntries) break;
      }
    }
    return history;
  }
}
