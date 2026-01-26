import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

// ========== COLLECTION MODEL ==========
class Collection {
  final String id;
  final String customerName;
  final double amount;
  final String paymentMethod; // 'cash' or 'card'
  final bool isReceived;
  final DateTime date;
  final String? imageUrl;
  final String? notes;

  Collection({
    required this.id,
    required this.customerName,
    required this.amount,
    required this.paymentMethod,
    required this.isReceived,
    required this.date,
    this.imageUrl,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'customerName': customerName,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'isReceived': isReceived,
      'date': Timestamp.fromDate(date),
      'imageUrl': imageUrl,
      'notes': notes,
    };
  }

  factory Collection.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Collection(
      id: doc.id,
      customerName: data['customerName'] ?? '',
      amount: (data['amount'] ?? 0).toDouble(),
      paymentMethod: data['paymentMethod'] ?? 'cash',
      isReceived: data['isReceived'] ?? false,
      date: (data['date'] as Timestamp).toDate(),
      imageUrl: data['imageUrl'],
      notes: data['notes'],
    );
  }
}

// ========== COLLECTION SERVICE ==========
class CollectionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Get all collections
  Stream<List<Collection>> getCollections() {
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
  Future<void> addCollection(Collection collection, File? imageFile) async {
    try {
      String? imageUrl;

      // Upload image if provided
      if (imageFile != null) {
        imageUrl = await _uploadImage(imageFile);
      }

      await _firestore.collection('collections').add({
        ...collection.toMap(),
        'imageUrl': imageUrl,
      });
    } catch (e) {
      throw Exception('Failed to add collection: $e');
    }
  }

  // Update collection
  Future<void> updateCollection(
    Collection collection,
    File? newImageFile,
  ) async {
    try {
      String? imageUrl = collection.imageUrl;

      // Upload new image if provided
      if (newImageFile != null) {
        // Delete old image if exists
        if (collection.imageUrl != null) {
          await _deleteImage(collection.imageUrl!);
        }
        imageUrl = await _uploadImage(newImageFile);
      }

      await _firestore.collection('collections').doc(collection.id).update({
        ...collection.toMap(),
        'imageUrl': imageUrl,
      });
    } catch (e) {
      throw Exception('Failed to update collection: $e');
    }
  }

  // Delete collection
  Future<void> deleteCollection(String id, String? imageUrl) async {
    try {
      // Delete image if exists
      if (imageUrl != null) {
        await _deleteImage(imageUrl);
      }

      await _firestore.collection('collections').doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete collection: $e');
    }
  }

  // Upload image to Firebase Storage
  Future<String> _uploadImage(File imageFile) async {
    try {
      String fileName = DateTime.now().millisecondsSinceEpoch.toString();
      Reference ref = _storage.ref().child('collection_images/$fileName');
      await ref.putFile(imageFile);
      return await ref.getDownloadURL();
    } catch (e) {
      throw Exception('Failed to upload image: $e');
    }
  }

  // Delete image from Firebase Storage
  Future<void> _deleteImage(String imageUrl) async {
    try {
      Reference ref = _storage.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      print('Error deleting image: $e');
    }
  }

  // Get statistics
  Future<Map<String, double>> getStatistics() async {
    try {
      final snapshot = await _firestore.collection('collections').get();

      double totalAmount = 0;
      double receivedAmount = 0;
      double pendingAmount = 0;
      double cashAmount = 0;
      double cardAmount = 0;

      for (var doc in snapshot.docs) {
        final collection = Collection.fromFirestore(doc);
        totalAmount += collection.amount;

        if (collection.isReceived) {
          receivedAmount += collection.amount;
          if (collection.paymentMethod == 'cash') {
            cashAmount += collection.amount;
          } else {
            cardAmount += collection.amount;
          }
        } else {
          pendingAmount += collection.amount;
        }
      }

      return {
        'total': totalAmount,
        'received': receivedAmount,
        'pending': pendingAmount,
        'cash': cashAmount,
        'card': cardAmount,
      };
    } catch (e) {
      return {'total': 0, 'received': 0, 'pending': 0, 'cash': 0, 'card': 0};
    }
  }
}

// ========== COLLECTIONS PAGE ==========
class CollectionsPage extends StatefulWidget {
  const CollectionsPage({super.key});

