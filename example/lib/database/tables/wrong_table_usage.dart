import 'package:dart_sqldb/dart_sqldb.dart';

class A {
  final int idA;
  // final int bValue;
  
  A(this.idA);

  toJson() => {
    "idA": idA
  };
}

class B {
  final int idB;
  B(this.idB);

  toJson() => {
    "idB": idB
  };
}

class AandB {
  final A a;
  final B b;
  AandB(this.a, this.b);

  toJson() => {
    "a": a.toJson(),
    "b": b.toJson(),
  };
}

class AandBTable extends DBTable {
  
  final idBValue = DBTableField("idBValue", types: [.foreignKey, .integer], ptr: DBPtr(BTable(), BTable().idB));
  final idAValue = DBTableField("idAValue", types: [.foreignKey, .integer], ptr: DBPtr(ATable(), ATable().idA));

  @override
  get fields => [
    idBValue,
    idAValue,
  ];
  @override
  get tableName => "AandB";
  @override
  get modelFromJson => (json) async {
    await ATable().query();
    await BTable().query();
  };

}

class ATable extends DBTable {

  final idA = DBTableField("idA", types: [.integer, .primary]);
  final idBValue = DBTableField("idBValue", types: [.foreignKey, .integer], ptr: DBPtr(BTable(), BTable().idB));

  @override
  get fields => [
    idA, 
    idBValue
  ];
  @override
  get modelFromJson => (json) async {
    await BTable().query();
    await AandBTable().query();
  };

  @override
  String get tableName => "ATable";
}

class BTable extends DBTable {
  
  final idB = DBTableField("idB", types: [.integer, .primary]);

  @override
  get fields => [
    idB, 
    // aValue
  ];
  @override
  get modelFromJson => (json) async {
    await ATable().query();
    return B(json['idB'] as int);
  };

  @override
  String get tableName => "BTable";
}