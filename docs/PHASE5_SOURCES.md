# Phase 5 color-transform source register

This register separates published color-space definitions, analytical derivations,
and assumed camera mappings. Retrieval and independent arithmetic were performed
on **2026-12-01 UTC**. The numerical examples are not camera measurements or
Phase 5 acceptance evidence. See the [source-audit report](development/phase5/agent-reports/a002.md)
for the independent calculation method and floating-point limits.

## Retrieved primary sources

Page references use the specification's printed numbering: the cover is an
additional PDF page, so printed page 6 is physical PDF page 7.

| ID | Primary source and reviewed location | Permitted use |
| --- | --- | --- |
| S5-01 | [ARRI LogC4 - Logarithmic Color Space, Specification][spec], **2025-01-23**, section 4.1, printed pp.5-6, Eqs.2-4; b and c in Eqs.1b-1c, p.4 | Signed, relative-scene-linear software encoding/decoding and its constants. |
| S5-02 | Same [specification][spec], sections 4.2-4.3, printed pp.7-8, Eqs.5a/6a | AWG4 primaries, D65, AWG4-to-XYZ and AWG4-to-ACES AP0 matrices. |
| S5-03 | Same [specification][spec], Appendix A, p.9; Appendix B, p.10 | ARRI's CTL reference and rounded neutral conversion examples. These have the same authorship as the equations, not an independent experimental origin. |
| S5-04 | [ARRI LogC webpage][logc], section “From Log C to display”, undated mutable page, retrieved 2026-12-01 | Scene encoding and display rendering are separate operations. |
| S5-05 | [ARRI REVEAL Color Science webpage][reveal], section “Building blocks of REVEAL Color Science”, undated mutable page, retrieved 2026-12-01 | Distinguishes camera-native RGB from AWG4: the described ACE4 stage transforms between them. This page supplies no numerical camera-RGB calibration. |

[spec]: https://www.arri.com/resource/blob/278790/f3318e8c9c65617d8c5ca3f8b3e32051/2023-05-arri-logc4-specification-data.pdf
[logc]: https://www.arri.com/en/learn/camera-systems/image-science/log-c
[reveal]: https://www.arri.com/en/learn/camera-systems/image-science/reveal-color-science

### Actual PDF-byte identity

The URL contains `2023-05`, but the retrieved cover and version history identify
**23 January 2025**. The PDF contains **13 physical pages**, with numbered pages
1-12 after the cover. Actual retrieved length: **577,902 bytes**.

```text
sha256=b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec
```

The PDF was downloaded from the URL above using `curl --fail --location`, checked
with `pdfinfo`, hashed with `sha256sum`, extracted with `pdftotext -layout`, and
rendered with `pdftoppm`. Equations, matrices, CTL and Appendix B were visually
checked against rendered pages. The downloaded PDF and review images remained
temporary research files; this register does not redistribute the source PDF.
The two webpages were retrieved and read, but their bytes were not separately
downloaded or hashed. A changed PDF digest requires an explicit source review.

## Published mathematical definitions

### Signed component transfer function

For relative scene-linear component `x` and floating LogC4-curve component `y`,
the reviewed definition is [S5-01, S5-03]:

```text
a = (2^18 - 16) / 117.45
b = (1023 - 95) / 1023
c = 95 / 1023
s = 7 * ln(2) * 2^(7 - 14*c/b) / (a*b)
t = (2^(6 - 14*c/b) - 64) / a

encode(x) = (x - t) / s                         when x < t
encode(x) = b * (log2(a*x + 64) - 6) / 14 + c   when x >= t

decode(y) = y*s + t                            when y < 0
decode(y) = (2^(14*(y - c)/b + 6) - 64) / a    when y >= 0
```

Use **117.45**, as specified. Recomputing the unrounded explanatory ratio in
Eq.4 gives **117.44595**, which is a different constant. The encode threshold
is `t`; the decode threshold is zero. Section 4 has no EI argument or `[0,1]`
clamp. Section 3's hardware formula is informative and is a different domain.