  @override
  State<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends State<CollectionsPage> {
  final CollectionService _collectionService = CollectionService();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all', 'received', 'pending'
  String _paymentFilter = 'all'; // 'all', 'cash', 'card'
  String _sortBy = 'date'; // 'date', 'amount', 'name'
  DateTime? _selectedDate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildHeader(),
            _buildStatistics(),
            _buildFilters(),
            _buildCollectionsList(),
          ],
        ),
      ),
      floatingActionButton: _buildFloatingActionButton(),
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
          SizedBox(height: 16),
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
                hintText: 'Search by customer name...',
                prefixIcon: Icon(Icons.search, color: Color(0xFF6A1B9A)),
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
        ],
      ),
    );
  }

  Widget _buildStatistics() {
    return FutureBuilder<Map<String, double>>(
      future: _collectionService.getStatistics(),
      builder: (context, snapshot) {
        final stats =
            snapshot.data ??
            {'total': 0, 'received': 0, 'pending': 0, 'cash': 0, 'card': 0};

        return Container(
          margin: EdgeInsets.all(20),
          padding: EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, Colors.purple[50]!],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.purple.withOpacity(0.1),
                blurRadius: 15,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Total',
                      'AED ${stats['total']!.toStringAsFixed(2)}',
                      Icons.account_balance_wallet_rounded,
                      [Color(0xFF6A1B9A), Color(0xFF8E24AA)],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Received',
                      'AED ${stats['received']!.toStringAsFixed(2)}',
                      Icons.check_circle_rounded,
                      [Color(0xFF4CAF50), Color(0xFF388E3C)],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Pending',
                      'AED ${stats['pending']!.toStringAsFixed(2)}',
                      Icons.pending_rounded,
                      [Color(0xFFFF9800), Color(0xFFF57C00)],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Cash',
                      'AED ${stats['cash']!.toStringAsFixed(2)}',
                      Icons.payments_rounded,
                      [Color(0xFF2196F3), Color(0xFF1976D2)],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Card',
                      'AED ${stats['card']!.toStringAsFixed(2)}',
                      Icons.credit_card_rounded,
                      [Color(0xFF9C27B0), Color(0xFF7B1FA2)],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    List<Color> gradient,
  ) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradient),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradient[0].withOpacity(0.3),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 24),
          SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Status:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.purple[900],
                ),
              ),
              SizedBox(width: 12),
              _buildFilterChip('All', 'all', _statusFilter, (value) {
                setState(() => _statusFilter = value);
              }),
              _buildFilterChip('Received', 'received', _statusFilter, (value) {
                setState(() => _statusFilter = value);
              }),
              _buildFilterChip('Pending', 'pending', _statusFilter, (value) {
                setState(() => _statusFilter = value);
              }),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Payment:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.purple[900],
                ),
              ),
              SizedBox(width: 12),
              _buildFilterChip('All', 'all', _paymentFilter, (value) {
                setState(() => _paymentFilter = value);
              }),
              _buildFilterChip('Cash', 'cash', _paymentFilter, (value) {
                setState(() => _paymentFilter = value);
              }),
              _buildFilterChip('Card', 'card', _paymentFilter, (value) {
                setState(() => _paymentFilter = value);
              }),
              Spacer(),
              // Date Filter
              InkWell(
                onTap: _selectDate,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _selectedDate != null
                        ? Color(0xFF6A1B9A)
                        : Colors.purple[50],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Color(0xFF6A1B9A), width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: _selectedDate != null
                            ? Colors.white
                            : Color(0xFF6A1B9A),
                      ),
                      if (_selectedDate != null) ...[
                        SizedBox(width: 6),
                        Text(
                          DateFormat('MMM dd').format(_selectedDate!),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 4),
                        GestureDetector(
                          onTap: () {
                            setState(() => _selectedDate = null);
                          },
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8),
              // Sort Button
              PopupMenuButton<String>(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF6A1B9A), Color(0xFF8E24AA)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.sort_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 4),
                      Text(
                        'Sort',
                        style: TextStyle(
                          color: Colors.white,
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
                  PopupMenuItem(value: 'name', child: Text('By Name')),
                ],
                onSelected: (value) {
                  setState(() => _sortBy = value);
                },
              ),
            ],
          ),
          SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    String label,
    String value,
    String currentFilter,
    Function(String) onTap,
  ) {
    final isSelected = currentFilter == value;
    return GestureDetector(
      onTap: () => onTap(value),
      child: Container(
        margin: EdgeInsets.only(right: 8),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(colors: [Color(0xFF6A1B9A), Color(0xFF8E24AA)])
              : null,
          color: isSelected ? null : Colors.purple[50],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? Color(0xFF6A1B9A)
                : Color(0xFF6A1B9A).withOpacity(0.3),
            width: isSelected ? 0 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Color(0xFF6A1B9A),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionsList() {
    return Container(
      width: MediaQuery.of(context).size.width / 1,
      // height: 1000,
      child: StreamBuilder<List<Collection>>(
        stream: _collectionService.getCollections(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: Color(0xFF6A1B9A)),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState();
          }

          var collections = snapshot.data!;

          // Apply search filter
          if (_searchQuery.isNotEmpty) {
            collections = collections
                .where(
                  (c) => c.customerName.toLowerCase().contains(_searchQuery),
                )
                .toList();
          }

          // Apply status filter
          if (_statusFilter != 'all') {
            collections = collections
                .where((c) => c.isReceived == (_statusFilter == 'received'))
                .toList();
          }

          // Apply payment filter
          if (_paymentFilter != 'all') {
            collections = collections
                .where((c) => c.paymentMethod == _paymentFilter)
                .toList();
          }

          // Apply date filter
          if (_selectedDate != null) {
            collections = collections.where((c) {
              return c.date.year == _selectedDate!.year &&
                  c.date.month == _selectedDate!.month &&
                  c.date.day == _selectedDate!.day;
            }).toList();
          }

          // Apply sorting
          if (_sortBy == 'amount') {
            collections.sort((a, b) => b.amount.compareTo(a.amount));
          } else if (_sortBy == 'name') {
            collections.sort(
              (a, b) => a.customerName.compareTo(b.customerName),
            );
          }

          if (collections.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
                  SizedBox(height: 16),
                  Text(
                    'No collections found',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
    final statusColor = collection.isReceived
        ? Color(0xFF4CAF50)
        : Color(0xFFFF9800);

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
                  colors: [Colors.white, Colors.purple[50]!],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: statusColor.withOpacity(0.2),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: statusColor.withOpacity(0.1),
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
                          // Image or Icon
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF6A1B9A), Color(0xFF8E24AA)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              image: collection.imageUrl != null
                                  ? DecorationImage(
                                      image: NetworkImage(collection.imageUrl!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: collection.imageUrl == null
                                ? Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  )
                                : null,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  collection.customerName,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.purple[900],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  DateFormat(
                                    'MMM dd, yyyy • hh:mm a',
                                  ).format(collection.date),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  statusColor,
                                  statusColor.withOpacity(0.8),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              collection.isReceived ? 'RECEIVED' : 'PENDING',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.purple[50],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  collection.paymentMethod == 'cash'
                                      ? Icons.payments_rounded
                                      : Icons.credit_card_rounded,
                                  color: Color(0xFF6A1B9A),
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  collection.paymentMethod == 'cash'
                                      ? 'Cash'
                                      : 'Card',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.purple[900],
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'AED ${collection.amount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF6A1B9A),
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
                                foregroundColor: Color(0xFF6A1B9A),
                                side: BorderSide(color: Color(0xFF6A1B9A)),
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
              color: Colors.purple[50],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.account_balance_wallet_rounded,
              size: 80,
              color: Colors.purple[300],
            ),
          ),
          SizedBox(height: 24),
          Text(
            'No Collections Yet',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Add your first collection to get started',
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6A1B9A), Color(0xFF8E24AA)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withOpacity(0.4),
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
          'Add Collection',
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
              if (collection.imageUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    collection.imageUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              SizedBox(height: 16),
              Text(
                collection.customerName,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.purple[900],
                ),
              ),
              SizedBox(height: 8),
              Text(
                'AED ${collection.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF6A1B9A),
                ),
              ),
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Chip(
                    label: Text(
                      collection.paymentMethod.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: Color(0xFF6A1B9A),
                  ),
                  SizedBox(width: 8),
                  Chip(
                    label: Text(
                      collection.isReceived ? 'RECEIVED' : 'PENDING',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: collection.isReceived
                        ? Color(0xFF4CAF50)
                        : Color(0xFFFF9800),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                DateFormat('MMMM dd, yyyy • hh:mm a').format(collection.date),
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
                  backgroundColor: Color(0xFF6A1B9A),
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
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    String paymentMethod = 'cash';
    bool isReceived = false;
    File? imageFile;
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
                  color: Colors.purple[100],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.add, color: Color(0xFF6A1B9A)),
              ),
              SizedBox(width: 12),
              Text('Add Collection'),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Image Picker
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final pickedFile = await picker.pickImage(
                        source: ImageSource.gallery,
                      );
                      if (pickedFile != null) {
                        setDialogState(() {
                          imageFile = File(pickedFile.path);
                        });
                      }
                    },
                    child: Container(
                      height: 120,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.purple[50],
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Color(0xFF6A1B9A).withOpacity(0.3),
                          width: 2,
                        ),
                        image: imageFile != null
                            ? DecorationImage(
                                image: FileImage(imageFile!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: imageFile == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_rounded,
                                  size: 40,
                                  color: Color(0xFF6A1B9A),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Add Image (Optional)',
                                  style: TextStyle(
                                    color: Color(0xFF6A1B9A),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            )
                          : null,
                    ),
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Customer Name',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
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
                    maxLines: 2,
                  ),
                  SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    padding: EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment Method',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<String>(
                                title: Text('Cash'),
                                value: 'cash',
                                groupValue: paymentMethod,
                                onChanged: (value) {
                                  setDialogState(() {
                                    paymentMethod = value!;
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                title: Text('Card'),
                                value: 'card',
                                groupValue: paymentMethod,
                                onChanged: (value) {
                                  setDialogState(() {
                                    paymentMethod = value!;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                  SwitchListTile(
                    title: Text('Payment Status'),
                    subtitle: Text(isReceived ? 'Received' : 'Pending'),
                    value: isReceived,
                    onChanged: (value) {
                      setDialogState(() {
                        isReceived = value;
                      });
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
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
                  final collection = Collection(
                    id: '',
                    customerName: nameController.text,
                    amount: double.parse(amountController.text),
                    paymentMethod: paymentMethod,
                    isReceived: isReceived,
                    date: DateTime.now(),
                    notes: notesController.text.isEmpty
                        ? null
                        : notesController.text,
                  );

                  try {
                    await _collectionService.addCollection(
                      collection,
                      imageFile,
                    );
                    if (context.mounted) Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Collection added successfully!'),
                        backgroundColor: Color(0xFF4CAF50),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to add collection: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF6A1B9A),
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
    final nameController = TextEditingController(text: collection.customerName);
    final amountController = TextEditingController(
      text: collection.amount.toString(),
    );
    final notesController = TextEditingController(text: collection.notes ?? '');
    String paymentMethod = collection.paymentMethod;
    bool isReceived = collection.isReceived;
    File? newImageFile;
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
                  color: Colors.purple[100],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.edit, color: Color(0xFF6A1B9A)),
              ),
              SizedBox(width: 12),
              Text('Edit Collection'),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Image Picker
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final pickedFile = await picker.pickImage(
                        source: ImageSource.gallery,
                      );
                      if (pickedFile != null) {
                        setDialogState(() {
                          newImageFile = File(pickedFile.path);
                        });
                      }
                    },
                    child: Container(
                      height: 120,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.purple[50],
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Color(0xFF6A1B9A).withOpacity(0.3),
                          width: 2,
                        ),
                        image: newImageFile != null
                            ? DecorationImage(
                                image: FileImage(newImageFile!),
                                fit: BoxFit.cover,
                              )
                            : collection.imageUrl != null
                            ? DecorationImage(
                                image: NetworkImage(collection.imageUrl!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: newImageFile == null && collection.imageUrl == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_rounded,
                                  size: 40,
                                  color: Color(0xFF6A1B9A),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Add Image (Optional)',
                                  style: TextStyle(
                                    color: Color(0xFF6A1B9A),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            )
                          : null,
                    ),
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Customer Name',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Required' : null,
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
                    maxLines: 2,
                  ),
                  SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    padding: EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment Method',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<String>(
                                title: Text('Cash'),
                                value: 'cash',
                                groupValue: paymentMethod,
                                onChanged: (value) {
                                  setDialogState(() {
                                    paymentMethod = value!;
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                title: Text('Card'),
                                value: 'card',
                                groupValue: paymentMethod,
                                onChanged: (value) {
                                  setDialogState(() {
                                    paymentMethod = value!;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                  SwitchListTile(
                    title: Text('Payment Status'),
                    subtitle: Text(isReceived ? 'Received' : 'Pending'),
                    value: isReceived,
                    onChanged: (value) {
                      setDialogState(() {
                        isReceived = value;
                      });
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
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
                  final updatedCollection = Collection(
                    id: collection.id,
                    customerName: nameController.text,
                    amount: double.parse(amountController.text),
                    paymentMethod: paymentMethod,
                    isReceived: isReceived,
                    date: collection.date,
                    imageUrl: collection.imageUrl,
                    notes: notesController.text.isEmpty
                        ? null
                        : notesController.text,
                  );

                  try {
                    await _collectionService.updateCollection(
                      updatedCollection,
                      newImageFile,
                    );
                    if (context.mounted) Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Collection updated successfully!'),
                        backgroundColor: Color(0xFF4CAF50),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to update collection: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF6A1B9A),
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
        title: Text('Delete Collection'),
        content: Text(
          'Are you sure you want to delete the collection for "${collection.customerName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _collectionService.deleteCollection(
                  collection.id,
                  collection.imageUrl,
                );
                if (context.mounted) Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Collection deleted successfully!'),
                    backgroundColor: Color(0xFF4CAF50),
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to delete collection: $e'),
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
