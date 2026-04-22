import 'package:native_toolchain_zig/src/bindings_generator.dart';
import 'package:test/test.dart';

void main() {
  group('ExportedApi', () {
    test('discovers exported functions and root structs', () {
      const emittedCSource = '''
struct root_Person__17430; /* root.Person */
struct root_Person__17430 {
  uint8_t const *name;
};

#define root_zig_add__227 zig_add
zig_extern int32_t zig_add(int32_t, int32_t);

#define root_create_person__229 create_person
zig_extern struct root_Person__17430 create_person(uint8_t const *);

zig_extern uintptr_t getauxval(uintptr_t);
''';

      final api = ExportedApi.parse(emittedCSource);

      expect(api.functions, equals({'zig_add', 'create_person'}));
      expect(api.globals, isEmpty);
      expect(api.structs, equals({'root_Person__17430'}));
      expect(api.structRenames, containsPair('root_Person__17430', 'Person'));
    });

    test('discovers globals, unions, enums, and typedef references', () {
      const emittedCSource = '''
union root_NumberValue__17443; /* root.NumberValue */
union root_NumberValue__17443 {
  int32_t as_int;
  float as_float;
};

enum root_Mode__17444 { root_Mode__17444_fast = 1 };

typedef struct root_Buffer__17445 root_Buffer__17445;
struct root_Buffer__17445 {
  uint8_t const *data;
  uintptr_t len;
};

#define root_make_int_value__238 make_int_value
zig_extern union root_NumberValue__17443 make_int_value(int32_t);

#define root_favorite_mode__239 favorite_mode
zig_extern enum root_Mode__17444 favorite_mode(void);

#define root_make_buffer__240 make_buffer
zig_extern root_Buffer__17445 make_buffer(uint8_t const *, uintptr_t);

#define root_zig_counter__241 zig_counter
zig_extern int32_t zig_counter;
''';

      final api = ExportedApi.parse(emittedCSource);

      expect(api.functions, equals({
        'make_int_value',
        'favorite_mode',
        'make_buffer',
      }));
      expect(api.globals, equals({'zig_counter'}));
      expect(api.unions, equals({'root_NumberValue__17443'}));
      expect(api.enums, equals({'root_Mode__17444'}));
      expect(api.typedefs, equals({'root_Buffer__17445'}));
      expect(
        api.unionRenames,
        containsPair('root_NumberValue__17443', 'NumberValue'),
      );
      expect(api.enumRenames, containsPair('root_Mode__17444', 'Mode'));
      expect(api.typedefRenames, containsPair('root_Buffer__17445', 'Buffer'));
    });
  });

  group('sanitizeRootName', () {
    test('removes emitted root prefixes and numeric suffixes', () {
      expect(sanitizeRootName('root_Person__17430'), equals('Person'));
      expect(sanitizeRootName('root_nested_Type__5'), equals('nested_Type'));
    });
  });
}
