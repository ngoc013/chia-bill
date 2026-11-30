class BillItemModel {
  final String id;
  final String name;
  final double price;
  final List<String> sharedByIds;

  const BillItemModel({
    required this.id,
    required this.name,
    required this.price,
    this.sharedByIds = const []
  });
  
   double get pricePerson {
    if(sharedByIds.isEmpty) return 0;
    return price/sharedByIds.length;
   }

   BillItemModel copyWith({
    String ?id,
    String ?name,
    double ?price,
    List<String>? sharedByIds,
   }){
    return BillItemModel(
      id: id??this.id,
      name:name?? this.name,
      price:price?? this.price,
      sharedByIds: sharedByIds?? this.sharedByIds
    );
   }

   Map<String,dynamic> toMap() {
    return {
      'id':id,
      'name':name,
      'price':price,
      'sharedByIds':sharedByIds,
    };
   }

   factory BillItemModel.fromMap(Map<dynamic,dynamic> map) {
    return BillItemModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      price:(map['price'] as num?)?.toDouble() ?? 0.0,
      sharedByIds: List<String>.from(map['sharedByIds'] ?? [])
    );
   }
}