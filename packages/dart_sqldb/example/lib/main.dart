import 'dart:math';

import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/driver.dart';
import 'package:example/database/domain/municipality.dart';
import 'package:example/database/domain/person.dart';
import 'package:example/database/tables/driver_table.dart';
import 'package:example/database/tables/municipality_table.dart';
import 'package:example/database/tables/person_table.dart';
import 'package:example/database/tables/wrong_table_usage.dart';
import 'package:flutter/material.dart';


final mockMunicipalities = [
  Municipality(id: 1, name: "1"),
  Municipality(id: 2, name: "2"),
  Municipality(id: 3, name: "3"),
  Municipality(id: 4, name: "4"),
  Municipality(id: 5, name: "5"),
  Municipality(id: 6, name: "6"),
  Municipality(id: 7, name: "7"),
  Municipality(id: 8, name: "8"),
  Municipality(id: 9, name: "9"),
  Municipality(id: 10, name: "10"),
];

final mockDrivers = [
  Driver(driverId: 1, licensePlate: "B34A12", hasRegistry: true, municipality: mockMunicipalities[0]),
  Driver(driverId: 2, licensePlate: "C56B34", hasRegistry: false, municipality: mockMunicipalities[1]),
  Driver(driverId: 3, licensePlate: "D78C56", hasRegistry: true, municipality: mockMunicipalities[2]),
  Driver(driverId: 4, licensePlate: "E90D78", hasRegistry: false, municipality: mockMunicipalities[3]),
  Driver(driverId: 5, licensePlate: "F12E90", hasRegistry: true, municipality: mockMunicipalities[4]),
  Driver(driverId: 6, licensePlate: "G34F12", hasRegistry: true, municipality: mockMunicipalities[5]),
  Driver(driverId: 7, licensePlate: "H56G34", hasRegistry: false, municipality: mockMunicipalities[6]),
  Driver(driverId: 8, licensePlate: "J78H56", hasRegistry: true, municipality: mockMunicipalities[7]),
  Driver(driverId: 9, licensePlate: "K90J78", hasRegistry: false, municipality: mockMunicipalities[8]),
  Driver(driverId: 10, licensePlate: "L12K90", hasRegistry: true, municipality: mockMunicipalities[9]),
];

final mockPeople = [
  Person(id: 1, name: "George", crashHistory: [DateTime(2020, 3, 14)], gender: Gender.man, driver: mockDrivers[0],),
  Person(id: 2, name: "Ava", crashHistory: [DateTime(2019, 7, 21)], gender: Gender.man, driver: mockDrivers[1],),
  Person(id: 3, name: "Liam", crashHistory: [DateTime(2021, 1, 11)], gender: Gender.woman, driver: mockDrivers[2],),
  Person(id: 4, name: "Mia", crashHistory: [DateTime(2022, 5, 5)], gender: Gender.woman, driver: mockDrivers[3],),
  Person(id: 5, name: "Noah", crashHistory: [DateTime(2018, 11, 2)], gender: Gender.man, driver: mockDrivers[4],),
  Person(id: 6, name: "Emma", crashHistory: [DateTime(2023, 9, 30)], gender: Gender.woman, driver: mockDrivers[5],),
  Person(id: 7, name: "Ethan", crashHistory: [DateTime(2020, 12, 18)], gender: Gender.man, driver: mockDrivers[6],),
  Person(id: 8, name: "Sophia", crashHistory: [DateTime(2017, 8, 8)], gender: Gender.woman, driver: mockDrivers[7],),
  Person(id: 9, name: "Mason", crashHistory: [DateTime(2021, 4, 27)], gender: Gender.man, driver: mockDrivers[8],),
  Person(id: 10, name: "Isabella", crashHistory: [DateTime(2019, 10, 13)], gender: Gender.woman, driver: mockDrivers[9],),
];
enum Show { people, drivers, none }

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Tables.registerTables([
    iMunicipality,
    iDriver,
    iPerson,
    ATable(),
    BTable(),
    AandBTable(),
  ]);


  await DB.init();
  await DB.reset();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Custom SQL DB Demo',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {

  List<Person>? people;
  List<Driver>? drivers;

  Show show = Show.none;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text("Custom SQL DB Demo"),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            ElevatedButton(
              onPressed: () async {
                for (final municipality in mockMunicipalities) {
                  await iMunicipality.insert(municipality.toJson());
                }
              },
              child: Text("Añadir municipalities"),
            ),
            ElevatedButton(
              onPressed: () async {
                await iPerson.bulkInsert(
                  [
                    for (final person in mockPeople)
                    person.toJson()
                  ]
                );
              },
              child: Text("Añadir people"),
            ),
            ElevatedButton(
              onPressed: () async {
                await iPerson.delete(
                  where: [
                    iPerson.id.equalTo(Random().nextInt(10) + 1)
                  ]
                );
              },
              child: Text("Rem 1 person"),
            ),
            ElevatedButton(
              onPressed: () async {
                final person = mockPeople[Random().nextInt(mockPeople.length)];
                await iPerson.update(
                  person.copyWith(name: "${person.name}<- this guys").toJson(),
                  where: [
                    iPerson.id.equalTo(person.id)
                  ]
                );
              },
              child: Text("Update 1 person"),
            ),
            ElevatedButton(
              onPressed: () async {
                for (final driver in mockDrivers) {
                  await iDriver.insert(driver.toJson());
                }
              },
              child: Text("Añadir drivers"),
            ),
            ElevatedButton(
              onPressed: () async {
                people = await iPerson.query();
                setState(() {
                  show = Show.people;
                });
              },
              child: Text("Get people"),
            ),
            ElevatedButton(
              onPressed: () async {
                drivers = await iDriver.query();
                setState(() {
                  show = Show.drivers;
                });
              },
              child: Text("Get drivers"),
            ),
            ElevatedButton(
              onPressed: () async {
                final tree = BTree.tree;
                print(tree);
              },
              child: Text("Tinki winki button"),
            ),


            if (show == Show.people)
            Expanded(
              child: ListView.builder(
                itemCount: people!.length,
                itemBuilder: (ctx, idx) => ListTile(title: Text(people![idx].name),)
              ),
            )
            else if (show == Show.drivers)
            Expanded(
              child: ListView.builder(
                itemCount: drivers!.length,
                itemBuilder: (ctx, idx) => ListTile(title: Text(drivers![idx].licensePlate),)
              ),
            )
            else
            SizedBox.shrink(),
          ],
        ),
      ),
    );
  }
}
