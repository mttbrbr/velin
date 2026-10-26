# Public real-photo development corpus

SmartDoc 2015 Challenge 1, repackaged dataset v2.0.0, is used as an additional development benchmark. The maintainer declares the dataset under CC BY 4.0:

https://github.com/jchazalon/smartdoc15-ch1-dataset

Attribution: Jean-Christophe Burie et al., *ICDAR2015 Competition on Smartphone Document Capture and OCR (SmartDoc)*, ICDAR, 2015. Original data and full attribution are included in the upstream archive's LICENCE and README. License: https://creativecommons.org/licenses/by/4.0/.

This is **Challenge 1**, not the separately licensed SmartDoc-QA dataset. No research-only/restricted dataset is copied into the project. Photos and upstream metadata stay in the ignored `.native` cache and are not bundled with the app. Derived benchmark reports retain this attribution.

The verified frames archive SHA-256 is `3acb8be143fc86c507d90d298097cba762e91a3abf7e2d35ccd5303e13a79eae`.

```sh
python3 -m pip install -r benchmarks/requirements.txt
python3 tool/prepare_smartdoc.py --split development
# Build native benchmarks with VELIN_BUILD_BENCHMARKS=ON (benchmarks/README.md).
python3 tool/evaluate_smartdoc.py --split development \
  --output benchmark-results/smartdoc-development.json
```

Selection: three quartile frames per clip. Development uses model_subid 0, 1, 2 (18 documents / 90 clips / 270 selected frames). Validation uses different physical models, subid 3 and 4; **it must remain untouched during tuning**. Frames whose annotated corners are outside the image are excluded and counted separately. Frames within each clip are correlated, so report documents and clips alongside frame counts.

Pillow is used only to decode public JPEGs to RGB P6 files (or luminance P5 with `--luma`). The actual detector and convex-polygon IoU are evaluated by `velin_detect_cli`, linked against the production C++ core and OpenCV 4.14.0. The harness does not substitute Python OpenCV or a different detector. IoU is measured in image coordinates, not the official competition's projectively normalized document coordinates; do not compare the numbers directly to the competition leaderboard.

Evaluate RGB stills and the faster luminance live path separately. RGB adds a conservative chromatic-edge fallback for equal-luminance backgrounds; it never replaces an existing luminance proposal. This difference must remain explicit in quality reports and be validated on devices.

This corpus adds real perspective, blur and background variation but does not close the planned independent 700-image corpus, receipt/negative coverage, physical-phone measurements or final held-out acceptance gates. Its background labels are not equated with Velin's ordinary/difficult categories.
