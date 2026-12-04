# 4. On-device OCR with a rule-based parser

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

Typing every expense is the main reason people stop tracking. Cofre lets the
user photograph a receipt and pre-fills amount, date and merchant. Receipts
are Peruvian, in Spanish, with formats such as `S/ 42.90`, `TOTAL`,
`OP. GRAVADA`, `IGV`, `EFECTIVO`, `VUELTO`.

Constraints:

- [ADR 0001](0001-local-first-no-network.md): no network, so no cloud OCR or
  hosted language model.
- Receipt photos can carry EXIF metadata (GPS position, device, time).
- OCR output from real photos is noisy. ML Kit often returns the receipt in
  two columns: all labels first, then all amounts, so `TOTAL S/` has no number
  on its line.
- The user must stay in control: a wrong amount saved silently is worse than
  no suggestion.

## Decision

A three-stage pipeline in `ReceiptService.process`
(`lib/features/receipts/domain/receipt_service.dart`), with nothing saved
until the user confirms:

1. **Capture** through `ReceiptCapture` (`DeviceReceiptCapture`): ML Kit
   document scanner on Android (crop and perspective, via Google Play
   services), system camera or gallery via `image_picker`. The app needs no
   `CAMERA` permission.
2. **Sanitize** with `sanitizeReceiptImage`
   (`lib/features/receipts/domain/image_sanitizer.dart`) in a background
   isolate (`compute`): apply EXIF orientation, downscale, re-encode as JPEG
   (quality 80). Only pixels are written back, so EXIF is dropped.
   Undecodable bytes raise `UnreadableImageException`.
3. **Recognize** with `TextRecognizer` (`MlKitTextRecognizer`, Latin script,
   on-device). ML Kit reads from a file, so the JPEG goes to a temp file that
   is deleted in `finally`.
4. **Parse** with `ReceiptParser.parse`
   (`lib/features/receipts/domain/receipt_parser.dart`), a pure Dart,
   rule-based parser that never throws. It returns `ParsedReceipt` with
   `totalCents`, `date`, `merchant` and a confidence in `[0, 1]` for each:
   - **Total**: a line with a total label (`TOTAL`, OCR fixes such as `T0TAL`)
     and an amount, excluding sub-totals, tax, discounts, cash and change
     (`_notTotalRe`). Confidence 0.95 or 0.9, minus 0.05 if the amount is not on
     the same line as the label, minus 0.05 if an OCR character fix was
     needed.
   - **Column total** (`_columnTotal`): when no labelled amount exists, scores
     each amount in the pure-amount column with arithmetic checks: cash minus
     total equals change (+2), total equals the sum of a contiguous run of
     earlier amounts (+2), total is within 10 cents of base plus tax (+1).
     Needs at least 3 amounts and a score of 2; confidence 0.75 (score 4+) or
     0.62.
   - **Fallback**: largest amount in the last 60% of lines that is not
     excluded, confidence 0.35.
   - **Date** and **merchant**: regex candidates with fixed scores (for
     example 0.85 for a four-digit year, +0.1 if labelled, -0.3 for a due
     date; merchant 0.85 on the first line, +0.1 for a legal suffix).
5. **Review**: `ReviewScreen` shows the fields pre-filled and flags any that
   is missing or below `lowConfidence = 0.6`. The user edits and confirms.
   The receipt row, OCR text and transaction are written in one
   `db.transaction`. The photo is stored only if the user chooses to keep it,
   and then only inside the encrypted database.

A failure at any stage shows an error and offers manual entry.

## Alternatives considered

- **Cloud OCR or a hosted multimodal model.** Higher accuracy on messy
  photos. Rejected by ADR 0001: receipts would leave the phone.
- **On-device language model for extraction.** Handles layouts the rules do
  not. Rejected for now: large download or APK size, slower on mid-range
  phones, harder to test deterministically, and its errors are harder to
  explain to the user.
- **Tesseract.** Fully offline and cross-platform. Rejected: needs bundled
  language data and its own preprocessing, while the ML Kit plugin gives an
  on-device Latin recognizer and comes from the same family as the document
  scanner already in use.
- **Machine-learned field classifier.** Needs a labelled dataset of real
  receipts that does not exist yet.

## Consequences

Positive:

- No image or text leaves the device. EXIF is gone before OCR runs.
- The parser is deterministic and fast to test: plain strings in, a value
  and a confidence out. Bugs become fixtures.
- Confidence drives the UI honestly: low-confidence fields are flagged and
  the user always confirms.
- The column heuristic fixed a real failure found on device: the parser had
  picked the cash amount instead of the total on column-split ML Kit output.

Negative:

- Accuracy is not measured on real receipts. The test suite runs the parser
  over 20 synthetic receipt texts (`test_fixtures/receipts/`, floor of 80%
  correct totals and dates) plus one real ML Kit output
  (`real_mlkit_columns.txt`). That ML Kit output was recognised on an Android
  17 emulator from the bundled demo image `assets/demo/receipt.jpg`, not from
  a photo of a paper receipt. Real-world accuracy is still unknown.
- Rules are tuned to Peruvian Spanish receipts and the `S/` currency. Other
  countries and formats need new rules and fixtures.
- Confidence values are hand-set constants, not calibrated probabilities.
- OCR took 2 to 4 s per receipt on an x86_64 emulator; phone timings are not
  measured yet.
- The document scanner depends on Google Play services and is Android only;
  other platforms fall back to camera and gallery.
