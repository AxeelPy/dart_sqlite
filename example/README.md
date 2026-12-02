# Database Functionality
I wanted the DB methods to return the correct types etc. so there is an abstracion layer on top the SQL

This core utility is able to create tables and columns based on simple dart classes, but there is a bit of setup to do.\
It also contains filters and integrated parsers so that the query always returns a useful ready-to-go object

## Declaring a Table

For now all tables are stored in `tables/`, you can create a file there, then;
1. Add a reference to tables (e.g. `part of '../tables.dart'`) on the top of your file
2. create an object that extends `DBTable`, you can also add a type parameter that should be the type of the model that you're converting from and to
3. Add your fields as `DBTableField`s, 
    - The variable name is the name as which you'll address the field in your code
    - The name in the class constructor is the name that'll be given to the column in the Database
    - Define one type and one or more attributes, all of which are type `FieldAttrs`, this also helps the table object later parse everything as it should
    - If you define a field as a `foreign_key` type, also add a `ptr` object, and refer to the table and field that you are referencing
4. Add `fields`, this is simply all your variables enumerated, we can't automate this sadly
5. Add a `modelFromJson` function, it should parse the fields in the class to a Model
6. Now that your class is done, add if to `Tables` in `tables.dart`. It's important that you both
    - Add is as a variable *AND*
    - Put the variable in `values`, if you don't do this, the table will never be created.

## Accessing Table Fields
Just use the global `Tables` class, and get any table and subsequent field you want, as a reference\
Any field, like this: `Tables.IAlquiler.cantidad` will contain information about the field itself, not actual Database data. To get the data, you have to query the table, like so:
```dart
Tables.IAlquiler.query();
```
This would return the entire table. To get specific fields, you'll have to use filtering
## Filtering
You can specify custom filters on attributes of the query like so:
```dart
Tables.IAlquiler.query(
    where: [
      Tables.IAlquiler.cantidad.lessThan(1300).greaterThanOrEqual(800),
      Tables.IAlquiler.comentario.isNotNull(),
      Tables.IAlquiler.cantidad.not().equalTo(1200)
    ]
);
```

You have the operators `and`, `or`, and `not` at your disposal. If not specified, `and` will be implied
## Use a Foreign Key
SQL has the neat advantage of having reference objects, so one field can reference a field in another table. These junctions are autoevaluated in this DB system, so when querying you don't have to scratch your head to resolve relations

Keep in mind we are *not* handling DB relations lazily. Every relation is solved as soon as it's parsed, this makes it so that we don't have to manually do anything, but it can be slow if you have many queries, so keep that in mind and don't exaggerate with requests.

To set up a `DBTableField` with a Foreign Key, you can do this:
```dart
    // Don't forget the generic type, that's the only way that the DB can later type check your model
    final myModel = DBTableField<MyModel>(
        "idMyModel", 
        types: [FieldAttrs.foreign_key],
        ptr: DBPtr(Tables.IFichaAgricola, Tables.OtherTable.idMyModel)
    );
```

This code causes that when the table is queried, any objects will have myModel of type `MyModel?` (nullable since we didn't specify `FieldAttrs.not_null`), it's automatically resolved, even when in `idMyModel` in the db, we actually have an integer pointing to the actual table we are referring to.