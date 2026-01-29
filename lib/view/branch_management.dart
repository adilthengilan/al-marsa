import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// ========== COLLECTION MODEL ==========
class Collection {
  final String id;
  final double amount;
  final String collectionType; // 'cash', 'card', 'kuri', 'expense', 'market'
  final DateTime date;
  final String? notes;

  Collection({
    required this.id,
    required this.amount,
    required this.collectionType,
    required this.date,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'amount': amount,
      'collectionType': collectionType,
      'date': Timestamp.fromDate(date),
      'notes': notes,
    };
  }

  factory Collection.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Collection(
      id: doc.id,
      amount: (data['amount'] ?? 0).toDouble(),
      collectionType: data['collectionType'] ?? 'cash',
      date: (data['date'] as Timestamp).toDate(),
      notes: data['notes'],
    );
  }
}

// ========== COLLECTION SERVICE ==========
class CollectionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get collections by type
  Stream<List<Collection>> getCollectionsByType(String type) {
    return _firestore
        .collection('collections')
        .where('collectionType', isEqualTo: type)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Collection.fromFirestore(doc))
              .toList(),
        );
  }

  // Get all collections
  Stream<List<Collection>> getAllCollections() {
    return _firestore
        .collection('collections')
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Collection.fromFirestore(doc))
              .toList(),
        );
  }

  // Add collection
  Future<void> addCollection(Collection collection) async {
    try {
      await _firestore.collection('collections').add(collection.toMap());
    } catch (e) {
      throw Exception('Failed to add collection: $e');
    }
  }

  // Update collection
  Future<void> updateCollection(Collection collection) async {
    try {
      await _firestore
          .collection('collections')
          .doc(collection.id)
          .update(collection.toMap());
    } catch (e) {
      throw Exception('Failed to update collection: $e');
    }
  }

  // Delete collection
  Future<void> deleteCollection(String id) async {
    try {
      await _firestore.collection('collections').doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete collection: $e');
    }
  }

  // Get statistics by type
  Future<double> getTotalByType(String type) async {
    try {
      final snapshot = await _firestore
          .collection('collections')
          .where('collectionType', isEqualTo: type)
          .get();

      double total = 0;
      for (var doc in snapshot.docs) {
        final collection = Collection.fromFirestore(doc);
        total += collection.amount;
      }
      return total;
    } catch (e) {
      return 0;
    }
  }

  // Get overall statistics
  Future<Map<String, double>> getStatistics() async {
    try {
      final snapshot = await _firestore.collection('collections').get();

      Map<String, double> stats = {
        'cash': 0,
        'card': 0,
        'kuri': 0,
        'expense': 0,
        'market': 0,
      };

      for (var doc in snapshot.docs) {
        final collection = Collection.fromFirestore(doc);
        stats[collection.collectionType] =
            (stats[collection.collectionType] ?? 0) + collection.amount;
      }

      return stats;
    } catch (e) {
      return {'cash': 0, 'card': 0, 'kuri': 0, 'expense': 0, 'market': 0};
    }
  }
}

// ========== MAIN COLLECTIONS PAGE ==========
class CollectionsPage extends StatefulWidget {
  const CollectionsPage({super.key});

