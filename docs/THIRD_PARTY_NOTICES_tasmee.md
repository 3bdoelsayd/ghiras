# Third-party notices — tasmee engine work

This file covers everything the tasmee branch brings into the app from outside it.
It exists so that a licence question can be answered by reading one file, without
opening the pub cache.

Pinned versions: **quran_library 5.3.1** (published 2026-12-18, the version whose
archive was inspected) and **Quran-Lab zipformer_p_arabic_v3.1.int8.onnx** from the
`zipformer-model-v1` release of `alheekmahlib/quran_audio`.

---

## 1. Vendored Dart code — MIT

Files in `lib/features/quran/tasmee/ql/`:

    range_tracker.dart, error_detector.dart, phoneme_aligner.dart, quran_reference.dart,
    quran_units.dart, quran_word_mapping.dart, tasmee_error_kind.dart, madd_timing.dart,
    final_reconciliation.dart, range_evaluation.dart, asset_loader.dart, platform_io.dart,
    platform_io_io.dart, platform_io_stub.dart, live_recitation_engine.dart,
    models/recitation_result.dart

- Source: https://github.com/alheekmahlib/quran_library — tag `quran_library-v5.3.1`
  (pub archive: https://pub.dev/api/archives/quran_library-5.3.1.tar.gz), path
  `lib/src/tasmee/engine/`.
- Licence: **MIT**, Copyright (c) 2025 Alheekmah Library.
  Full text kept at `lib/features/quran/tasmee/ql/LICENSE-quran_library-MIT.txt`.
- Changes: files copied unchanged except that they now live under `lib/features/quran/`;
  the MIT header and the original file comments are preserved.

## 2. Qur'an reference data — Quran-Lab No-Profit License (NPL)

Files in `assets/quran_lab/`:

| File | Size | What it is |
|---|---|---|
| `ordered_quran_phonemes.json.gz` | 858 KB | per-ayah phoneme strings and word lists |
| `tokens.txt` | 2.3 KB | the model's token lexicon |
| `unit_word_map.json.gz` | 75 KB | phoneme-unit to word mapping |

- Source: same files as shipped inside `quran_library 5.3.1` at `assets/quran_lab/`,
  which are the data artifacts published with
  https://github.com/alheekmahlib/quran_audio (release `tajweed-model-v1`).
- Licence: **NPL**. The archive carries `LICENSE-QuranLab-NPL-1.2.txt` next to these
  files; it is kept verbatim at `assets/quran_lab/LICENSE-QuranLab-NPL-1.2.txt`.
  NPL-1.3 is the version currently published and, under its own Section 7, "every
  release of the Work ... is offered only under the latest version of this License",
  so the app is held to **NPL-1.3**:
  https://sdk.quranlab.ai/licences/NPL-1.3.txt
- These are **not** covered by the MIT grant: upstream separates the code licence from
  the models and data artifacts, and the NPL text itself covers "data artifacts, token
  lexicon, generated labels".

## 3. Surah-name banner SVGs — MIT

Files: `assets/images/surahSvgBanner.svg`, `assets/images/surahSvgBannerDark.svg`
(48 KB each).

- Source: `quran_library 5.3.1`, `assets/svg/`, same repository and tag as §1.
- Licence: **MIT**, as package artwork. The package's own NOTICE carves out only the
  QCF fonts and tafsir/translation files obtained from QUL/KFGQPC; these banners are
  neither, and they carry no separate licence header.
- Caveat recorded honestly: the SVG depicts mushaf banner artwork and the package
  states no separate provenance for it. If a later release ships it under different
  terms, it is a one-file swap.

## 4. ASR model — NPL, not bundled

- `zipformer_p_arabic_v3.1.int8.onnx`, 69.3 MB.
- Source: https://github.com/alheekmahlib/quran_audio/releases/download/zipformer-model-v1/zipformer_p_arabic_v3.1.int8.onnx
- Licence: **NPL** (`LICENSE-NPL-1.2.txt` ships in that release; NPL-1.3 applies per §7).
- The app does not bundle this file. It is downloaded at first use, from the same
  public release, into the app support directory.
- Per NPL-1.3 §18 the Zipformer weights are **not** a Protected Model (they are
  published openly); TajweedFormer V4 and later are, and may only be used through
  Quran-Lab's SDK.

## 5. Quran-Lab TajweedFormer SDK — already in the app, unchanged

- `quranlab_tajweedformer` (pub.dev), MIT wrapper, `ffi`-based.
- The model it drives is a **Protected Model** under NPL-1.3 §18: usable only through
  Quran-Lab's SDK. The app already does exactly that and this branch does not change
  how it is loaded, keyed or called.

---

## What the NPL requires of the shipped app

1. **No charging for the Work or for any feature it powers** (NPL-1.3 §3), and no
   advertising on such a feature. Tasmee must stay free, and no ad may sit on it.
2. **A visible notice** that automatic correction can be wrong and does not replace a
   qualified teacher. The package shows it in its own tasmee settings sheet; the app
   must keep an equivalent line visible in the tasmee flow.
3. **Outputs** (phonemes, scores, error lists) may be used only to provide the feature
   to the person reciting, to measure the Work's own accuracy, or in an evaluation
   (§16). No bulk collection, no dataset building, no transfer. Keeping a learner's
   own results for that learner is part of providing the feature.
4. **No training, fine-tuning, distillation or alignment** using the Work or its
   Outputs (§14), and no using the Work to benchmark another model (§15).
5. **No Hosted Service** (running it for other people over a network) without
   Quran-Lab's written approval (§5). A phone app running on the learner's own device
   is Local Use (§4), not a Hosted Service.
6. **Revocable, latest version** (§7, §10): Quran-Lab may change the licence or revoke
   it; the app must then stop using the Work and delete it and its derivatives.
   This is a real risk to record: tasmee's offline engine is not permanently licensed.

## Voluntary donation prompt — the answer for the next store release

The app shows a voluntary support message on the 5th open, with InstaPay, not tied to
any feature. Under NPL-1.3 that is **permitted as it stands**, because §3 defines
"Charge" as "requiring or accepting payment of any kind for the Work, for access to
the Work, or for any feature, capability, or output that the Work provides", and the
prompt is none of those: it is not required, it gates nothing, it is not tied to
tasmee or any other feature, and declining changes nothing. §4 and §13 reinforce that
the author's own labour and earnings are not restricted, and §3 says the condition
"attaches to the Work, not to You".

Three conditions have to hold, and they are easy to break by accident:

- The prompt must never be shown inside the tasmee flow, or immediately after a tasmee
  result, and must not mention tasmee. That would read as payment for a feature the
  Work powers.
- No feature may become unavailable to someone who declines.
- No advertising anywhere on a feature the Work powers (§3 bans advertising on it),
  and no paid tier, trial or paywall that includes tasmee.

If any of those change later, the prompt has to move or the tasmee feature has to come
out from behind it.