The exponent grouping in `t` is `6 - 14*c/b`; in the inverse it is
`14*(y-c)/b + 6`. Automated PDF/search extraction was observed to lose this
grouping. The rendered Eq.2c/Eq.3 and Appendix A agree.

In exact real arithmetic, these piecewise functions extend over every real
input, with `encode(t)=0`, `decode(0)=t`, positive matching derivatives at the
join, `encode(0)=c`, and `decode(1)=469.8`. These are analytical consequences
of the definition, not an assertion that a finite-precision implementation
supports every finite binary64 value. The implementation must separately
declare bounded supported ranges and reject nonfinite inputs/results.

### AWG4 primaries and white point

The coordinates use the CIE 1931 2-degree standard observer [S5-02].

| Coordinate | x | y |
| --- | ---: | ---: |
| Red | 0.7347 | 0.2653 |
| Green | 0.1424 | 0.8576 |
| Blue | 0.0991 | -0.0308 |
| D65 white | 0.3127 | 0.3290 |

### Published linear transforms

Use column-vector multiplication with channels ordered **R, G, B**. For encoded
RGB, decode each component before the matrix multiplication [S5-02]:

```text
XYZ_D65 = M_XYZ * decode(RGB_LogC4)
ACES_AP0 = M_AP0 * decode(RGB_LogC4)

M_XYZ =
  0.704858320407232064  0.129760295170463003   0.115837311473976537
  0.254524176404027025  0.781477732712002049  -0.036001909116029039
  0.000000000000000000  0.000000000000000000   1.089057750759878429

M_AP0 =
   0.750957362824734131   0.144422786709757084   0.104619850465508965
   0.000821837079380207   1.007397584885003194  -0.008219421964383583
  -0.000499952143533471  -0.000854177231436971   1.001354129374970370
```

`M_XYZ` leaves XYZ referenced to D65. `M_AP0` already includes CAT02 adaptation
from D65 to the ACES RGB white point; a second adaptation changes the transform.
Negative outputs must be retained. An inverse computed from either matrix is
a **derived inverse**, not another published ARRI coefficient table.

## Independent analytical anchors

The following values were computed from exact decimal/rational constants using
Python 3.12.14 `decimal` with precision 80, and cross-checked with mpmath 1.3.0
at 90 decimal digits. They are rounded here for readability. ARRI CTL was
inspected but was **not executed**.

| Operation | Independent result |
| --- | ---: |
| `a` | 2231.826309067688378033205619412516 |
| `b` | 0.9071358748778103616813294232649071 |
| `c` | 0.09286412512218963831867057673509286 |
| `s` | 0.1135972086105890854400229061216885 |
| `t` | -0.01805699611991130897289300783621355 |
| `encode(-0.02)` | -0.01710432768422420407841423783781943 |
| `encode(-0.01)` | 0.05277801707329746479778852887728289 |
| `encode(0.18)` | 0.2783958365482652512140265610127785 |
| `encode(1)` | 0.4275193648353061663235322029256282 |
| `encode(1000)` | 1.070616296326884414237095895703258 |
| `decode(-0.1)` | -0.02941671698097021751689529844838240 |
| `decode(0.5)` | 2.204963082873707577457931458220438 |
| `decode(1)` | 469.8 |
| `decode(1.1)` | 1369.353976771304763176066095094914 |

Appendix B is a rounded table: its `0.0929`, `0.2784` and `-0.0181` are not
exact versions of `c`, `encode(0.18)` and `t`. For example, decoding the literal
rounded input `0.2784` gives `0.1800092943067561240751501762908558`; decoding
literal `0.0929` gives `0.00001100714032956231026406786709980543`. Full-precision
equation anchors and decimal-precision checks of Appendix B are separate tests.

## Frozen factual payload and checksum

The JSON below preserves decimal coefficient strings and fully parenthesized
formula strings. Its SHA-256 is calculated after parsing and serializing with
Python `json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True)`
plus **one LF**, encoded as UTF-8. The hash binds this reviewed transcription;
it is distinct from the PDF-byte digest.

