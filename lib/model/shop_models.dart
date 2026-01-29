import 'package:cloud_firestore/cloud_firestore.dart';

class Shop {
  final String id;
  final String name;
  final String location;
  final String phone;
  final DateTime createdAt;

  Shop({
    required this.id,
    required this.name,
    required this.location,
    required this.phone,
    required this.createdAt,
  });

  factory Shop.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Shop(
      id: doc.id,
      name: data['name'] ?? '',
      location: data['location'] ?? '',
      phone: data['phone'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'location': location,
      'phone': phone,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class Sale {
  final String id;
  final String shopId;
  final String productName;
  final double price;
  final String paymentStatus; // 'paid' or 'due'
  final String paymentMethod; // 'cash' or 'bank'
  final DateTime date;
  final double? paidAmount;
  final String? billImageUrl; // NEW FIELD for Cloudinary image URL
  final String? notes;

  Sale({
    required this.id,
    required this.shopId,
    required this.productName,
    required this.price,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.date,
    this.paidAmount = 0.0,
    this.billImageUrl, // Cloudinary URL
    this.notes,
  });

  factory Sale.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Sale(
      id: doc.id,
      shopId: data['shopId'] ?? '',
      productName: data['productName'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      paymentStatus: data['paymentStatus'] ?? 'due',
      paymentMethod: data['paymentMethod'] ?? 'cash',
      date: (data['date'] as Timestamp).toDate(),
      paidAmount: (data['paidAmount'] ?? 0).toDouble(),
      billImageUrl: data['billImageUrl'], // Cloudinary URL
      notes: data['notes'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'shopId': shopId,
      'productName': productName,
      'price': price,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      'date': Timestamp.fromDate(date),
      'paidAmount': paidAmount,
      'billImageUrl': billImageUrl, // Cloudinary URL
      'notes': notes,
    };
  }

  // Helper to check if sale has a bill image
  bool get hasBillImage => billImageUrl != null && billImageUrl!.isNotEmpty;
}