  @override
  State<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends State<CollectionsPage> {
  final CollectionService _collectionService = CollectionService();

  late final Stream<List<Collection>> _collectionsStream;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SingleChildScrollView(
        child: Column(children: [_buildHeader(), _buildCollectionTypeBoxes()]),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6A1B9A), Color(0xFF8E24AA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withOpacity(0.3),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white,
                size: 32,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Collections',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Manage your payments',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionTypeBoxes() {
    return FutureBuilder<Map<String, double>>(
      future: _collectionService.getStatistics(),
      builder: (context, snapshot) {
        final stats =
            snapshot.data ??
            {'cash': 0, 'card': 0, 'kuri': 0, 'expense': 0, 'market': 0};

        return Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildTypeBox(
                      'Cash',
                      'cash',
                      stats['cash']!,
                      Icons.payments_rounded,
                      [Color(0xFF4CAF50), Color(0xFF388E3C)],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildTypeBox(
                      'Card',
                      'card',
                      stats['card']!,
                      Icons.credit_card_rounded,
                      [Color(0xFF2196F3), Color(0xFF1976D2)],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildTypeBox(
                      'Kuri',
                      'kuri',
                      stats['kuri']!,
                      Icons.account_balance_rounded,
                      [Color(0xFF9C27B0), Color(0xFF7B1FA2)],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildTypeBox(
                      'Expense',
                      'expense',
                      stats['expense']!,
                      Icons.shopping_cart_rounded,
                      [Color(0xFFFF5722), Color(0xFFE64A19)],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              _buildTypeBox(
                'Market',
                'market',
                stats['market']!,
                Icons.store_rounded,
                [Color(0xFFFF9800), Color(0xFFF57C00)],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTypeBox(
    String label,
    String type,
    double amount,
    IconData icon,
    List<Color> gradient,
  ) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CollectionDetailsPage(
              type: type,
              label: label,
              icon: icon,
              gradient: gradient,
            ),
          ),
        );
      },
      child: Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradient),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: gradient[0].withOpacity(0.3),
              blurRadius: 15,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 40),
            SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'AED ${amount.toStringAsFixed(2)}',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'View Details',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ========== COLLECTION DETAILS PAGE ==========
class CollectionDetailsPage extends StatefulWidget {
  final String type;
  final String label;
  final IconData icon;
  final List<Color> gradient;

  const CollectionDetailsPage({
    super.key,
    required this.type,
    required this.label,
    required this.icon,
    required this.gradient,
  });

  @override
  State<CollectionDetailsPage> createState() => _CollectionDetailsPageState();
}

class _CollectionDetailsPageState extends State<CollectionDetailsPage> {
  final CollectionService _collectionService = CollectionService();
  final TextEditingController _searchController = TextEditingController();
  late final Stream<List<Collection>> _collectionsStream;

  String _searchQuery = '';
  String _sortBy = 'date'; // 'date', 'amount', 'name'
  DateTime? _selectedDate;
  @override
  void initState() {
    super.initState();
    _collectionsStream = _collectionService.getCollectionsByType(widget.type);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(widget.label),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: widget.gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildSearchAndFilters(),
          Expanded(child: _buildCollectionsList()),
        ],
      ),
      floatingActionButton: _buildFloatingActionButton(),
    );
  }

  Widget _buildSearchAndFilters() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: widget.gradient),
        boxShadow: [
          BoxShadow(
            color: widget.gradient[0].withOpacity(0.3),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: EdgeInsets.all(20),
      child: Column(
        children: [
          // Search Bar
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
              decoration: InputDecoration(
                hintText: 'Search entries...',
                prefixIcon: Icon(Icons.search, color: widget.gradient[0]),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
              ),
            ),
          ),
          SizedBox(height: 16),
          // Filters
          Row(
            children: [
              // Date Filter
              Expanded(
                child: InkWell(
                  onTap: _selectDate,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: _selectedDate != null
                          ? Colors.white
                          : Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: _selectedDate != null
                              ? widget.gradient[0]
                              : Colors.white,
                        ),
                        SizedBox(width: 8),
                        Text(
                          _selectedDate != null
                              ? DateFormat(
                                  'MMM dd, yyyy',
                                ).format(_selectedDate!)
                              : 'Filter by Date',
                          style: TextStyle(
                            color: _selectedDate != null
                                ? widget.gradient[0]
                                : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_selectedDate != null) ...[
                          SizedBox(width: 4),
                          GestureDetector(
                            onTap: () {
                              setState(() => _selectedDate = null);
                            },
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: widget.gradient[0],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              // Sort Button
              PopupMenuButton<String>(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.sort_rounded,
                        color: widget.gradient[0],
                        size: 16,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Sort',
                        style: TextStyle(
                          color: widget.gradient[0],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'date', child: Text('By Date')),
                  PopupMenuItem(value: 'amount', child: Text('By Amount')),
                ],
                onSelected: (value) {
                  setState(() => _sortBy = value);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionsList() {
    return SizedBox(
      width: MediaQuery.of(context).size.width / 1,
      child: StreamBuilder<List<Collection>>(
        stream: _collectionsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: widget.gradient[0]),
            );
          }

          if (snapshot.hasError) {
            print(snapshot.error);
            // 🔥 SHOW REAL ERROR
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  snapshot.error.toString(),
                  style: TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return Center(child: Text('No data snapshot'));
          }

          final raw = snapshot.data!;

          if (raw.isEmpty) {
            return _buildEmptyState();
          }

          var collections = List<Collection>.from(raw);

          // Search
          final q = _searchQuery.trim().toLowerCase();
          if (q.isNotEmpty) {
            collections = collections.where((c) {
              return (c.notes ?? '').toLowerCase().contains(q);
            }).toList();
          }

          // Date filter
          if (_selectedDate != null) {
            final selected = _selectedDate!;
            collections = collections.where((c) {
              final d = c.date.toLocal();
              return d.year == selected.year &&
                  d.month == selected.month &&
                  d.day == selected.day;
            }).toList();
          }

          // Sorting
          if (_sortBy == 'amount') {
            collections.sort((a, b) => b.amount.compareTo(a.amount));
          }

          if (collections.isEmpty) {
            return Center(
              child: Text(
                'No results after filters',
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(20),
            itemCount: collections.length,
            itemBuilder: (context, index) {
              return _buildCollectionCard(collections[index], index);
            },
          );
        },
      ),
    );
  }

  Widget _buildCollectionCard(Collection collection, int index) {
    return TweenAnimationBuilder(
      duration: Duration(milliseconds: 300 + (index * 50)),
      tween: Tween<double>(begin: 0, end: 1),
      builder: (context, double value, child) {
        return Transform.translate(
          offset: Offset(0, (1 - value) * 20),
          child: Opacity(
            opacity: value,
            child: Container(
              margin: EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.white, widget.gradient[0].withOpacity(0.1)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.gradient[0].withOpacity(0.2),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.gradient[0].withOpacity(0.1),
                    blurRadius: 15,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: InkWell(
                onTap: () => _showCollectionDetails(collection),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // Icon
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: widget.gradient),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              widget.icon,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat(
                                    'MMMM dd, yyyy',
                                  ).format(collection.date),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gradient[0],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  DateFormat('hh:mm a').format(collection.date),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: widget.gradient[0].withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  widget.icon,
                                  color: widget.gradient[0],
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  widget.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gradient[0],
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'AED ${collection.amount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: widget.gradient[0],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (collection.notes != null &&
                          collection.notes!.isNotEmpty) ...[
                        SizedBox(height: 12),
                        Container(
                          padding: EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.note_rounded,
                                size: 16,
                                color: Colors.grey[600],
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  collection.notes!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[700],
                                    fontStyle: FontStyle.italic,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _showEditCollectionDialog(collection),
                              icon: Icon(Icons.edit_rounded, size: 16),
                              label: Text('Edit'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: widget.gradient[0],
                                side: BorderSide(color: widget.gradient[0]),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _confirmDeleteCollection(collection),
                              icon: Icon(Icons.delete_rounded, size: 16),
                              label: Text('Delete'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: widget.gradient[0].withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.icon,
              size: 80,
              color: widget.gradient[0].withOpacity(0.5),
            ),
          ),
          SizedBox(height: 24),
          Text(
            'No ${widget.label} Records',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Add your first ${widget.label.toLowerCase()} entry',
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: widget.gradient),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: widget.gradient[0].withOpacity(0.4),
            blurRadius: 15,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        onPressed: () => _showAddCollectionDialog(),
        backgroundColor: Colors.transparent,
        elevation: 0,
        icon: Icon(Icons.add_rounded, size: 28),
        label: Text(
          'Add ${widget.label}',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _showCollectionDetails(Collection collection) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 80, color: widget.gradient[0]),
              SizedBox(height: 16),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: widget.gradient[0],
                ),
              ),
              SizedBox(height: 8),
              Text(
                'AED ${collection.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: widget.gradient[0],
                ),
              ),
              SizedBox(height: 16),
              Chip(
                label: Text(
                  DateFormat('MMMM dd, yyyy').format(collection.date),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: widget.gradient[0],
              ),
              SizedBox(height: 8),
              Text(
                DateFormat('hh:mm a').format(collection.date),
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
              if (collection.notes != null && collection.notes!.isNotEmpty) ...[
                SizedBox(height: 16),
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    collection.notes!,
                    style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                  ),
                ),
              ],
              SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.gradient[0],
                  padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddCollectionDialog() {
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: widget.gradient),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.add, color: Colors.white),
              ),
              SizedBox(width: 12),
              Text('Add ${widget.label}'),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Date Picker
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: widget.gradient[0].withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: widget.gradient[0].withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            color: widget.gradient[0],
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Date',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  DateFormat(
                                    'MMMM dd, yyyy',
                                  ).format(selectedDate),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gradient[0],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  // Time Picker
                  // InkWell(
                  //   onTap: () async {
                  //     final picked = await showTimePicker(
                  //       context: context,
                  //       initialTime: selectedTime,
                  //     );
                  //     if (picked != null) {
                  //       setDialogState(() {
                  //         selectedTime = picked;
                  //       });
                  //     }
                  //   },
                  //   child: Container(
                  //     padding: EdgeInsets.all(16),
                  //     decoration: BoxDecoration(
                  //       color: widget.gradient[0].withOpacity(0.1),
                  //       borderRadius: BorderRadius.circular(15),
                  //       border: Border.all(
                  //         color: widget.gradient[0].withOpacity(0.3),
                  //         width: 2,
                  //       ),
                  //     ),
                  //     child: Row(
                  //       children: [
                  //         Icon(
                  //           Icons.access_time_rounded,
                  //           color: widget.gradient[0],
                  //         ),
                  //         SizedBox(width: 12),
                  //         Expanded(
                  //           child: Column(
                  //             crossAxisAlignment: CrossAxisAlignment.start,
                  //             children: [
                  //               Text(
                  //                 'Time',
                  //                 style: TextStyle(
                  //                   fontSize: 12,
                  //                   color: Colors.grey[600],
                  //                 ),
                  //               ),
                  //               SizedBox(height: 4),
                  //               Text(
                  //                 selectedTime.format(context),
                  //                 style: TextStyle(
                  //                   fontSize: 16,
                  //                   fontWeight: FontWeight.w700,
                  //                   color: widget.gradient[0],
                  //                 ),
                  //               ),
                  //             ],
                  //           ),
                  //         ),
                  //       ],
                  //     ),
                  //   ),
                  // ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: amountController,
                    decoration: InputDecoration(
                      labelText: 'Amount (AED)',
                      prefixIcon: Icon(Icons.attach_money),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value?.isEmpty ?? true) return 'Required';
                      if (double.tryParse(value!) == null) {
                        return 'Enter valid amount';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: notesController,
                    decoration: InputDecoration(
                      labelText: 'Notes (Optional)',
                      prefixIcon: Icon(Icons.note),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  // Combine selected date and time
                  final fullDateTime = DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedTime.hour,
                    selectedTime.minute,
                  );

                  final collection = Collection(
                    id: '',
                    amount: double.parse(amountController.text),
                    collectionType: widget.type,
                    date: fullDateTime,
                    notes: notesController.text.isEmpty
                        ? null
                        : notesController.text,
                  );

                  try {
                    await _collectionService.addCollection(collection);
                    if (context.mounted) Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${widget.label} added successfully!'),
                        backgroundColor: widget.gradient[0],
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to add: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.gradient[0],
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditCollectionDialog(Collection collection) {
    final amountController = TextEditingController(
      text: collection.amount.toString(),
    );
    final notesController = TextEditingController(text: collection.notes ?? '');
    DateTime selectedDate = collection.date;
    TimeOfDay selectedTime = TimeOfDay(
      hour: collection.date.hour,
      minute: collection.date.minute,
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: widget.gradient),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.edit, color: Colors.white),
              ),
              SizedBox(width: 12),
              Text('Edit ${widget.label}'),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Date Picker
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: widget.gradient[0].withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: widget.gradient[0].withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            color: widget.gradient[0],
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Date',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  DateFormat(
                                    'MMMM dd, yyyy',
                                  ).format(selectedDate),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gradient[0],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  // Time Picker
                  InkWell(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedTime = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: widget.gradient[0].withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: widget.gradient[0].withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            color: widget.gradient[0],
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Time',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  selectedTime.format(context),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gradient[0],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: amountController,
                    decoration: InputDecoration(
                      labelText: 'Amount (AED)',
                      prefixIcon: Icon(Icons.attach_money),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value?.isEmpty ?? true) return 'Required';
                      if (double.tryParse(value!) == null) {
                        return 'Enter valid amount';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: notesController,
                    decoration: InputDecoration(
                      labelText: 'Notes (Optional)',
                      prefixIcon: Icon(Icons.note),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  // Combine selected date and time
                  final fullDateTime = DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedTime.hour,
                    selectedTime.minute,
                  );

                  final updatedCollection = Collection(
                    id: collection.id,
                    amount: double.parse(amountController.text),
                    collectionType: widget.type,
                    date: fullDateTime,
                    notes: notesController.text.isEmpty
                        ? null
                        : notesController.text,
                  );

                  try {
                    await _collectionService.updateCollection(
                      updatedCollection,
                    );
                    if (context.mounted) Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${widget.label} updated successfully!'),
                        backgroundColor: widget.gradient[0],
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to update: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.gradient[0],
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCollection(Collection collection) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete ${widget.label}'),
        content: Text(
          'Are you sure you want to delete this ${widget.label.toLowerCase()} entry of AED ${collection.amount.toStringAsFixed(2)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _collectionService.deleteCollection(collection.id);
                if (context.mounted) Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${widget.label} deleted successfully!'),
                    backgroundColor: widget.gradient[0],
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to delete: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Delete'),
          ),
        ],
      ),
    );
  }
}