```json
{"awg4_to_aces_ap0_cat02":[["0.750957362824734131","0.144422786709757084","0.104619850465508965"],["0.000821837079380207","1.007397584885003194","-0.008219421964383583"],["-0.000499952143533471","-0.000854177231436971","1.001354129374970370"]],"awg4_to_xyz_d65":[["0.704858320407232064","0.129760295170463003","0.115837311473976537"],["0.254524176404027025","0.781477732712002049","-0.036001909116029039"],["0.000000000000000000","0.000000000000000000","1.089057750759878429"]],"awg4_xy":[["0.7347","0.2653"],["0.1424","0.8576"],["0.0991","-0.0308"]],"curve":{"a":"(2^18-16)/117.45","b":"928/1023","c":"95/1023","decode":"y<0 ? y*s+t : (2^(14*(y-c)/b+6)-64)/a","encode":"x<t ? (x-t)/s : b*(log2(a*x+64)-6)/14+c","s":"7*ln(2)*2^(7-14*c/b)/(a*b)","t":"(2^(6-14*c/b)-64)/a"},"d65_xy":["0.3127","0.3290"],"pdf_bytes":577902,"pdf_sha256":"b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec","specification_date":"2025-01-23","specification_url":"https://www.arri.com/resource/blob/278790/f3318e8c9c65617d8c5ca3f8b3e32051/2023-05-arri-logc4-specification-data.pdf"}
```

```text
canonical_source_payload_sha256=dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4
```

The corresponding independently computed reference-vector payload and digest
are retained in [a002.md](development/phase5/agent-reports/a002.md#frozen-independent-reference-vectors).

## Classification and scientific limits

| Item | Classification | What it establishes |
| --- | --- | --- |
| AWG4 xy/D65, Eq.5a/Eq.6a coefficients, LogC4 equations | Published [S5-01/S5-02] | A defined mathematical color space and curve. |
| Source checksums, high-precision anchors, primary-derived matrix, matrix inverses | Derived in this audit | Reproducible transcription/arithmetic references within stated precision. |
| Electrons-per-unit reference, white-balance gains, synthetic camera-to-AWG4 matrix, demosaic boundaries and preview rendering | Project assumptions unless separately measured | A declared synthetic pipeline policy. These are not ARRI calibration data. |
| Physical sensor response, actual ARRI camera-color calibration, noise and full-well behavior | Unestablished by these color sources | No sensor, camera-color, dynamic-range or ARRIRAW claim follows. |

Even an identity camera-to-AWG4 mapping is an assumption. The curve alone can
be tested on arbitrary signed scalar values, but identifying the result as
the AWG4/LogC4 **color space** also requires the AWG4 color-domain association.
Sensor charge and observed-DN reconstruction retain their original units;
this source register supplies no electrons-per-AWG4-unit scale. Display
rendering is a separately declared operation [S5-04], and neither that
operation nor an invertible matrix establishes a camera spectral match.

## Separate display-preview reference

S5-06 is the W3C [CSS Color 4 Candidate Recommendation Draft, 23 November
2026](https://www.w3.org/TR/2026/CRD-css-color-4-20261123/#color-conversion-code),
section 19, retrieved 2026-12-01. Its rational XYZ-D65-to-linear-sRGB matrix is:

```text
 12831/3959       -329/214       -1974/3959
-851781/878810    1648619/878810   36519/878810
 705/12673        -2585/12673      705/667
```

For a preview component already clamped to [0,1], the referenced sRGB transfer
is `12.92*x` at/below `0.0031308`, otherwise
`1.055*x^(1/2.4)-0.055`. The matrix acts on column vectors and keeps D65;
there is no additional chromatic adaptation on this route. The numerical
definition is a display reference, separate from the frozen ARRI transcription
payload and its checksum above. This project does not claim to implement CSS
gamut mapping. Preview exposure, hard clipping, integer rounding and invalid
pixel visualization are explicit project assumptions, not ARRI camera looks
or sensor measurements. No checksum of the W3C webpage bytes is claimed.
