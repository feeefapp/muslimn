# World Magnetic Model 2025 coefficients

`WMM2025.COF` is the unmodified `WMM.COF` from NOAA/NCEI `WMM2025COF.zip`
(<https://www.ncei.noaa.gov/products/world-magnetic-model>, released 2024-12-17).

| | |
|---|---|
| Epoch / validity | 2025.0, valid 2025-01-01 to 2030-01-01 |
| sha256 of `WMM2025.COF` | `dfa8597825af4e0b87ff4198a5b4fb661b3c49f4cd090cd0164e0259b075582f` |
| sha256 of `WMM2025COF.zip` | `2e76569370d081f2cd7919490218bd094ca9afde347b198eff5621e0af460d03` |
| License | Produced by NOAA NCEI and the British Geological Survey for the US/UK defence departments; works of the US Government, no copyright restriction. |

Reference values used by the tests: `conformance/wmm2025-test-values.txt` (NOAA's own test file).

**Next model:** WMM2030 is due at the end of 2029. Replace this file, update the epoch constants in
`src/magnetic.rs`, and refresh the test values. The code refuses dates outside the model's validity
window instead of silently extrapolating.
