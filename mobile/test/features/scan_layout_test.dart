import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/features/ledger/ledger_screens.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/widgets.dart';
import 'package:monova_app/features/ledger/credit_bill_entry_form.dart';
import 'package:monova_app/features/qr/guest_screens.dart';

class _CancelPicker extends ImagePickerPlatform {
  final calls = <ImageSource>[];
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    calls.add(source);
    return null;
  }
}

void main() {
  for (final size in [
    const Size(320, 600),
    if (const bool.fromEnvironment('FULL_LAYOUT')) ...[
      const Size(800, 1280),
      const Size(1024, 640),
      const Size(740, 360),
    ],
  ]) {
    for (final lang in AppLang.values) {
      testWidgets(
        'bill list stays above payment actions in ${lang.code} $size',
        (t) async {
          final original = currentLang;
          currentLang = lang;
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = size;
          addTearDown(() {
            currentLang = original;
            t.view.resetPhysicalSize();
            t.view.resetDevicePixelRatio();
          });
          const name = 'Venkateswara General Stores and Wholesale Suppliers';
          final account = CreditAccount(
            id: '1',
            name: name,
            phone: '',
            annualRatePercent: 0,
            compound: false,
            bills: [
              CreditBill(
                id: 'b',
                date: DateTime.now(),
                billerName: name,
                description: 'Tea and snacks',
                amountCents: 10000,
                finalCents: 10000,
              ),
            ],
            payments: [],
          );
          await t.pumpWidget(
            MaterialApp(
              theme: MonovaTheme.build(Brightness.light),
              builder: (c, w) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: TextScaler.linear(1.35)),
                child: w!,
              ),
              home: LedgerAccountScreen(
                id: '1',
                loadAccounts: () async => [account],
              ),
            ),
          );
          await t.pumpAndSettle();
          if (size.width == 320) {
            await t.tap(find.byIcon(Icons.more_vert));
            await t.pumpAndSettle();
            for (final key in [
              'ledger_led_share',
              'ledger_led_edit_terms_tip',
              'ledger_led_del_person_tip',
            ]) {
              expect(find.text(tr(key)), findsWidgets);
            }
            await t.tapAt(const Offset(4, 550));
            await t.pumpAndSettle();
          }
          final screen = t.widget<Scaffold>(find.byType(Scaffold).first);
          expect(
            t.getBottomLeft(find.byWidget(screen.body!)).dy,
            lessThanOrEqualTo(
              t.getTopLeft(find.byWidget(screen.bottomNavigationBar!)).dy,
            ),
          );
        },
      );
    }
    for (final lang in AppLang.values) {
      testWidgets(
        'long QR results and bill photo controls fit in ${lang.code} $size',
        (t) async {
          final old = currentLang;
          currentLang = lang;
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = size;
          addTearDown(() {
            currentLang = old;
            t.view.resetPhysicalSize();
            t.view.resetDevicePixelRatio();
          });
          await t.pumpWidget(
            MaterialApp(
              theme: MonovaTheme.build(Brightness.dark),
              builder: (c, w) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: TextScaler.linear(1.45)),
                child: w!,
              ),
              home: const Scaffold(body: Text('Launch')),
            ),
          );
          final context = t.element(find.text('Launch'));
          showScanResult(context, 'Example receipt ' * 100);
          await t.pumpAndSettle();
          expect(find.text(tr('grp_qr_k_text')), findsOneWidget);
          final close = find.text(tr('grp_guest_close'));
          await t.ensureVisible(close);
          await t.pumpAndSettle();
          await t.tap(close);
          await t.pumpAndSettle();
          expect(close, findsNothing);
          showScanResult(context, 'https://example.org/${'long/' * 80}');
          await t.pumpAndSettle();
          final open = find.byIcon(Icons.open_in_new_rounded);
          await t.ensureVisible(open);
          await t.tap(open);
          await t.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
          await t.tap(find.text(tr('common_cancel')));
          await t.pumpAndSettle();
          Navigator.pop(context);
          await t.pumpAndSettle();
          FormSheet.show<void>(
            context,
            title: 'Bill',
            child: const CreditBillEntryForm(
              defaultBiller: 'Example shop and wholesale supplies',
            ),
          );
          await t.pumpAndSettle();
          final oldPicker = ImagePickerPlatform.instance;
          final picker = _CancelPicker();
          ImagePickerPlatform.instance = picker;
          addTearDown(() => ImagePickerPlatform.instance = oldPicker);
          final more = find.byType(ExpansionTile);
          await t.ensureVisible(more);
          await t.tap(more);
          await t.pumpAndSettle();
          for (final icon in [
            Icons.photo_camera_outlined,
            Icons.photo_library_outlined,
          ]) {
            final action = find.byIcon(icon);
            await t.ensureVisible(action);
            await t.pumpAndSettle();
            expect(action.hitTestable(), findsOneWidget);
            await t.tap(action);
            await t.pumpAndSettle();
            expect(find.text(tr('ledger_led_scan_none')), findsNothing);
          }
          expect(picker.calls, [ImageSource.camera, ImageSource.gallery]);
        },
      );
    }
  }
}
